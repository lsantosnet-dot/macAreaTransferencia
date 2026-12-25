import AppKit
import ApplicationServices

enum PasteMode {
    case paste, plainText, copyOnly
}

@MainActor
enum PasteService {
    /// Versões recentes do macOS separam a permissão de enviar teclas da de Acessibilidade.
    static var hasAccessibility: Bool { AXIsProcessTrusted() || CGPreflightPostEventAccess() }

    /// Pede a permissão. O sistema só mostra o aviso na primeira vez.
    static func requestAccessibility() {
        // Valor de kAXTrustedCheckOptionPrompt, que o Swift 6 não deixa ler diretamente.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        _ = CGRequestPostEventAccess()
    }

    /// Para os botões do app: pede a permissão e abre Privacidade e Segurança,
    /// para que o clique sempre tenha efeito. O nome da seção varia entre versões do macOS.
    static func openPermissionSettings() {
        requestAccessibility()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security") {
            NSWorkspace.shared.open(url)
        }
    }

    static func write(_ item: ClipItem, plainText: Bool, store: HistoryStore) -> Bool {
        let pasteboard = NSPasteboard.general

        if item.kind == .image {
            guard let data = store.blob(item.imageFile) else { return false }
            pasteboard.clearContents()
            return pasteboard.setData(data, forType: .png)
        }

        pasteboard.clearContents()

        if item.kind == .files, !plainText {
            let urls = item.text.split(separator: "\n").map { URL(fileURLWithPath: String($0)) as NSURL }
            return pasteboard.writeObjects(urls)
        }

        let entry = NSPasteboardItem()
        entry.setString(item.text, forType: .string)
        if !plainText {
            if let rtf = store.blob(item.rtfFile) { entry.setData(rtf, forType: .rtf) }
            if let html = store.blob(item.htmlFile) { entry.setData(html, forType: .html) }
        }
        return pasteboard.writeObjects([entry])
    }

    /// Ativa o app de destino, se preciso, e envia ⌘V.
    static func paste(into target: NSRunningApplication?) {
        if let target, NSWorkspace.shared.frontmostApplication != target {
            target.activate()
        }
        // Dá tempo para o painel fechar e o foco voltar.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            let source = CGEventSource(stateID: .combinedSessionState)
            let vKey: CGKeyCode = 9
            for keyDown in [true, false] {
                let event = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: keyDown)
                event?.flags = .maskCommand
                event?.post(tap: .cgAnnotatedSessionEventTap)
            }
        }
    }
}
