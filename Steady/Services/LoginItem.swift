import ServiceManagement

/// Launch at login (D-46), with `SMAppService` as in Hush.
@MainActor
enum LoginItem {
    /// Registered, including when macOS still wants the user's approval.
    static var isOn: Bool {
        let status = SMAppService.mainApp.status
        return status == .enabled || status == .requiresApproval
    }

    static var needsApproval: Bool { SMAppService.mainApp.status == .requiresApproval }

    static func set(_ isOn: Bool) throws {
        let service = SMAppService.mainApp
        if isOn, service.status != .enabled {
            try service.register()
        } else if !isOn, self.isOn {
            try service.unregister()
        }
    }

    static func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
