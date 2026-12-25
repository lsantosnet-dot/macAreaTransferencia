import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private lazy var panel: PanelController = {
        let controller = PanelController(model: model)
        controller.onOpenSettings = { [weak self] in self?.openSettings() }
        controller.onCapture = { [weak self] in self?.captureScreen() }
        return controller
    }()
    private let hotKey = HotKeyManager()
    private let screenshot = ScreenshotController()
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMainMenu()
        installStatusItem()
        hotKey.onPress = { [weak self] in self?.panel.toggle() }
        if !hotKey.register(model.settings.shortcut) {
            NSLog("QuickClip: não foi possível registrar \(model.settings.shortcut.display)")
        }

        model.monitor.start()
        observePause()
    }

    /// Recebe `quickclip://open`, enviado pela extensão do Finder.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard urls.contains(where: { $0.scheme == "quickclip" && $0.host == "open" }) else { return }
        panel.show()
    }

    /// Abrir o app de novo (Finder, Spotlight) mostra o painel.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        panel.show()
        return false
    }

    // MARK: - Barra de menus

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.target = self
        item.button?.action = #selector(statusItemClicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem = item
        updateStatusIcon()
    }

    private func updateStatusIcon() {
        let paused = model.settings.isPaused
        statusItem?.button?.image = NSImage(
            systemSymbolName: paused ? "pause.circle" : "doc.on.clipboard",
            accessibilityDescription: paused ? "QuickClip (pausado)" : "QuickClip"
        )
    }

    private func observePause() {
        withObservationTracking {
            _ = model.settings.isPaused
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.updateStatusIcon()
                self?.observePause()
            }
        }
    }

    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showStatusMenu()
        } else {
            panel.toggle()
        }
    }

    private func showStatusMenu() {
        let menu = NSMenu()
        add(to: menu, "Abrir histórico", #selector(openPanel))
        add(to: menu, "Capturar tela", #selector(captureScreen))
        add(to: menu, model.settings.isPaused ? "Retomar captura" : "Pausar captura", #selector(togglePause))
        add(to: menu, "Limpar histórico…", #selector(confirmClear))
        menu.addItem(.separator())
        add(to: menu, "Ajustes…", #selector(openSettings))
        menu.addItem(withTitle: "Encerrar QuickClip", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        statusItem?.menu = menu
        statusItem?.button?.performClick(nil)
        statusItem?.menu = nil
    }

    private func add(to menu: NSMenu, _ title: String, _ action: Selector) {
        menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
    }

    @objc private func openPanel() {
        panel.show()
    }

    @objc private func captureScreen() {
        panel.close()
        screenshot.start()
    }

    @objc private func togglePause() {
        model.settings.isPaused.toggle()
    }

    @objc private func confirmClear() {
        let alert = NSAlert()
        alert.messageText = "Limpar o histórico?"
        alert.informativeText = "Os itens fixados serão mantidos."
        alert.addButton(withTitle: "Limpar")
        alert.addButton(withTitle: "Cancelar")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            model.clear()
        }
    }

    // MARK: - Janelas e menu

    @objc private func openSettings() {
        if settingsWindow == nil {
            let view = SettingsView(
                model: model,
                apply: { [weak self] in self?.hotKey.register($0) ?? false },
                suspendShortcut: { [weak self] in self?.hotKey.unregister() }
            )
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = "Ajustes do QuickClip"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    /// Sem um menu Editar, ⌘C, ⌘V e ⌘A não funcionam no campo de busca.
    private func installMainMenu() {
        let edit = NSMenu(title: "Editar")
        edit.addItem(withTitle: "Desfazer", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Recortar", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copiar", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Colar", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Selecionar Tudo", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let window = NSMenu(title: "Janela")
        window.addItem(withTitle: "Fechar", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

        let main = NSMenu()
        for submenu in [NSMenu(title: "QuickClip"), edit, window] {
            let item = NSMenuItem()
            item.submenu = submenu
            main.addItem(item)
        }
        NSApp.mainMenu = main
    }
}
