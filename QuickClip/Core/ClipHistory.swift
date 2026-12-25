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

    /// Troca o texto de um item de texto ou link. A formatação original é descartada,
    /// porque não corresponderia mais ao conteúdo. Texto em branco é ignorado.
    public mutating func edit(_ id: ClipItem.ID, text: String) {
        guard let index = items.firstIndex(where: { $0.id == id }),
              items[index].isEditable,
              items[index].text != text,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return }
        items[index].text = text
        items[index].kind = ClipItem.kind(forText: text)
        items[index].fingerprint = "\(items[index].kind.rawValue):\(text)"
        items[index].rtfFile = nil
        items[index].htmlFile = nil
    }

    public mutating func remove(_ id: ClipItem.ID) {
        items.removeAll { $0.id == id }
    }

    /// Itens fixados sobrevivem à limpeza.
    public mutating func clear() {
        items.removeAll { !$0.isPinned }
    }

    /// Fixados primeiro. A busca ignora maiúsculas e acentos; `kind` filtra por tipo.
    public func search(_ query: String, kind: ClipKind? = nil) -> [ClipItem] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidates = kind.map { kind in items.filter { $0.kind == kind } } ?? items
        let matches = needle.isEmpty ? candidates : candidates.filter {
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
