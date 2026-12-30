import Foundation

/// Marks what was removed from the original and what was added to the result.
struct TextComparison: Equatable, Sendable {
    struct Run: Equatable, Sendable {
        var text: String
        var isChanged: Bool
    }

    var original: [Run]
    var enhanced: [Run]

    init(original: String, enhanced: String) {
        self.init(marking: original, enhanced)
        // When little was kept, marks would cover nearly everything and tell nothing.
        let kept = self.enhanced.lazy.filter { !$0.isChanged }.map(\.text.count).reduce(0, +)
        if kept * 5 < enhanced.count {
            self.original = [Run(text: original, isChanged: false)]
            self.enhanced = [Run(text: enhanced, isChanged: false)]
        }
    }

    private init(marking original: String, _ enhanced: String) {
        var old = Self.words(in: original)
        var new = Self.words(in: enhanced)
        // The diff cost grows with the square of the changes, so long texts are compared line by line.
        if old.count + new.count > 3000 {
            old = Self.lines(in: original)
            new = Self.lines(in: enhanced)
        }

        var oldChanged = [Bool](repeating: false, count: old.count)
        var newChanged = [Bool](repeating: false, count: new.count)
        for change in new.difference(from: old) {
            switch change {
            case .remove(let offset, _, _): oldChanged[offset] = true
            case .insert(let offset, _, _): newChanged[offset] = true
            }
        }
        self.original = Self.runs(old, oldChanged)
        self.enhanced = Self.runs(new, newChanged)
    }

    /// Latin words stay whole. Chinese, Japanese and punctuation are compared character by character.
    static func words(in text: String) -> [String] {
        var tokens: [String] = []
        var word = ""
        for character in text {
            if character.isASCII, character.isLetter || character.isNumber {
                word.append(character)
            } else {
                if !word.isEmpty { tokens.append(word); word = "" }
                tokens.append(String(character))
            }
        }
        if !word.isEmpty { tokens.append(word) }
        return tokens
    }

    private static func lines(in text: String) -> [String] {
        text.split(separator: "\n", omittingEmptySubsequences: false).map { $0 + "\n" }
    }

    private static func runs(_ tokens: [String], _ changed: [Bool]) -> [Run] {
        var flags = changed
        // A single matching character between two changes is a coincidence, and showing it only adds noise.
        for index in flags.indices.dropFirst().dropLast()
        where !changed[index] && changed[index - 1] && changed[index + 1] && tokens[index].count == 1 {
            flags[index] = true
        }
        var result: [Run] = []
        for (token, isChanged) in zip(tokens, flags) {
            if result.last?.isChanged == isChanged {
                result[result.count - 1].text += token
            } else {
                result.append(Run(text: token, isChanged: isChanged))
            }
        }
        return result
    }
}
