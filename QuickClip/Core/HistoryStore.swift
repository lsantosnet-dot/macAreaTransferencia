import Foundation

/// Persistência: `history.json` e uma pasta `blobs` dentro de `directory`.
public struct HistoryStore: Sendable {
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    private var indexURL: URL { directory.appendingPathComponent("history.json") }
    private var blobsURL: URL { directory.appendingPathComponent("blobs", isDirectory: true) }

    public func prepare() throws {
        let manager = FileManager.default
        try manager.createDirectory(at: blobsURL, withIntermediateDirectories: true)
        // O histórico pode conter dados sensíveis: só o próprio usuário lê.
        try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
    }

    public func load() -> [ClipItem] {
        guard let data = try? Data(contentsOf: indexURL) else { return [] }
        do {
            return try JSONDecoder().decode([ClipItem].self, from: data)
        } catch {
            // Guarda o arquivo ilegível em vez de sobrescrevê-lo na próxima gravação.
            let backup = directory.appendingPathComponent("history.corrupted-\(UUID().uuidString).json")
            try? FileManager.default.moveItem(at: indexURL, to: backup)
            return []
        }
    }

    public func save(_ items: [ClipItem]) throws {
        try prepare()
        try JSONEncoder().encode(items).write(to: indexURL, options: .atomic)
        removeOrphanBlobs(keeping: Set(items.flatMap(\.blobFiles)))
    }

    public func writeBlob(_ data: Data, fileExtension: String) throws -> String {
        try prepare()
        let name = "\(UUID().uuidString).\(fileExtension)"
        try data.write(to: blobURL(name), options: .atomic)
        return name
    }

    public func blobURL(_ name: String) -> URL {
        blobsURL.appendingPathComponent(name)
    }

    public func blob(_ name: String?) -> Data? {
        guard let name else { return nil }
        return try? Data(contentsOf: blobURL(name))
    }

    private func removeOrphanBlobs(keeping: Set<String>) {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: blobsURL.path)) ?? []
        for name in names where !keeping.contains(name) {
            try? FileManager.default.removeItem(at: blobURL(name))
        }
    }
}
