import AppKit
@preconcurrency import CoreGraphics
import UniformTypeIdentifiers

private final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Captura a tela onde está o mouse e abre o editor por cima dela.
@MainActor
final class ScreenshotController {
    private var panel: NSPanel?
    private var isStarting = false

    func start() {
        guard panel == nil, !isStarting else { return }
        guard CGPreflightScreenCaptureAccess() else {
            askForPermission()
            return
        }

        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main,
              let displayID = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
        else { return }

        isStarting = true
        Task { @MainActor in
            defer { isStarting = false }
            // Espera o painel e o menu do app saírem da tela.
            try? await Task.sleep(for: .milliseconds(250))
            do {
                let image = try await ScreenCapture.image(
                    displayID: displayID,
                    width: Int(screen.frame.width * screen.backingScaleFactor),
                    height: Int(screen.frame.height * screen.backingScaleFactor)
                )
                show(image, on: screen)
            } catch {
                alert("Não foi possível capturar a tela", error.localizedDescription)
            }
        }
    }

    private func show(_ image: CGImage, on screen: NSScreen) {
        let panel = OverlayPanel(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none

        let view = OverlayView(image: image, size: screen.frame.size, scale: screen.backingScaleFactor)
        view.onFinish = { [weak self] action, data in self?.finish(action, data) }
        panel.contentView = view
        panel.setFrame(screen.frame, display: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(view)
        self.panel = panel
    }

    private func finish(_ action: EditorAction, _ data: Data?) {
        panel?.orderOut(nil)
        panel = nil
        guard let data else { return }

        if action == .copy {
            // O monitor percebe a mudança e guarda a captura no histórico.
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setData(data, forType: .png)
        } else if action == .save {
            save(data)
        }
    }

    private func save(_ data: Data) {
        let dialog = NSSavePanel()
        dialog.allowedContentTypes = [.png]
        let date = Date().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false).timeSeparator(.omitted))
        dialog.nameFieldStringValue = "Captura \(date).png"
        NSApp.activate(ignoringOtherApps: true)
        guard dialog.runModal() == .OK, let url = dialog.url else { return }
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            alert("Não foi possível salvar", error.localizedDescription)
        }
    }

    private func askForPermission() {
        // Registra o app na lista de Gravação de Tela.
        _ = CGRequestScreenCaptureAccess()
        alert(
            "Permita a Gravação de Tela",
            "Em Ajustes do Sistema › Privacidade e Segurança › Gravação de Tela, ative o QuickClip. "
                + "Depois, encerre o app e abra de novo."
        )
    }

    private func alert(_ title: String, _ message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}
