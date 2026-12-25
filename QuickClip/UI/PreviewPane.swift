import SwiftUI

struct PreviewPane: View {
    let item: ClipItem?
    let store: HistoryStore

    var body: some View {
        Group {
            if let item {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Text([item.sourceApp, item.date.formatted(date: .abbreviated, time: .shortened)]
                            .compactMap { $0 }.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        content(item)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                }
            } else {
                Text("Nada selecionado").foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private func content(_ item: ClipItem) -> some View {
        if item.kind == .image, let name = item.imageFile,
           let image = Thumbnails.image(at: store.blobURL(name), maxPixels: 600) {
            Image(nsImage: image).resizable().scaledToFit()
            Text(item.text).font(.caption)
        } else {
            // Limita o trecho exibido para textos muito grandes não travarem o painel.
            Text(String(item.text.prefix(5_000))).textSelection(.enabled)
        }
    }
}
