import Foundation

/// Regras do histórico, sem dependência de AppKit. `items` fica do mais novo para o mais antigo.
public struct ClipHistory: Sendable {
    public private(set) var items: [ClipItem]
    /// Máximo de itens não fixados.
    public var limit: Int {
        didSet { trim() }
    }

    public init(items: [ClipItem] = [], limit: Int = 200) {
        self.items = items
        self.limit = limit
        trim()
    }

    /// Retorna `false` quando a cópia repete a imediatamente anterior.
    @discardableResult
    public mutating func add(_ item: ClipItem) -> Bool {
        if items.first?.fingerprint == item.fingerprint { return false }
        items.insert(item, at: 0)
        trim()
        return true
    }

    /// Leva um item reutilizado para o topo.
    public mutating func promote(_ id: ClipItem.ID, date: Date = Date()) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items.remove(at: index)
        item.date = date
        items.insert(item, at: 0)
    }

    public mutating func togglePin(_ id: ClipItem.ID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isPinned.toggle()
        trim()
    }

    public mutating func remove(_ id: ClipItem.ID) {
        items.removeAll { $0.id == id }
    }

    /// Itens fixados sobrevivem à limpeza.
    public mutating func clear() {
        items.removeAll { !$0.isPinned }
    }

    /// Fixados primeiro. A busca ignora maiúsculas e acentos.
    public func search(_ query: String) -> [ClipItem] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = needle.isEmpty ? items : items.filter {
            $0.text.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) != nil
                || $0.sourceApp?.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
        return matches.filter(\.isPinned) + matches.filter { !$0.isPinned }
    }

    private mutating func trim() {
        var unpinned = 0
        items = items.filter { item in
            if item.isPinned { return true }
            unpinned += 1
            return unpinned <= limit
        }
    }
}
