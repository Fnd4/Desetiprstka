import Foundation
import Testing

@Suite("ExerciseGenerator")
struct ExerciseGeneratorTests {
    static let homeRow: Set<String> = ["a", "s", "d", "f", "g", "h", "j", "k", "l"]
    static let levels = Array(Difficulty.range)

    let generator = ExerciseGenerator(wordBank: .czech)

    private func make(
        _ keys: Set<String>,
        level: Int,
        weights: [String: Double] = [:],
        length: Int = 150,
        seed: UInt64 = 42
    ) -> Exercise {
        var rng = SeededGenerator(seed: seed)
        return generator.makeExercise(
            knownKeys: keys,
            difficulty: Difficulty(level: level),
            weights: weights,
            targetLength: length,
            using: &rng
        )
    }

    @Test("Jen známé klávesy", arguments: levels)
    func usesOnlyKnownKeys(level: Int) {
        let allowed = Set(Self.homeRow.compactMap(\.first)).union([" "])
        for seed in UInt64(1)...20 {
            let text = make(Self.homeRow, level: level, seed: seed).text
            let unknown = Set(text).subtracting(allowed)
            #expect(unknown.isEmpty, "Úroveň \(level), seed \(seed): neznámé znaky \(unknown) v „\(text)“")
        }
    }

    @Test("Dodrží délku", arguments: levels)
    func reachesTargetLength(level: Int) {
        let exercise = make(Self.homeRow, level: level, length: 120)
        // Generátor započítává mezeru za posledním slovem → může chybět 1 znak.
        #expect(exercise.text.count >= 119)
        #expect(exercise.difficulty.level == level)
        #expect(!exercise.text.hasPrefix(" "))
        #expect(!exercise.text.contains("  "))
    }

    @Test func shortTargetIsRaisedToMinimum() {
        #expect(make(Self.homeRow, level: 1, length: 1).text.count >= 19)
    }

    @Test func sameSeedGivesSameText() {
        #expect(make(Self.homeRow, level: 6, seed: 7) == make(Self.homeRow, level: 6, seed: 7))
        #expect(make(Self.homeRow, level: 6, seed: 7) != make(Self.homeRow, level: 6, seed: 8))
    }

    @Test func emptyKeysFallBackToFJ() {
        let text = make([], level: 1).text
        #expect(Set(text).isSubset(of: ["f", "j", " "]))
    }

    @Test("Velká písmena jen se Shiftem", arguments: levels)
    func capitalsOnlyWithShift(level: Int) {
        let without = make(Self.homeRow, level: level).text
        #expect(!without.contains { $0.isUppercase })
    }

    @Test func shiftEnablesCapitals() {
        let keys = Self.homeRow.union([Curriculum.shiftKey, "e", "o", "i", "t", "n", "r", "."])
        let text = (1...10).map { make(keys, level: Difficulty.firstSentenceLevel, seed: $0).text }.joined()
        #expect(text.contains { $0.isUppercase })
    }

    @Test func digitsAppearOnlyWhenKnown() {
        let withoutDigits = (1...10).map { make(Self.homeRow, level: 1, seed: $0).text }.joined()
        #expect(!withoutDigits.contains { $0.isNumber })

        let withDigits = (1...10).map { make(Self.homeRow.union(["1", "2", "3"]), level: 1, seed: $0).text }.joined()
        #expect(withDigits.contains { $0.isNumber })
        #expect(Set(withDigits.filter(\.isNumber)).isSubset(of: ["1", "2", "3"]))
    }

    @Test func punctuationAppearsOnlyWhenKnown() {
        let keys = Self.homeRow.union([","])
        let text = (1...10).map { make(keys, level: 7, seed: $0).text }.joined()
        #expect(text.contains(","))
        #expect(!text.contains("."))
    }

    @Test func weakKeyAppearsMoreOften() {
        let weights = Dictionary(uniqueKeysWithValues: Self.homeRow.map { ($0, $0 == "k" ? 20.0 : 1.0) })
        let text = make(Self.homeRow, level: 1, weights: weights, length: 2000).text
        let counts = Dictionary(grouping: text.filter { $0 != " " }, by: { $0 }).mapValues(\.count)
        let k = counts["k", default: 0]
        let otherMax = counts.filter { $0.key != "k" }.values.max() ?? 0
        #expect(k > otherMax * 2)
    }

    @Test func focusKeysListHeaviestKeys() {
        let weights: [String: Double] = ["a": 1, "s": 9, "d": 3, "f": 6, "g": 2.6, "h": 1]
        let exercise = make(Self.homeRow, level: 1, weights: weights)
        #expect(exercise.focusKeys == ["s", "f", "d"])
    }

    @Test func noFocusKeysWithoutStandouts() {
        #expect(make(Self.homeRow, level: 1).focusKeys.isEmpty)
    }

    @Test func englishWordBankWorks() {
        let keys: Set<String> = ["a", "s", "d", "f", "j", "k", "l", "e", "r", "t", "o", "i", "n"]
        var rng = SeededGenerator(seed: 3)
        let exercise = ExerciseGenerator(wordBank: .english).makeExercise(
            knownKeys: keys, difficulty: Difficulty(level: 5), weights: [:], targetLength: 100, using: &rng
        )
        let allowed = Set(keys.compactMap(\.first)).union([" "])
        #expect(Set(exercise.text).isSubset(of: allowed))
    }

    /// Každá klávesa osnovy se musí v textech opravdu objevit.
    @Test("Osnova se dá procvičit celá", arguments: PracticeLanguage.allCases)
    func everyCurriculumKeyIsGenerated(language: PracticeLanguage) {
        let course = Course.course(for: language, layout: language.defaultLayout)
        var rng = SeededGenerator(seed: 11)
        var seen = Set<Character>()
        for level in Self.levels {
            for _ in 0..<40 {
                seen.formUnion(ExerciseGenerator(wordBank: language.wordBank).makeExercise(
                    knownKeys: course.allKeySet, difficulty: Difficulty(level: level),
                    weights: [:], targetLength: 300, using: &rng
                ).text)
            }
        }
        let missing = course.allKeySet
            .filter { $0 != Curriculum.shiftKey }
            .filter { !seen.contains(Character($0)) }
        #expect(missing.isEmpty, "\(language): \(missing.sorted())")
    }

    /// Kdo zvolí „Už píšu všemi deseti“, musí umět napsat každý text Zkoušky.
    @Test("Texty Zkoušky jdou napsat celé", arguments: PracticeLanguage.allCases)
    func examPassagesAreTypeable(language: PracticeLanguage) {
        let course = Course.course(for: language, layout: language.defaultLayout)
        let generator = ExerciseGenerator(wordBank: language.wordBank)
        let passages = generator.passages(knownKeys: PlacementTest.knownKeys(in: course))
        #expect(passages.count == language.wordBank.passages.count)
        #expect(passages.count >= 10)
        #expect(passages.allSatisfy { $0.count >= 400 && $0.hasSuffix(".") && !$0.contains("  ") })
    }

    @Test func beginnersGetNoPassages() {
        #expect(generator.passages(knownKeys: Self.homeRow).isEmpty)
    }

    @Test func sentencesDoNotRepeatAcrossBlocks() {
        let keys = PlacementTest.knownKeys(in: Course.course(for: .czech, layout: .czechQWERTZ))
        var rng = SeededGenerator(seed: 5)
        var used = Set<String>()
        for _ in 0..<20 {
            let block = generator.makeExercise(
                knownKeys: keys, difficulty: Difficulty(level: 12), weights: [:],
                targetLength: 120, avoiding: used, using: &rng
            )
            #expect(used.isDisjoint(with: block.usedSentences))
            used.formUnion(block.usedSentences)
        }
        #expect(used.count >= 40)
    }

    @Test func contractionsNeedApostrophe() {
        let letters = Set("abcdefghijklmnopqrstuvwxyz".map(String.init))
        #expect(!GenerationContext(knownKeys: letters, weights: [:]).canType("don't"))
        #expect(GenerationContext(knownKeys: letters.union(["'"]), weights: [:]).canType("don't"))
        #expect(GenerationContext(knownKeys: letters.union(["'", Curriculum.shiftKey]), weights: [:]).properCase("i'm") == "I'm")
    }
}

@Suite("GenerationContext")
struct GenerationContextTests {
    @Test func canTypeRespectsKnownKeys() {
        let ctx = GenerationContext(knownKeys: ["a", "s", "d"], weights: [:])
        #expect(ctx.canType("sad"))
        #expect(!ctx.canType("sal"))
        #expect(!ctx.canType("Sad"))
    }

    @Test func capitalsNeedShiftAndNoDiacritics() {
        let ctx = GenerationContext(knownKeys: ["a", "s", "d", "č", Curriculum.shiftKey], weights: [:])
        #expect(ctx.canType("Sad"))
        #expect(!ctx.canType("Čas"))
        #expect(ctx.capitalized("čas") == "čas")
        #expect(ctx.capitalized("sad") == "Sad")
    }

    @Test func numbersDoNotStartWithZero() {
        let ctx = GenerationContext(knownKeys: ["f", "0", "1"], weights: [:])
        var rng = SeededGenerator(seed: 1)
        for _ in 0..<200 {
            let number = ctx.makeNumber(using: &rng) ?? ""
            #expect(number.count == 1 || !number.hasPrefix("0"), "\(number)")
        }
    }

    @Test func wordWeightFollowsWeakestLetter() {
        let ctx = GenerationContext(knownKeys: ["a", "s", "d"], weights: ["d": 5])
        #expect(ctx.wordWeight("sad") > ctx.wordWeight("sas"))
    }
}

@Suite("WeightedPicker")
struct WeightedPickerTests {
    @Test func zeroWeightIsNeverPicked() {
        var rng = SeededGenerator(seed: 9)
        for _ in 0..<500 {
            #expect(WeightedPicker.pick(["a", "b"], weights: [0, 1], using: &rng) == "b")
        }
    }

    @Test func emptyItemsReturnNil() {
        var rng = SeededGenerator(seed: 9)
        #expect(WeightedPicker.pick([String](), weights: [], using: &rng) == nil)
    }

    @Test func mismatchedWeightsFallBackToRandom() {
        var rng = SeededGenerator(seed: 9)
        let picked = WeightedPicker.pick(["a", "b"], weights: [1], using: &rng)
        #expect(picked == "a" || picked == "b")
    }
}
