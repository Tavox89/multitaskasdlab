import AppKit

final class MultiTaskASDLabAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        GlobalHotkeyManager.shared.startListening {
            Task { @MainActor in
                TimerService.shared.toggleFromShortcut()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        GlobalHotkeyManager.shared.stopListening()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        urls.forEach { URLRouter.shared.handle($0) }
    }
}
