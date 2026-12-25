import ImageIO
import SwiftUI

struct ItemRow: View {
    let item: ClipItem
    let isSelected: Bool
    let store: HistoryStore
    let paste: () -> Void
    /// `nil` para imagens e arquivos.
    let edit: (() -> Void)?
    let pin: () -> Void
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 2) {
            // Não é um Button: no macOS o botão engole o gesto de arrastar.
            HStack(spacing: 10) {
                icon.frame(width: 34, height: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).lineLimit(1).truncationMode(.tail)
                    Text(subtitle).font(.caption).opacity(0.75).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture(perform: paste)
            .onDrag { DragProvider.make(for: item, store: store) }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { paste() }

            if let edit {
                Button(action: edit) { Image(systemName: "pencil") }
                    .help("Editar (⌘E)")
                    .accessibilityLabel("Editar")
            }

            Button(action: pin) { Image(systemName: item.isPinned ? "star.fill" : "star") }
                .help(item.isPinned ? "Desafixar (⌘P)" : "Fixar (⌘P)")
                .accessibilityLabel(item.isPinned ? "Desafixar" : "Fixar")
            Button(action: remove) { Image(systemName: "xmark") }
                .help("Apagar (⌘⌫)")
                .accessibilityLabel("Apagar item")
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 8)
        .frame(height: 46)
        .foregroundStyle(isSelected ? Color.white : Color.primary)
        .background(isSelected ? Color.accentColor : .clear, in: RoundedRectangle(cornerRadius: 8))
    }

    private var title: String {
        let line = String(item.text.prefix(200)).trimmingCharacters(in: .whitespacesAndNewlines)
        return line.replacingOccurrences(of: "\n", with: " ⏎ ")
    }

    private var subtitle: String {
        var parts = [item.sourceApp, item.date.formatted(.relative(presentation: .named))].compactMap { $0 }
        if item.isFormatted { parts.append("com formatação") }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder private var icon: some View {
        if item.kind == .image, let name = item.imageFile,
           let thumbnail = Thumbnails.image(at: store.blobURL(name), maxPixels: 72) {
            Image(nsImage: thumbnail).resizable().scaledToFit()
        } else {
            Image(systemName: symbol)
        }
    }

    private var symbol: String {
        switch item.kind {
        case .text: "textformat"
        case .url: "link"
        case .image: "photo"
        case .files: "doc"
        }
    }
}

/// Miniaturas reduzidas, para não decodificar imagens inteiras a cada redesenho.
@MainActor
enum Thumbnails {
    private static let cache = NSCache<NSString, NSImage>()

    static func image(at url: URL, maxPixels: Int) -> NSImage? {
        let key = "\(url.path)@\(maxPixels)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        let image = NSImage(cgImage: cgImage, size: .zero)
        cache.setObject(image, forKey: key)
        return image
    }
}
