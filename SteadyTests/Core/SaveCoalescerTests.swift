import Foundation
import Testing
@testable import SteadyCore

/// Records writes and can fail on demand.
private actor WriteLog {
    private(set) var written: [Int] = []
    private(set) var failures: [String] = []
    var failuresLeft = 0

    func write(_ value: Int) throws {
        if failuresLeft > 0 {
            failuresLeft -= 1
            throw CocoaError(.fileWriteNoPermission)
        }
        written.append(value)
    }

    func failNext(_ count: Int) { failuresLeft = count }
}

@MainActor
private final class Outcomes {
    var failures = 0
    var successes = 0
}

/// Polls `condition` for up to two seconds.
private func eventually(_ condition: @Sendable () async -> Bool) async throws -> Bool {
    for _ in 0..<400 {
        if await condition() { return true }
        try await Task.sleep(for: .milliseconds(5))
    }
    return false
}

@Suite("Save coalescing")
@MainActor
struct SaveCoalescerTests {
    private let outcomes = Outcomes()

    private func makeCoalescer(_ log: WriteLog, delay: Duration) -> SaveCoalescer<Int> {
        let outcomes = outcomes
        return SaveCoalescer(
            delay: delay,
            write: { try await log.write($0) },
            onSuccess: { outcomes.successes += 1 },
            onFailure: { _ in outcomes.failures += 1 })
    }

    @Test func rapidEditsBecomeOneWriteOfTheLatestValue() async throws {
        let log = WriteLog()
        let coalescer = makeCoalescer(log, delay: .milliseconds(150))
        coalescer.submit(1)
        coalescer.submit(2)
        coalescer.submit(3)
        #expect(await log.written.isEmpty)
        #expect(try await eventually { await !log.written.isEmpty })
        try await Task.sleep(for: .milliseconds(300))
        #expect(await log.written == [3])
        #expect(!coalescer.hasPending)
        #expect(outcomes.successes == 1)
    }

    @Test func flushWritesImmediately() async throws {
        let log = WriteLog()
        let coalescer = makeCoalescer(log, delay: .seconds(3600))
        coalescer.submit(7)
        try await coalescer.flush()
        #expect(await log.written == [7])
        #expect(!coalescer.hasPending)
    }

    @Test func flushWithNothingPendingWritesNothing() async throws {
        let log = WriteLog()
        let coalescer = makeCoalescer(log, delay: .seconds(3600))
        try await coalescer.flush()
        #expect(await log.written.isEmpty)
    }

    @Test func aFlushedValueIsNotWrittenAgainByItsTimer() async throws {
        let log = WriteLog()
        let coalescer = makeCoalescer(log, delay: .milliseconds(50))
        coalescer.submit(1)
        try await coalescer.flush()
        try await Task.sleep(for: .milliseconds(250))
        #expect(await log.written == [1])
    }

    @Test func aFailedFlushKeepsTheValueForTheNextTry() async throws {
        let log = WriteLog()
        let coalescer = makeCoalescer(log, delay: .seconds(3600))
        await log.failNext(1)
        coalescer.submit(5)
        await #expect(throws: CocoaError.self) { try await coalescer.flush() }
        #expect(coalescer.hasPending)
        try await coalescer.flush()
        #expect(await log.written == [5])
    }

    @Test func aFailedTimedWriteIsReportedAndRetried() async throws {
        let log = WriteLog()
        let coalescer = makeCoalescer(log, delay: .milliseconds(20))
        await log.failNext(1)
        coalescer.submit(9)
        #expect(try await eventually { @MainActor in outcomes.failures == 1 })
        #expect(coalescer.hasPending)
        try await coalescer.flush()
        #expect(await log.written == [9])
    }

    @Test func aNewerValueWinsOverAFailedOlderOne() async throws {
        let log = WriteLog()
        let coalescer = makeCoalescer(log, delay: .seconds(3600))
        await log.failNext(1)
        coalescer.submit(1)
        await #expect(throws: CocoaError.self) { try await coalescer.flush() }
        coalescer.submit(2)
        try await coalescer.flush()
        #expect(await log.written == [2])
    }

    @Test func discardDropsThePendingValue() async throws {
        let log = WriteLog()
        let coalescer = makeCoalescer(log, delay: .milliseconds(20))
        coalescer.submit(1)
        await coalescer.discard()
        try await Task.sleep(for: .milliseconds(100))
        try await coalescer.flush()
        #expect(await log.written.isEmpty)
        #expect(!coalescer.hasPending)
    }
}
