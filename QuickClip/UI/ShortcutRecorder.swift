import AppKit
import SwiftUI

/// Botão que captura a próxima combinação de teclas.
struct ShortcutRecorder: View {
    let shortcut: Shortcut
    let onStart: () -> Void
    let onFinish: (Shortcut?) -> Void

    @State private var monitor: Any?

    var body: some View {
        Button(monitor == nil ? shortcut.display : "Pressione o atalho… (esc cancela)") {
            monitor == nil ? start() : finish(nil)
        }
        .onDisappear {
            if monitor != nil { finish(nil) }
        }
    }

    private func start() {
        onStart()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                finish(nil)
            } else if let shortcut = Self.shortcut(from: event) {
                finish(shortcut)
            }
            return nil
        }
    }

    private func finish(_ result: Shortcut?) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        onFinish(result)
    }

    private static func shortcut(from event: NSEvent) -> Shortcut? {
        var modifiers: UInt32 = 0
        if event.modifierFlags.contains(.command) { modifiers |= Shortcut.command }
        if event.modifierFlags.contains(.shift) { modifiers |= Shortcut.shift }
        if event.modifierFlags.contains(.option) { modifiers |= Shortcut.option }
        if event.modifierFlags.contains(.control) { modifiers |= Shortcut.control }

        let special: [UInt16: String] = [36: "↩", 48: "⇥", 49: "Espaço", 51: "⌫", 123: "←", 124: "→", 125: "↓", 126: "↑"]
        let label = special[event.keyCode] ?? event.characters(byApplyingModifiers: [])?.uppercased() ?? ""
        let result = Shortcut(keyCode: UInt32(event.keyCode), modifiers: modifiers, keyLabel: label)
        return result.isValid && !label.isEmpty ? result : nil
    }
}
