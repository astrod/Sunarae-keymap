import AppKit
import InputMethodKit

@main struct MenuChecks {
    static func main() {
        _ = NSApplication.shared
        // This unbundled test executable has its own preference domain. Never
        // run these toggles under the installed input method's bundle identity.
        let domain = ProcessInfo.processInfo.processName
        precondition(Bundle.main.bundleIdentifier == nil && domain == "SunaraeMenuTests")
        let previous = UserDefaults.standard.persistentDomain(forName: domain)
        defer {
            if let previous { UserDefaults.standard.setPersistentDomain(previous, forName: domain) }
            else { UserDefaults.standard.removePersistentDomain(forName: domain) }
        }
        let server = IMKServer(name: "local.sunarae.menucheck.\(ProcessInfo.processInfo.processIdentifier)",
                               bundleIdentifier: "local.sunarae.MenuCheck")!
        let controller = InputController(server: server, delegate: nil, client: nil)!
        InputSettings.shared.switchToEnglishOnEscape = false
        let menu = controller.menu()!
        precondition(menu.items.count == 5)
        precondition(menu.items[4].title.contains("한영 전환 키 설정"))
        precondition(controller.responds(to: menu.items[4].action))
        let korean = menu.items[0], english = menu.items[1]
        precondition(korean.state == .on && english.state == .off)
        controller.doCommand(by: english.action, command: [:])
        precondition(InputLanguageChoice.shared.current == .english && controller.menu()!.items[1].state == .on)
        controller.doCommand(by: korean.action, command: [:])
        precondition(InputLanguageChoice.shared.current == .korean && controller.menu()!.items[0].state == .on)
        let item = menu.items[2]
        precondition(item.state == .off && item.isEnabled)
        precondition(controller.responds(to: item.action))
        controller.doCommand(by: item.action, command: [:])
        precondition(InputSettings.shared.switchToEnglishOnEscape && controller.menu()!.items[2].state == .on)
        controller.doCommand(by: item.action, command: [:])
        precondition(!InputSettings.shared.switchToEnglishOnEscape && controller.menu()!.items[2].state == .off)
        checkControllerOrdering(server: server)
        print("IMK menu action and both check states passed")
    }
}
