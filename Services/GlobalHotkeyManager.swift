import AppKit

/// Registra una combinación global para alternar el temporizador desde cualquier app.
final class GlobalHotkeyManager {
    static let shared = GlobalHotkeyManager()

    private var monitor: Any?
    private let hotkey: Hotkey

    private init(hotkey: Hotkey = .init(keyCode: 49, modifiers: [.command, .option])) {
        self.hotkey = hotkey
    }

    func startListening(action: @escaping () -> Void) {
        stopListening()
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { event in
            guard self.hotkey.matches(event: event) else { return }
            action()
        }
    }

    func stopListening() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}

/// Representa una combinación de tecla/modificadores.
struct Hotkey {
    let keyCode: UInt16
    let modifiers: NSEvent.ModifierFlags

    func matches(event: NSEvent) -> Bool {
        guard event.keyCode == keyCode else { return false }
        let required = modifiers.union(.deviceIndependentFlagsMask)
        let current = event.modifierFlags.union(.deviceIndependentFlagsMask)
        return current.isSuperset(of: required)
    }
}
