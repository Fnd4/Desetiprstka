import Foundation
import Testing

@Suite("CustomTextNormalizer")
struct CustomTextNormalizerTests {
    @Test func typographyBecomesKeyboardCharacters() {
        let text = CustomTextNormalizer.prepare("„Ahoj“ – řekl… a šel’", layout: .czechQWERTZ)
        #expect(text.text == "\"Ahoj\" - řekl... a šel'")
        #expect(!text.isSimplified)
    }

    @Test func whitespaceCollapses() {
        let text = CustomTextNormalizer.normalize("  Ahoj\r\n\n\tsvěte\u{00A0} tady  ", layout: .czechQWERTZ)
        #expect(text == "Ahoj světe tady")
    }

    @Test func czechKeepsDiacritics() {
        let source = "Příliš žluťoučký kůň úpěl ďábelské ódy, ŘEKA Čech"
        let result = CustomTextNormalizer.prepare(source, layout: .czechQWERTY)
        #expect(result.text == source)
        #expect(!result.isSimplified)
    }

    @Test func decomposedAccentsAreComposed() {
        #expect(CustomTextNormalizer.normalize("c\u{030C}a\u{0301}st", layout: .czechQWERTZ) == "část")
    }

    @Test("Na anglické klávesnici zmizí háčky", arguments: [KeyboardLayoutKind.usQWERTY, .ukQWERTY])
    func englishLayoutDropsAccents(layout: KeyboardLayoutKind) {
        let result = CustomTextNormalizer.prepare("Příliš žluťoučký café", layout: layout)
        #expect(result.text == "Prilis zlutoucky cafe")
        #expect(result.isSimplified)
    }

    @Test func similarLettersAreReplaced() {
        let result = CustomTextNormalizer.prepare("Łódź, straße ½ ﬁn", layout: .czechQWERTZ)
        #expect(result.text == "Lódz, strasse 1/2 fin")
        #expect(result.isSimplified)
    }

    @Test func untypeableCharactersAreLeftOut() {
        let result = CustomTextNormalizer.prepare("Ahoj 🎉 světe 漢字 ok", layout: .czechQWERTZ)
        #expect(result.text == "Ahoj světe ok")
        #expect(result.isSimplified)
    }

    @Test func invisibleCharactersDisappearSilently() {
        let result = CustomTextNormalizer.prepare("\u{FEFF}slo\u{00AD}vo\u{200B}", layout: .czechQWERTZ)
        #expect(result.text == "slovo")
        #expect(!result.isSimplified)
    }

    /// Nejdůležitější záruka: na žádném znaku se cvičení nezasekne.
    @Test("Výsledek jde vždycky napsat", arguments: KeyboardLayoutKind.allCases)
    func resultIsAlwaysTypeable(layout: KeyboardLayoutKind) {
        var source = ""
        for value in UInt32(0x20)...0x2FFF {
            if let scalar = Unicode.Scalar(value) { source.unicodeScalars.append(scalar) }
            source.append(" ")
            if source.unicodeScalars.count > 3000 {
                check(source, layout: layout)
                source = ""
            }
        }
        check(source, layout: layout)
    }

    private func check(_ source: String, layout: KeyboardLayoutKind) {
        let bad = CustomTextNormalizer.normalize(source, layout: layout)
            .filter { !CustomTextNormalizer.isTypeable($0, on: layout) }
        #expect(bad.isEmpty, "\(layout): \(bad)")
    }

    @Test func longTextIsCutAtWord() {
        let result = CustomTextNormalizer.prepare(String(repeating: "slovo ", count: 2000), layout: .czechQWERTZ)
        #expect(result.isTruncated)
        #expect(result.text.count <= CustomTextNormalizer.maxLength)
        #expect(result.text.hasSuffix("slovo"))
    }

    @Test func textAtLimitIsNotCut() {
        let source = String(repeating: "a", count: CustomTextNormalizer.maxLength)
        let result = CustomTextNormalizer.prepare(source, layout: .czechQWERTZ)
        #expect(!result.isTruncated)
        #expect(result.text == source)
    }

    @Test func emptyInputStaysEmpty() {
        #expect(CustomTextNormalizer.prepare(" \n ", layout: .usQWERTY) == .init())
    }
}
