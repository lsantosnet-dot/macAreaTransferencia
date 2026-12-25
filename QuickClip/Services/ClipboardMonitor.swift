import AppKit
import CryptoKit

/// Observa `NSPasteboard.general.changeCount` a cada 0,5 s.
@MainActor
final class ClipboardMonitor {
    private unowned let model: AppModel
    private let pasteboard = NSPasteboard.general
    private var changeCount: Int
    private var timer: Timer?

    private static let maxBlobSize = 20 * 1024 * 1024
    private static let maxTextLength = 1_000_000

    init(model: AppModel) {
        self.model = model
        changeCount = NSPasteboard.general.changeCount
    }

    func start() {
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Chamado depois que o próprio app escreve na área de transferência.
    func skipCurrentChange() {
        changeCount = pasteboard.changeCount
    }

    private func poll() {
        guard pasteboard.changeCount != changeCount else { return }
        changeCount = pasteboard.changeCount
        // Pausado: a mudança é consumida, para não ser capturada ao retomar.
        guard !model.settings.isPaused, let item = readItem() else { return }
        model.add(item)
    }

    private func readItem() -> ClipItem? {
        let types = Set((pasteboard.types ?? []).map(\.rawValue))
        // Convenções de http://nspasteboard.org usadas por gerenciadores de senha.
        if types.contains("org.nspasteboard.TransientType") { return nil }
        if model.settings.ignorePasswords,
           types.contains("org.nspasteboard.ConcealedType") || types.contains("com.agilebits.onepassword") {
            return nil
        }

        let app = NSWorkspace.shared.frontmostApplication?.localizedName

        // Arquivos vêm antes: o Finder também coloca o ícone como imagem.
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL], !urls.isEmpty {
            return ClipItem(kind: .files, text: urls.map(\.path).joined(separator: "\n"), sourceApp: app)
        }

        let text = pasteboard.string(forType: .string)
        let hasImage = pasteboard.availableType(from: [.png, .tiff]) != nil

        if let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           !(hasImage && ClipItem.kind(forText: text) == .url) {
            return textItem(text, app: app)
        }
        return hasImage ? imageItem(app: app) : nil
    }

    private func textItem(_ text: String, app: String?) -> ClipItem? {
        guard text.utf16.count <= Self.maxTextLength else { return nil }
        var item = ClipItem(kind: ClipItem.kind(forText: text), text: text, sourceApp: app)
        // Não grava blobs de uma cópia que será descartada.
        guard model.history.items.first?.fingerprint != item.fingerprint else { return nil }
        item.rtfFile = saveBlob(.rtf, fileExtension: "rtf")
        item.htmlFile = saveBlob(.html, fileExtension: "html")
        return item
    }

    private func imageItem(app: String?) -> ClipItem? {
        guard model.settings.saveImages else { return nil }
        var png = pasteboard.data(forType: .png)
        if png == nil, let tiff = pasteboard.data(forType: .tiff) {
            png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
        }
        guard let png, png.count <= Self.maxBlobSize, let bitmap = NSBitmapImageRep(data: png) else { return nil }

        let hash = SHA256.hash(data: png).map { String(format: "%02x", $0) }.joined()
        let fingerprint = "image:\(hash)"
        guard model.history.items.first?.fingerprint != fingerprint,
              let file = try? model.store.writeBlob(png, fileExtension: "png")
        else { return nil }

        return ClipItem(
            kind: .image,
            text: "Imagem \(bitmap.pixelsWide) × \(bitmap.pixelsHigh)",
            fingerprint: fingerprint,
            sourceApp: app,
            imageFile: file
        )
    }

    private func saveBlob(_ type: NSPasteboard.PasteboardType, fileExtension: String) -> String? {
        guard let data = pasteboard.data(forType: type), data.count <= Self.maxBlobSize else { return nil }
        return try? model.store.writeBlob(data, fileExtension: fileExtension)
    }
}
