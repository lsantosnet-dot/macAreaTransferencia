import Cocoa
import FinderSync

/// Adiciona "QuickClip - Histórico" ao botão direito no Desktop e no fundo das pastas.
final class FinderSync: FIFinderSync {
    override init() {
        super.init()
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        guard menuKind == .contextualMenuForContainer else { return nil }
        let menu = NSMenu(title: "")
        let item = menu.addItem(
            withTitle: "QuickClip - Histórico",
            action: #selector(openHistory(_:)),
            keyEquivalent: ""
        )
        item.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: nil)
        return menu
    }

    @IBAction func openHistory(_ sender: AnyObject?) {
        guard let url = URL(string: "quickclip://open") else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        // Não ativa o app: o Finder continua sendo o destino do ⌘V.
        configuration.activates = false
        NSWorkspace.shared.open(url, configuration: configuration, completionHandler: nil)
    }
}
