import Foundation

/// Připraví vložený text k opisu: sjednotí typografické znaky na ty,
/// které jdou napsat na zvolené klávesnici, a odstraní řádkování a nepsatelné znaky.
///
/// Při cvičení kurzor na chybě čeká na správný znak. Jediný nepsatelný znak
/// by proto cvičení zasekl – výsledek smí obsahovat jen to, co napsat jde.
enum CustomTextNormalizer {
    static let maxLength = 6000
    static let minLength = 10

    struct Prepared: Equatable {
        var text = ""
        /// Text byl delší než `maxLength`.
        var isTruncated = false
        /// Některé znaky na klávesnici nejsou, takže se nahradily nebo vynechaly.
        var isSimplified = false
    }

    /// Typografie, kterou píše editor, ne klávesnice. Nahrazuje se bez upozornění.
    private static let typography: [Character: String] = [
        "„": "\"", "“": "\"", "”": "\"", "‟": "\"", "«": "\"", "»": "\"", "″": "\"",
        "‚": "'", "‘": "'", "’": "'", "‛": "'", "‹": "'", "›": "'", "′": "'", "´": "'",
        "–": "-", "—": "-", "―": "-", "−": "-", "‐": "-", "‑": "-", "•": "-", "·": "-",
        "…": "...", "×": "x", "€": "EUR", "→": "->", "⁄": "/",
    ]

    static func normalize(_ input: String, layout: KeyboardLayoutKind = .current) -> String {
        prepare(input, layout: layout).text
    }

    static func prepare(_ input: String, layout: KeyboardLayoutKind = .current) -> Prepared {
        var prepared = Prepared()
        var output: [Character] = []

        func append(_ character: Character) {
            // Více mezer za sebou → jedna, na začátku žádná.
            if character == " ", output.last ?? " " == " " { return }
            output.append(character)
        }

        for character in input.precomposedStringWithCanonicalMapping {
            // O jeden znak víc, abychom poznali, že se text nevešel.
            if output.count > maxLength { break }

            if character.isWhitespace {
                append(" ")
            } else if let replacement = typography[character] {
                replacement.forEach(append)
            } else if isTypeable(character, on: layout) {
                append(character)
            } else if !isInvisible(character) {
                prepared.isSimplified = true
                simplified(character, for: layout).forEach(append)
            }
        }

        if output.count > maxLength {
            prepared.isTruncated = true
            output = Array(output.prefix(maxLength))
            // Neutínat uprostřed slova.
            if let space = output.lastIndex(of: " ") { output = Array(output[..<space]) }
        }
        if output.last == " " { output.removeLast() }
        prepared.text = String(output)
        return prepared
    }

    /// Znaky, které na české klávesnici Macu nejdou napsat přímo (velká písmena s diakritikou).
    static func hardCharacters(in text: String) -> Set<Character> {
        Set(text.filter { character in
            character.isUppercase && !character.isASCII && character.isLetter
        })
    }

    // MARK: - Pomocné

    /// Jde znak na daném rozložení napsat?
    static func isTypeable(_ character: Character, on kind: KeyboardLayoutKind) -> Bool {
        // Všechno z ASCII umí každé rozložení (na české klávesnici případně s Option).
        if let value = character.asciiValue { return (32...126).contains(value) }
        if kind.layout.stroke(for: character) != nil { return true }
        // Háčky a čárky přes mrtvou klávesu má jen česká klávesnice.
        guard kind.isCzech, let lower = character.lowercased().first, character.lowercased().count == 1 else { return false }
        return TypingMetrics.deadKeyCosts[lower] != nil
    }

    /// Nejbližší psatelná podoba („ł“ → „l“, „½“ → „1/2“), nebo nic.
    private static func simplified(_ character: Character, for kind: KeyboardLayoutKind) -> [Character] {
        let compatible = String(character).precomposedStringWithCompatibilityMapping
            .replacingOccurrences(of: "\u{2044}", with: "/")
        let latin = compatible.applyingTransform(StringTransform("Latin-ASCII"), reverse: false) ?? compatible
        for candidate in [compatible, latin] {
            let characters = Array(candidate)
            if !characters.isEmpty, characters.allSatisfy({ isTypeable($0, on: kind) }) { return characters }
        }
        return []
    }

    /// Měkké pomlčky, značky pořadí bajtů a podobné – vynechají se bez upozornění.
    private static func isInvisible(_ character: Character) -> Bool {
        character.unicodeScalars.allSatisfy {
            $0.properties.isDefaultIgnorableCodePoint || $0.properties.generalCategory == .control
        }
    }
}
