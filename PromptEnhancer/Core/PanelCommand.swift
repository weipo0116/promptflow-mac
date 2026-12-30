import Foundation

/// Everything the panel can do from the keyboard.
enum PanelCommand: Equatable, Sendable {
    case mode(EnhanceMode)
    case run, stop, copyResult, toggleComparison, toggleHistory, openSettings, newPrompt

    struct Modifiers: OptionSet, Sendable {
        let rawValue: Int
        static let command = Modifiers(rawValue: 1)
        static let shift = Modifiers(rawValue: 2)
        static let option = Modifiers(rawValue: 4)
        static let control = Modifiers(rawValue: 8)
    }

    /// `characters` can hold a Zhuyin symbol while a Chinese input method is active, so the key position is the fallback.
    static func resolve(characters: String?, keyCode: UInt16, modifiers: Modifiers) -> PanelCommand? {
        let typed = characters?.lowercased().first.flatMap { $0.isASCII ? $0 : nil }
        guard let key = typed ?? usKeys[keyCode] else { return nil }

        if modifiers == [.command, .shift] {
            return key == "c" ? .copyResult : nil
        }
        guard modifiers == .command else { return nil }
        switch key {
        case "1"..."5":
            return .mode(EnhanceMode.allCases[key.wholeNumberValue! - 1])
        case "r", "\r": return .run
        case ".": return .stop
        case "d": return .toggleComparison
        case "y": return .toggleHistory
        case "n": return .newPrompt
        case ",": return .openSettings
        default: return nil
        }
    }

    private static let usKeys: [UInt16: Character] = [
        18: "1", 19: "2", 20: "3", 21: "4", 23: "5",
        15: "r", 36: "\r", 47: ".", 2: "d", 16: "y", 45: "n", 43: ",", 8: "c",
    ]
}
