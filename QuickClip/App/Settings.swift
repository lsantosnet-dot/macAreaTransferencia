import Foundation
import Observation

enum PanelPosition: String, CaseIterable, Identifiable {
    case cursor, center
    var id: Self { self }
    var title: String { self == .cursor ? "Junto ao cursor" : "No centro da tela" }
}

/// Preferências salvas em UserDefaults.
@MainActor
@Observable
final class Settings {
    private let defaults = UserDefaults.standard

    var position: PanelPosition { didSet { defaults.set(position.rawValue, forKey: "position") } }
    var showPreview: Bool { didSet { defaults.set(showPreview, forKey: "showPreview") } }
    var saveImages: Bool { didSet { defaults.set(saveImages, forKey: "saveImages") } }
    var ignorePasswords: Bool { didSet { defaults.set(ignorePasswords, forKey: "ignorePasswords") } }
    var historyLimit: Int { didSet { defaults.set(historyLimit, forKey: "historyLimit") } }
    var isPaused: Bool { didSet { defaults.set(isPaused, forKey: "isPaused") } }
    var shortcut: Shortcut { didSet { defaults.set(try? JSONEncoder().encode(shortcut), forKey: "shortcut") } }

    init() {
        defaults.register(defaults: ["saveImages": true, "ignorePasswords": true, "historyLimit": 200])
        position = PanelPosition(rawValue: defaults.string(forKey: "position") ?? "") ?? .cursor
        showPreview = defaults.bool(forKey: "showPreview")
        saveImages = defaults.bool(forKey: "saveImages")
        ignorePasswords = defaults.bool(forKey: "ignorePasswords")
        historyLimit = defaults.integer(forKey: "historyLimit")
        isPaused = defaults.bool(forKey: "isPaused")
        shortcut = defaults.data(forKey: "shortcut")
            .flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) } ?? .standard
    }
}
