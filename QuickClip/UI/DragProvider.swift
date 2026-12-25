import AppKit
import UniformTypeIdentifiers

/// Conteúdo entregue ao arrastar um item para outro app. Não usa a área de transferência.
enum DragProvider {
    static func make(for item: ClipItem, store: HistoryStore) -> NSItemProvider {
        switch item.kind {
        case .image:
            guard let name = item.imageFile,
                  let provider = NSItemProvider(contentsOf: store.blobURL(name))
            else { return NSItemProvider() }
            provider.suggestedName = "Imagem QuickClip"
            return provider

        case .files:
            // O arraste do SwiftUI leva um só item: vai o primeiro arquivo.
            guard let path = item.text.split(separator: "\n").first,
                  let provider = NSItemProvider(contentsOf: URL(fileURLWithPath: String(path)))
            else { return NSItemProvider() }
            return provider

        case .text, .url:
            let provider = NSItemProvider()
            // A ordem importa: os formatos mais ricos vêm primeiro.
            if let rtf = store.blob(item.rtfFile) {
                register(rtf, as: .rtf, in: provider)
            }
            register(Data(item.text.utf8), as: .utf8PlainText, in: provider)
            return provider
        }
    }

    private static func register(_ data: Data, as type: UTType, in provider: NSItemProvider) {
        provider.registerDataRepresentation(forTypeIdentifier: type.identifier, visibility: .all) { completion in
            completion(data, nil)
            return nil
        }
    }
}
