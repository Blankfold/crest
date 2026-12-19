import AppKit
import Observation
import os
import SteadyCore
import UserNotifications

/// Whether Steady may show notifications.
enum NotificationAccess: Equatable {
    /// macOS hasn't asked yet.
    case undecided
    case allowed
    case denied
    /// Asking failed: macOS refused without showing its prompt.
    case unavailable
}

/// Asking for and reading the notification permission (D-45, K-5).
@MainActor
enum ReminderAccess {
    static func current() async -> NotificationAccess {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .notDetermined: .undecided
        case .authorized, .provisional: .allowed
        default: .denied
        }
    }

    /// Asks macOS (once; afterwards it only reports the answer). Banner only, no sound or badge:
    /// one calm reminder (D-45).
    static func request() async -> NotificationAccess {
        do {
            _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])
        } catch {
            let error = error as NSError
            Logger(subsystem: "app.blankfold.steady", category: "reminders").error(
                "Asking for notification permission failed: \(error.domain, privacy: .public) \(error.code, privacy: .public)")
        }
        let access = await current()
        return access == .undecided ? .unavailable : access
    }

    static func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// Shows a reminder as a banner also while Steady is in front.
final class ReminderPresenter: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }
}

/// Keeps the pending local notifications equal to `ReminderSchedule` (PLAN D-45): the evening
/// before each exam, nothing else. After every change that could matter (an edit, the setting,
/// the permission, a new day, a time zone change, wake) it brings the pending requests in line
/// with the plan: new and moved ones are added under the exam's own identifier (which replaces
/// the old one), ones for exams that are gone, graded or cancelled are removed. Deleting or
/// grading an exam, switching the reminder off or losing the permission removes them.
@MainActor
final class ReminderService {
    static let identifierPrefix = "app.blankfold.steady.reminder."

    private let model: AppModel
    private let presenter = ReminderPresenter()
    private let logger = Logger(subsystem: "app.blankfold.steady", category: "reminders")
    private var isSyncing = false
    private var needsSync = false
    private var hasAsked = false
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    init(model: AppModel) {
        self.model = model
    }

    func start() {
        UNUserNotificationCenter.current().delegate = presenter
        observeModel()
        let center = NotificationCenter.default
        let workspace = NSWorkspace.shared.notificationCenter
        let events: [(NotificationCenter, Notification.Name)] = [
            (center, .NSCalendarDayChanged), (center, .NSSystemTimeZoneDidChange),
            (center, UserDefaults.didChangeNotification), (center, NSApplication.didBecomeActiveNotification),
            (workspace, NSWorkspace.didWakeNotification),
        ]
        for (center, name) in events {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.requestSync() }
            }
            observers.append((center, token))
        }
        requestSync()
    }

    private func observeModel() {
        withObservationTracking {
            _ = model.workspace
            _ = model.dataState
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.requestSync()
                self?.observeModel()
            }
        }
    }

    /// Several changes in a row (typing a date, a save) make one pass.
    func requestSync() {
        needsSync = true
        guard !isSyncing else { return }
        isSyncing = true
        Task {
            while needsSync {
                try? await Task.sleep(for: .milliseconds(400))
                needsSync = false
                await sync()
            }
            isSyncing = false
        }
    }

    private func sync() async {
        // Erased or not set up yet: no exam, so no reminder, pending or shown.
        if model.dataState == .notSetUp {
            await remove(except: [])
            UNUserNotificationCenter.current().removeAllDeliveredNotifications()
            return
        }
        // Until the data is loaded and writable nothing is known, so nothing is changed.
        guard model.dataState == .ready, let workspace = model.workspace else { return }
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: AppPreferences.reminderEnabled) else {
            await remove(except: [])
            return
        }
        var access = await ReminderAccess.current()
        // Switched on, but macOS was never asked (set up before reminders existed, or the
        // permission was reset): ask once per launch.
        if access == .undecided, !hasAsked {
            hasAsked = true
            access = await ReminderAccess.request()
        }
        guard access == .allowed else {
            await remove(except: [])
            return
        }
        let minutes = defaults.object(forKey: AppPreferences.reminderMinutes) as? Int
            ?? AppPreferences.defaultReminderMinutes
        let clock = SystemClock()
        let profile = ProfileRegistry.shipped.profile(for: workspace.profile)
        let requests = ReminderSchedule.items(workspace, minutes: minutes, clock: clock).compactMap {
            request(for: $0, in: workspace, profile: profile, calendar: clock.calendar)
        }
        await remove(except: Set(requests.map(\.identifier)))
        for request in requests {
            do {
                try await UNUserNotificationCenter.current().add(request)
            } catch {
                logger.error("Scheduling a reminder failed: \(error.localizedDescription, privacy: .private)")
            }
        }
    }

    /// Removes Steady's pending reminders except `keep`.
    private func remove(except keep: Set<String>) async {
        let center = UNUserNotificationCenter.current()
        let stale = await center.pendingNotificationRequests().map(\.identifier)
            .filter { $0.hasPrefix(Self.identifierPrefix) && !keep.contains($0) }
        if !stale.isEmpty { center.removePendingNotificationRequests(withIdentifiers: stale) }
    }

    /// Title: the subject. Body: "<exam> tomorrow" or "<exam> tomorrow at 08:15". Calm: no study time, no count, no sound.
    private func request(
        for item: ReminderSchedule.Item, in workspace: Workspace, profile: (any GradingProfile)?,
        calendar: Calendar
    ) -> UNNotificationRequest? {
        guard let exam = workspace.assessments.first(where: { $0.id == item.id }),
            let subject = workspace.subjects.first(where: { $0.id == exam.subjectID })
        else { return nil }
        let kindName = profile?.assessmentKinds.first { $0.key == exam.kindKey }.map { String(localized: $0.name) }
        let what = [exam.title, kindName].lazy.compactMap { $0 }.first { !$0.isEmpty } ?? subject.name
        let content = UNMutableNotificationContent()
        content.title = subject.name
        if let hour = exam.time?.hour, let moment = calendar.date(
            bySettingHour: hour, minute: exam.time?.minute ?? 0, second: 0, of: exam.date) {
            let time = moment.formatted(date: .omitted, time: .shortened)
            content.body = String(localized: "\(what) tomorrow at \(time)")
        } else {
            content.body = String(localized: "\(what) tomorrow")
        }
        content.threadIdentifier = Self.identifierPrefix + "exams"
        let trigger = UNCalendarNotificationTrigger(dateMatching: item.fireComponents, repeats: false)
        return UNNotificationRequest(
            identifier: Self.identifierPrefix + item.id.rawValue.uuidString, content: content, trigger: trigger)
    }
}
