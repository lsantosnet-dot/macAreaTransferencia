import Foundation

public enum ClipKind: String, Codable, Sendable {
    case text, url, image, files
}

public struct ClipItem: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var kind: ClipKind
    /// Texto, URL, caminhos de arquivos (um por linha) ou descrição da imagem.
    public var text: String
    /// Identifica o conteúdo, para descartar cópias repetidas.
    public var fingerprint: String
    public var date: Date
    public var sourceApp: String?
    public var isPinned: Bool
    /// Nomes dos arquivos binários (imagem e formatação) na pasta de blobs.
    public var imageFile: String?
    public var rtfFile: String?
    public var htmlFile: String?

    public init(
        id: UUID = UUID(),
        kind: ClipKind,
        text: String,
        fingerprint: String? = nil,
        date: Date = Date(),
        sourceApp: String? = nil,
        isPinned: Bool = false,
        imageFile: String? = nil,
        rtfFile: String? = nil,
        htmlFile: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.text = text
        self.fingerprint = fingerprint ?? "\(kind.rawValue):\(text)"
        self.date = date
        self.sourceApp = sourceApp
        self.isPinned = isPinned
        self.imageFile = imageFile
        self.rtfFile = rtfFile
        self.htmlFile = htmlFile
    }

    public var blobFiles: [String] {
        [imageFile, rtfFile, htmlFile].compactMap { $0 }
    }

    public var isEditable: Bool {
        kind == .text || kind == .url
    }

    public var isFormatted: Bool {
        rtfFile != nil || htmlFile != nil
    }

    public static func kind(forText text: String) -> ClipKind {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              trimmed.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased()
        else { return .text }

        switch scheme {
        case "http", "https", "ftp":
            return (url.host ?? "").isEmpty ? .text : .url
        case "mailto":
            return trimmed.contains("@") ? .url : .text
        default:
            return .text
        }
    }
}
