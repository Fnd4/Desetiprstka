import Foundation
import Testing

@Suite("Vstupní test")
struct PlacementTestTests {
    @Test("Rychlost podle výsledku", arguments: [
        (5.0, SpeedDifficulty.easy), (12, .easy), (20, .normal), (34, .hard), (52, .expert), (60, .expert), (90, .custom),
    ])
    func speedFollowsResult(wpm: Double, expected: SpeedDifficulty) {
        #expect(PlacementTest.placement(wpm: wpm, accuracy: 0.98).speed.mode == expected)
    }

    @Test func fastTypistGetsSlightlyHigherCustomTarget() {
        let target = PlacementTest.placement(wpm: 100, accuracy: 0.99).speed.targetWPM
        #expect(target == 105)
    }

    @Test func customTargetStaysInRange() {
        let target = PlacementTest.placement(wpm: 250, accuracy: 1).speed.targetWPM ?? 0
        #expect(SpeedDifficulty.customRange.contains(target))
    }

    @Test func mistakesLowerThePlacement() {
        let precise = PlacementTest.placement(wpm: 58, accuracy: 0.98)
        let sloppy = PlacementTest.placement(wpm: 58, accuracy: 0.85)
        #expect(precise.speed.mode == .expert)
        #expect(sloppy.speed.mode == .hard)
        #expect(sloppy.level < precise.level)
    }

    @Test func levelsMatchStages() {
        #expect(PlacementTest.placement(wpm: 45, accuracy: 0.97).difficulty.stage == .sentences)
        #expect(PlacementTest.placement(wpm: 20, accuracy: 0.97).difficulty.stage == .longWords)
        #expect(PlacementTest.placement(wpm: 8, accuracy: 0.97).difficulty.stage == .shortWords)
    }

    @Test("Zná písmena, číslice se teprve naučí", arguments: PracticeLanguage.allCases)
    func knownKeysCoverLetters(language: PracticeLanguage) {
        let course = Course.course(for: language, layout: language.defaultLayout)
        let keys = PlacementTest.knownKeys(in: course)
        #expect(course.allLetters.isSubset(of: keys))
        #expect(keys.isSubset(of: course.allKeySet))
        #expect(keys.contains(Curriculum.shiftKey))
        #expect(!keys.contains("5"))
        #expect(keys.contains("'") == (language == .english))
    }
}

@Suite("Výčet kláves")
struct KeyListTests {
    @Test func punctuationIsSpelledOut() {
        #expect(Curriculum.list([",", "b"]) == "čárka, B")
    }
}
