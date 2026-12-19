import Foundation
import Observation
import os
import SteadyCore

/// The app's state on the main actor (PLAN §4.2): a snapshot of the workspace, loaded from
/// and saved to the `Store`. Edits go through `update(_:)`, which saves debounced (~0.5 s);
/// `saveBeforeQuit()` writes immediately.
///
/// Data safety (K-2): nothing is written unless the store loaded a readable file or found
/// none; with no file, nothing is created until onboarding makes a workspace.
///
/// It also owns the study timer (PLAN §7.2, M8): the state machine is `RunningTimer` in Core;
/// here it is kept in `timer.json` after every change and once a minute while it runs.
@MainActor
@Observable
final class AppModel {
    enum DataState: Equatable {
        case loading
        /// No data file (first launch, or deleted): onboarding sets one up.
        case notSetUp
        /// A workspace is loaded and edits are saved.
        case ready
        /// The data file couldn't be read; the store moved it aside, nothing was overwritten.
        case setAside
        /// The data file is from a newer Steady or names an unknown profile; left untouched,
        /// nothing is saved.
        case unsupported
        /// The data folder couldn't be opened or read.
        case failed
    }

    private(set) var dataState = DataState.loading
    private(set) var workspace: Workspace?
    /// The newest backup, offered when the data file is missing or unusable.
    private(set) var latestBackup: BackupFile?
    /// The last save failed; cleared by the next successful one.
    private(set) var saveFailed = false
    /// An import, restore or erase is under way; no edit is taken meanwhile.
    private(set) var isReplacing = false
    /// Counts how often the whole data was swapped out, so views drop drafts of the old data.
    private(set) var dataGeneration = 0

    /// The running or paused timer, `nil` if none.
    private(set) var timer: RunningTimer?
    /// A question the timer is waiting for (sleep gap, long session).
    private(set) var timerQuestion: TimerQuestion?
    /// The last stop saved nothing because it was under a minute (a short note says so).
    private(set) var timerStoppedTooShort = false

    @ObservationIgnored let clock: any Clock
    /// Timer file writes, one after another in the order they were asked for.
    @ObservationIgnored private var timerWrite: Task<Void, Never>?
    /// `timer.json` still holds a stopped timer because saving its session failed; rewritten
    /// after the next successful save.
    @ObservationIgnored private var timerFileStale = false
    @ObservationIgnored private var heartbeatTimer: Timer?

    @ObservationIgnored private let makeStore: @Sendable () throws -> Store
    @ObservationIgnored private var store: Store?
    @ObservationIgnored private var saver: SaveCoalescer<Workspace>?
    @ObservationIgnored private var loadStarted = false
    @ObservationIgnored private lazy var editor = WorkspaceEditor { [weak self] edit in
        self?.update { $0.apply(edit) }
    }
    @ObservationIgnored private let logger = Logger(subsystem: "app.blankfold.steady", category: "data")

    init(
        makeStore: @escaping @Sendable () throws -> Store = { try Store(directory: Store.defaultDirectory()) },
        clock: any Clock = SystemClock()
    ) {
        self.makeStore = makeStore
        self.clock = clock
    }

    /// Opens the store and reads the data file. Runs once per launch.
    func load() async {
        guard !loadStarted else { return }
        loadStarted = true
        do {
            let store = try makeStore()
            self.store = store
            switch try await store.load() {
            case .loaded(let workspace):
                adopt(workspace, from: store)
                await loadTimer(from: store)
            case .empty(let backup):
                latestBackup = backup
                dataState = .notSetUp
            case .corrupt(_, let backup):
                logger.error("The data file was unreadable and has been moved aside.")
                latestBackup = backup
                dataState = .setAside
            case .unsupported(_, let backup):
                logger.error("The data file can't be used by this version; left untouched.")
                latestBackup = backup
                dataState = .unsupported
            }
        } catch {
            logger.error("Opening the data failed: \(error.localizedDescription, privacy: .private)")
            dataState = .failed
        }
    }

    /// Applies an edit to the workspace and schedules a save. Ignored unless a workspace is
    /// loaded and writable.
    func update(_ change: (inout Workspace) -> Void) {
        guard dataState == .ready, !isReplacing, var edited = workspace, let saver else { return }
        change(&edited)
        guard edited != workspace else { return }
        workspace = edited
        saver.submit(edited)
    }

    /// Makes an edit to exams or official grades that ⌘Z can take back.
    func perform(_ edit: WorkspaceEdit?, undoManager: UndoManager?, actionName: LocalizedStringResource) {
        guard dataState == .ready, !isReplacing else { return }
        editor.perform(edit, undoManager: undoManager, actionName: String(localized: actionName))
    }

    /// Stores the first workspace, made by onboarding. Only when there is no data file.
    func create(_ workspace: Workspace) async throws {
        guard dataState == .notSetUp, let store else { throw SetupError.dataAlreadyThere }
        try await store.save(workspace)
        adopt(workspace, from: store)
    }

    // MARK: Data (§4.3)

    /// The folder holding the data file and the backups, for "Show in Finder".
    var dataFolder: URL? { store?.directory }

    /// All backups, newest first.
    func backups() async -> [BackupFile] {
        (try? await store?.backups()) ?? []
    }

    /// Whether the data can be swapped out (import, restore, erase). Not while a timer runs:
    /// its session belongs to the data it was started in.
    var canReplaceData: Bool {
        guard !isReplacing, timer == nil else { return false }
        return switch dataState {
        case .ready, .notSetUp, .setAside, .unsupported: true
        case .loading, .failed: false
        }
    }

    /// Writes all data to a file the user picked.
    func export(to url: URL) async throws {
        guard let store, let workspace else { throw SetupError.unavailable }
        try await store.export(workspace, to: url)
    }

    /// Throws if the file at `url` can't be imported; changes nothing.
    func checkImport(of url: URL) async throws {
        guard let store else { throw SetupError.unavailable }
        _ = try await store.checkDocument(at: url)
    }

    /// Replaces the data with the file at `url`; the current file is backed up first.
    func importData(from url: URL) async throws {
        try await replaceData { try await $0.importDocument(from: url) }
    }

    /// Replaces the data with a backup; the current file is backed up first.
    func restore(_ backup: BackupFile) async throws {
        try await replaceData { try await $0.restore(backup) }
    }

    private func replaceData(_ replace: (Store) async throws -> Workspace) async throws {
        guard canReplaceData, let store else { throw SetupError.unavailable }
        isReplacing = true
        defer { isReplacing = false }
        // The backup the store makes should hold the latest edits.
        try await saver?.flush()
        await timerWrite?.value
        let workspace = try await replace(store)
        editor.forgetHistory()
        dataGeneration += 1
        adopt(workspace, from: store)
        // A timer file from before may remain (the old data was unusable). Keep it only if
        // it belongs to this data.
        if let stored = try? await store.loadTimer(),
            !workspace.subjects.contains(where: { $0.id == stored.subjectID }) {
            try? await store.clearTimer()
        }
        await loadTimer(from: store)
    }

    /// Removes all data and backups; Steady is then as before setup.
    func eraseAllData() async throws {
        guard canReplaceData, let store else { throw SetupError.unavailable }
        isReplacing = true
        defer { isReplacing = false }
        await saver?.discard()
        await timerWrite?.value
        do {
            try await store.eraseAll()
        } catch {
            // What is left is still the data: keep saving it.
            if let workspace, dataState == .ready { saver?.submit(workspace) }
            throw error
        }
        editor.forgetHistory()
        dataGeneration += 1
        saver = nil
        workspace = nil
        latestBackup = nil
        saveFailed = false
        timerFileStale = false
        timerStoppedTooShort = false
        dataState = .notSetUp
        UserDefaults.standard.set(false, forKey: AppPreferences.onboardingDone)
    }

    enum SetupError: Error {
        case dataAlreadyThere
        case unavailable
    }

    /// Writes any pending edit now. Throws when it can't be saved.
    func saveBeforeQuit() async throws {
        try await saver?.flush()
    }

    private func adopt(_ workspace: Workspace, from store: Store) {
        var named = workspace
        if let profile = ProfileRegistry.shipped.profile(for: workspace.profile) {
            named.followLanguage(of: profile, names: LanguageSwitch.catalogName)
        }
        self.workspace = named
        saver = makeSaver(for: store)
        latestBackup = nil
        dataState = .ready
        // Names saved in another language are rewritten (the launch backup keeps the old ones).
        if named != workspace { saver?.submit(named) }
    }

    private func makeSaver(for store: Store) -> SaveCoalescer<Workspace> {
        SaveCoalescer(
            write: { try await store.save($0) },
            onSuccess: { [weak self] in
                self?.saveFailed = false
                self?.rewriteStaleTimerFile()
            },
            onFailure: { [weak self] error in
                self?.logger.error("Saving failed: \(error.localizedDescription, privacy: .private)")
                self?.saveFailed = true
            })
    }

    // MARK: Study timer

    /// The timer works only while the data can be saved.
    var canUseTimer: Bool { dataState == .ready && !isReplacing }

    /// Today's study time over all subjects, the running timer included.
    func studyTimeToday(at now: Date) -> TimeInterval {
        guard let workspace else { return 0 }
        return workspace.studyTime(
            onDayOf: now, calendar: clock.calendar, extraSessions: timer.map { [$0.provisionalSession(at: now)] } ?? [])
    }

    func startTimer(subject: SubjectID) {
        guard canUseTimer, timer == nil else { return }
        timerStoppedTooShort = false
        timerQuestion = nil
        timer = .started(subjectID: subject, at: clock.now)
        persistTimer()
        updateHeartbeat()
    }

    func pauseTimer() {
        guard canUseTimer, var timer else { return }
        do throws(TimerQuestion) {
            try timer.pause(at: clock.now)
            self.timer = timer
            persistTimer()
            updateHeartbeat()
        } catch {
            timerQuestion = error
        }
    }

    func resumeTimer() {
        guard canUseTimer, var timer else { return }
        timer.resume(at: clock.now)
        self.timer = timer
        persistTimer()
        updateHeartbeat()
    }

    /// Moves the session to another subject; before a start there is nothing to move.
    func changeTimerSubject(to subject: SubjectID) {
        guard canUseTimer, var timer else { return }
        timer.changeSubject(to: subject)
        self.timer = timer
        persistTimer()
    }

    /// Stops the timer, or asks a question first (sleep gap, over six hours).
    func stopTimer() {
        stop(endingAt: nil, keepsLongSession: false)
    }

    /// ⌘T: starts with `subject` when nothing runs, else stops.
    func toggleTimer(subject: SubjectID?) {
        if timer != nil {
            stopTimer()
        } else if let subject {
            startTimer(subject: subject)
        }
    }

    /// Answers `.gap`: keep the time and go on, or end the session when the gap began.
    func answerGap(keep: Bool) {
        guard case .gap(let since) = timerQuestion, var timer else { return }
        timerQuestion = nil
        if keep {
            timer.keepGap(at: clock.now)
            self.timer = timer
            persistTimer()
        } else {
            stop(endingAt: since, keepsLongSession: false)
        }
    }

    /// Answers `.longSession`: `nil` keeps all of it, a date ends the session then.
    func answerLongSession(endingAt end: Date?) {
        guard case .longSession = timerQuestion else { return }
        timerQuestion = nil
        stop(endingAt: end, keepsLongSession: true)
    }

    /// Leaves a long-session question unanswered for now; the timer keeps its state.
    func dismissTimerQuestion() {
        guard case .longSession = timerQuestion else { return }
        timerQuestion = nil
    }

    /// Heartbeat, and the sleep question if the timer ran without one for too long. Called
    /// once a minute while running, on wake, and when the popover opens.
    func checkTimer() {
        guard canUseTimer, var timer, timer.isRunning else { return }
        let now = clock.now
        if timer.heartbeat(at: now) {
            self.timer = timer
            persistTimer()
        } else if timerQuestion == nil, let since = timer.gapStart(at: now) {
            timerQuestion = .gap(since: since)
        }
    }

    private func stop(endingAt end: Date?, keepsLongSession: Bool) {
        guard canUseTimer, let timer else { return }
        let now = clock.now
        do throws(TimerQuestion) {
            switch try timer.stop(at: now, endingAt: end, keepsLongSession: keepsLongSession) {
            case .saved(let session):
                save(session, stoppedFrom: timer)
            case .tooShort:
                self.timer = nil
                timerStoppedTooShort = true
                persistTimer()
            }
            timerQuestion = nil
        } catch {
            timerQuestion = error
        }
        updateHeartbeat()
    }

    /// Saves a stopped timer's session. Until the data file holds it, `timer.json` keeps the
    /// timer, paused with exactly the session's time, so a crash or a failed save loses
    /// nothing and can't count it twice (K-2).
    private func save(_ session: StudySession, stoppedFrom running: RunningTimer) {
        var stopped = running
        stopped.intervals = session.intervals
        stopped.runningSince = nil
        timer = nil
        update { $0.sessions.append(session) }
        guard let store, let saver else { return }
        let previous = timerWrite
        timerWrite = Task {
            await previous?.value
            do {
                try await store.saveTimer(stopped)
                try await saver.flush()
                try await store.clearTimer()
            } catch {
                logger.error("Saving a study session failed: \(error.localizedDescription, privacy: .private)")
                timerFileStale = true
            }
        }
    }

    private func rewriteStaleTimerFile() {
        guard timerFileStale else { return }
        timerFileStale = false
        persistTimer()
    }

    /// Writes the current timer to `timer.json`, or removes the file when there is none.
    private func persistTimer() {
        guard let store else { return }
        let timer = self.timer
        let previous = timerWrite
        timerWrite = Task {
            await previous?.value
            do {
                if let timer {
                    try await store.saveTimer(timer)
                } else {
                    try await store.clearTimer()
                }
            } catch {
                logger.error("Writing the timer file failed: \(error.localizedDescription, privacy: .private)")
            }
        }
    }

    private func loadTimer(from store: Store) async {
        do {
            timer = try await store.loadTimer()
        } catch {
            logger.error("Reading the timer file failed: \(error.localizedDescription, privacy: .private)")
        }
        if let since = timer?.gapStart(at: clock.now) { timerQuestion = .gap(since: since) }
        updateHeartbeat()
    }

    /// A heartbeat once a minute while the timer runs, none otherwise.
    private func updateHeartbeat() {
        guard timer?.isRunning == true else {
            heartbeatTimer?.invalidate()
            heartbeatTimer = nil
            return
        }
        guard heartbeatTimer == nil else { return }
        let heartbeat = Timer(timeInterval: TimerRules.heartbeatInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkTimer() }
        }
        heartbeat.tolerance = 5
        RunLoop.main.add(heartbeat, forMode: .common)
        heartbeatTimer = heartbeat
    }
}
