import Foundation

public enum SaveTiming {
    /// PLAN §4.2: saves are "debounced, ~0.5 s".
    public static let debounce: Duration = .milliseconds(500)
}

/// Turns a stream of edits into few writes (PLAN §4.2): each `submit` replaces the pending
/// value and restarts a short delay (~0.5 s); when the delay passes, the latest value is
/// written. `flush()` writes at once (on quit).
///
/// Main-actor isolated like the app model that feeds it, so `submit` is synchronous and edits
/// can't arrive out of order. The write itself runs off the main actor (e.g. `Store.save`).
///
/// Guarantees:
/// - writes never overlap and land in submission order;
/// - the value written is always the latest submitted;
/// - a failed write keeps its value pending (unless a newer one arrived), so the next timer
///   or `flush()` tries again: an edit is never dropped silently (K-2).
@MainActor
public final class SaveCoalescer<Value: Sendable> {
    public typealias Write = @Sendable (Value) async throws -> Void
    public typealias Sleep = @Sendable (Duration) async throws -> Void

    private let delay: Duration
    private let sleep: Sleep
    private let write: Write
    private let onFailure: ((any Error) -> Void)?
    private let onSuccess: (() -> Void)?

    private var pending: Value?
    private var timer: Task<Void, Never>?
    private var isWriting = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    /// - Parameters:
    ///   - delay: quiet time after the last `submit` before writing.
    ///   - sleep: waits `delay`; throws when cancelled. Injectable for tests.
    ///   - write: the actual save, e.g. `Store.save`.
    ///   - onSuccess: told after every successful write.
    ///   - onFailure: told about a failed timed write (a failed `flush()` throws instead).
    public init(
        delay: Duration = SaveTiming.debounce,
        sleep: @escaping Sleep = { try await Task.sleep(for: $0) },
        write: @escaping Write,
        onSuccess: (() -> Void)? = nil,
        onFailure: ((any Error) -> Void)? = nil
    ) {
        self.delay = delay
        self.sleep = sleep
        self.write = write
        self.onSuccess = onSuccess
        self.onFailure = onFailure
    }

    /// Whether a value is waiting to be written.
    public var hasPending: Bool { pending != nil }

    /// Makes `value` the one to write and restarts the delay.
    public func submit(_ value: Value) {
        pending = value
        timer?.cancel()
        timer = Task { [delay, sleep] in
            do {
                try await sleep(delay)
            } catch {
                return
            }
            await self.timerFired()
        }
    }

    /// Writes the pending value now and waits for any write in progress. Throws the write's
    /// error; the value then stays pending.
    public func flush() async throws {
        timer?.cancel()
        timer = nil
        try await writePending()
    }

    /// Drops the pending value without writing it and waits for a write in progress, for when
    /// the data it belongs to is being replaced or erased.
    public func discard() async {
        timer?.cancel()
        timer = nil
        pending = nil
        while isWriting {
            await withCheckedContinuation { waiters.append($0) }
        }
        // A write that failed while we waited puts its value back.
        pending = nil
    }

    private func timerFired() async {
        // A newer `submit` or a `flush` cancelled this timer after its sleep had ended.
        guard !Task.isCancelled else { return }
        do {
            try await writePending()
        } catch {
            onFailure?(error)
        }
    }

    private func writePending() async throws {
        while isWriting {
            await withCheckedContinuation { waiters.append($0) }
        }
        guard let value = pending else { return }
        pending = nil
        isWriting = true
        defer {
            isWriting = false
            let resumed = waiters
            waiters = []
            for waiter in resumed { waiter.resume() }
        }
        do {
            try await write(value)
        } catch {
            if pending == nil { pending = value }
            throw error
        }
        onSuccess?()
    }
}
