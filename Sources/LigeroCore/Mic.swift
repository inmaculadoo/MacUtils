/// Settings of the Mic module (SPEC §4.14): mute the microphone with a
/// shortcut, in every app, with a menu bar indicator while muted.
public struct MicSettings: ModuleSettings {
    public var shortcut: KeyCombo?
    /// A crossed-out microphone in the menu bar while muted.
    public var showIndicator: Bool

    public init(shortcut: KeyCombo?, showIndicator: Bool) {
        self.shortcut = shortcut
        self.showIndicator = showIndicator
    }

    public static let `default` = MicSettings(
        shortcut: KeyCombo(keyCode: KeyCode.m, modifiers: [.control, .option, .command]),
        showIndicator: true
    )

    enum CodingKeys: String, CodingKey { case shortcut, showIndicator }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        shortcut = c.contains(.shortcut) ? c.value(.shortcut, or: nil) : Self.default.shortcut
        showIndicator = c.value(.showIndicator, or: true)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(shortcut, forKey: .shortcut) // explicit null = "no shortcut"
        try c.encode(showIndicator, forKey: .showIndicator)
    }
}

/// How to mute an input device: its mute switch when it has a settable one,
/// otherwise its input volume set to 0 (and put back on unmute).
public enum MicMuteMethod: Equatable, Sendable {
    case muteProperty
    case volume(restoreTo: Double)
    case unsupported

    public static func choose(muteSettable: Bool, volume: Double?) -> MicMuteMethod {
        if muteSettable { return .muteProperty }
        if let volume { return .volume(restoreTo: volume > 0 ? volume : 0.75) }
        return .unsupported
    }
}
