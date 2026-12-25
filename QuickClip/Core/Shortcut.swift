/// Atalho global no formato esperado pela API Carbon.
public struct Shortcut: Codable, Equatable, Sendable {
    public static let command: UInt32 = 1 << 8
    public static let shift: UInt32 = 1 << 9
    public static let option: UInt32 = 1 << 11
    public static let control: UInt32 = 1 << 12

    public var keyCode: UInt32
    public var modifiers: UInt32
    public var keyLabel: String

    public init(keyCode: UInt32, modifiers: UInt32, keyLabel: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyLabel = keyLabel
    }

    /// ⌃⌘V
    public static let standard = Shortcut(keyCode: 9, modifiers: control | command, keyLabel: "V")

    /// Shift sozinho não basta para um atalho global.
    public var isValid: Bool {
        modifiers & (Self.command | Self.control | Self.option) != 0
    }

    public var display: String {
        var result = ""
        if modifiers & Self.control != 0 { result += "⌃" }
        if modifiers & Self.option != 0 { result += "⌥" }
        if modifiers & Self.shift != 0 { result += "⇧" }
        if modifiers & Self.command != 0 { result += "⌘" }
        return result + keyLabel
    }
}
