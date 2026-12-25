import AppKit
import Observation

/// Estado do app: histórico, persistência e captura.
@MainActor
@Observable
final class AppModel {
    let settings = Settings()
    private(set) var history: ClipHistory

    @ObservationIgnored let store: HistoryStore
    @ObservationIgnored private(set) lazy var monitor = ClipboardMonitor(model: self)

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        store = HistoryStore(directory: support.appendingPathComponent("QuickClip", isDirectory: true))
        history = ClipHistory(items: store.load(), limit: settings.historyLimit)
    }

    func add(_ item: ClipItem) {
        // Persiste mesmo quando descartado, para apagar os blobs que sobraram.
        history.add(item)
        persist()
    }

    func promote(_ item: ClipItem) {
        history.promote(item.id)
        persist()
    }

    func togglePin(_ item: ClipItem) {
        history.togglePin(item.id)
        persist()
    }

    func edit(_ id: ClipItem.ID, text: String) {
        history.edit(id, text: text)
        persist()
    }

    func remove(_ item: ClipItem) {
        history.remove(item.id)
        persist()
    }

    func clear() {
        history.clear()
        persist()
    }

    func setHistoryLimit(_ limit: Int) {
        settings.historyLimit = limit
        history.limit = limit
        persist()
    }

    private func persist() {
        do {
            try store.save(history.items)
        } catch {
            NSLog("QuickClip: falha ao salvar o histórico: \(error.localizedDescription)")
        }
    }
}
