import Foundation
import Testing

@Suite("TypingEngine")
struct TypingEngineTests {
    @Test func correctTypingAdvancesAndFinishes() {
        let engine = TypingEngine(text: "fj")
        #expect(!engine.isStarted)
        #expect(engine.expected == "f")

        #expect(engine.type("f") == .correct)
        #expect(engine.isStarted)
        #expect(engine.position == 1)
        #expect(engine.progress == 0.5)

        #expect(engine.type("j") == .finished)
        #expect(engine.isFinished)
        #expect(engine.isStopped)
        #expect(engine.expected == nil)
        #expect(engine.states == [.correct, .correct])
        #expect(engine.accuracy == 1)
    }

    @Test func errorDoesNotAdvanceCursor() {
        let engine = TypingEngine(text: "fj")
        #expect(engine.type("d") == .incorrect)
        #expect(engine.position == 0)
        #expect(engine.errors == 1)
        #expect(engine.currentHasError)
        #expect(engine.keyErrors["f"] == 1)

        #expect(engine.type("f") == .correct)
        #expect(engine.states[0] == .corrected)
        #expect(!engine.currentHasError)
        #expect(engine.keystrokes == 2)
        #expect(engine.accuracy == 0.5)
    }

    @Test func missingShiftCountsAsShiftError() {
        let engine = TypingEngine(text: "Fj")
        #expect(engine.type("f") == .incorrect)
        #expect(engine.keyErrors[Curriculum.shiftKey] == 1)
        #expect(engine.keyErrors["f"] == nil)
        #expect(engine.keyAttempts[Curriculum.shiftKey] == 1)
        #expect(engine.keyAttempts["f"] == 1)

        #expect(engine.type("F") == .correct)
        #expect(engine.keyAttempts[Curriculum.shiftKey] == 2)
    }

    @Test func spacesAreNotTrackedPerKey() {
        let engine = TypingEngine(text: "f j")
        engine.type("f")
        engine.type("x")
        engine.type(" ")
        #expect(engine.keyAttempts[" "] == nil)
        #expect(engine.keyErrors.isEmpty)
        #expect(engine.errors == 1)
    }

    @Test(arguments: ["", "fj", "\u{7F}", "\n", "\t"])
    func nonTypeableInputIsIgnored(input: String) {
        let engine = TypingEngine(text: "fj")
        #expect(engine.type(input) == .ignored)
        #expect(engine.keystrokes == 0)
        #expect(!engine.isStarted)
    }

    @Test func decomposedDiacriticsMatchPrecomposedText() {
        // „é“ jako e + kombinující čárka (NFD) musí odpovídat „é“ v textu.
        let engine = TypingEngine(text: "é")
        #expect(engine.type("e\u{0301}") == .finished)
        #expect(engine.errors == 0)
    }

    @Test func textIsNormalizedToPrecomposedForm() {
        let engine = TypingEngine(text: "z\u{030C}")
        #expect(engine.characters == ["ž"])
        #expect(engine.type("ž") == .finished)
    }

    @Test func inputAfterFinishIsIgnored() {
        let engine = TypingEngine(text: "f")
        engine.type("f")
        #expect(engine.type("f") == .ignored)
        #expect(engine.keystrokes == 1)
    }

    @Test func stopBeforeStartDoesNothing() {
        let engine = TypingEngine(text: "fj")
        engine.stop()
        #expect(!engine.isStopped)
        #expect(engine.type("f") == .correct)
    }

    @Test func stopEndsSessionAndIgnoresInput() {
        let engine = TypingEngine(text: "fjfj")
        engine.type("f")
        engine.stop()
        #expect(engine.isStopped)
        #expect(!engine.isFinished)
        #expect(engine.type("j") == .ignored)
        #expect(engine.position == 1)
    }

    @Test func appendAddsSpaceAndText() {
        let engine = TypingEngine(text: "fj")
        engine.append("dk")
        #expect(engine.text == "fj dk")
        #expect(engine.states.count == 5)
        #expect(engine.remainingCharacters == 5)
    }

    @Test func comboResetsOnErrorAndKeepsMaximum() {
        let engine = TypingEngine(text: "fjfjfj")
        engine.type("f")
        engine.type("j")
        engine.type("f")
        #expect(engine.combo == 3)
        engine.type("x")
        #expect(engine.combo == 0)
        engine.type("j")
        #expect(engine.combo == 1)
        #expect(engine.maxCombo == 3)
    }

    @Test func comboMilestoneFiresAtTen() {
        let engine = TypingEngine(text: String(repeating: "f", count: 12))
        for _ in 0..<9 { engine.type("f") }
        #expect(engine.comboMilestone == nil)
        engine.type("f")
        #expect(engine.comboMilestone == 10)
        #expect(engine.milestonePulse == 1)
    }

    @Test func makeResultRequiresStart() {
        let engine = TypingEngine(text: "fj")
        #expect(engine.makeResult(difficulty: Difficulty(level: 1)) == nil)
    }

    @Test func makeResultCopiesCounters() throws {
        let engine = TypingEngine(text: "fjk")
        engine.type("f")
        engine.type("x")
        engine.type("j")
        let result = try #require(engine.makeResult(difficulty: Difficulty(level: 2), completed: false))
        #expect(result.text == "fj")
        #expect(result.characters == 2)
        #expect(result.keystrokes == 3)
        #expect(result.errors == 1)
        #expect(result.keyErrors == ["j": 1])
        #expect(result.difficulty.level == 2)
        #expect(!result.completed)
    }

    @Test func elapsedIsZeroBeforeStart() {
        let engine = TypingEngine(text: "fj")
        #expect(engine.elapsed() == 0)
        #expect(engine.wpm() == 0)
    }
}

@Suite("TypingMetrics")
struct TypingMetricsTests {
    @Test func wpmUsesFiveCharactersPerWord() {
        #expect(TypingMetrics.wpm(characters: 300, duration: 60) == 60)
        #expect(TypingMetrics.wpm(characters: 150, duration: 30) == 60)
    }

    @Test func wpmIsZeroForSubSecondDuration() {
        #expect(TypingMetrics.wpm(characters: 10, duration: 0.5) == 0)
    }

    @Test func accuracyHandlesEdgeCases() {
        #expect(TypingMetrics.accuracy(keystrokes: 0, errors: 0) == 1)
        #expect(TypingMetrics.accuracy(keystrokes: 100, errors: 5) == 0.95)
        #expect(TypingMetrics.accuracy(keystrokes: 3, errors: 10) == 0)
    }

    @Test func rhythmNeedsEnoughSamples() {
        #expect(TypingMetrics.rhythm(intervals: Array(repeating: 0.2, count: 19)) == nil)
    }

    @Test func steadyRhythmIsPerfect() throws {
        let rhythm = try #require(TypingMetrics.rhythm(intervals: Array(repeating: 0.2, count: 30)))
        #expect(abs(rhythm - 1) < 1e-9)
    }

    @Test func unevenRhythmScoresLower() throws {
        let uneven = (0..<30).map { $0.isMultiple(of: 2) ? 0.1 : 0.4 }
        let rhythm = try #require(TypingMetrics.rhythm(intervals: uneven))
        #expect(rhythm < 0.6)
        #expect(rhythm >= 0)
    }

    @Test func fullExerciseThreshold() {
        #expect(TypingMetrics.isFullExercise(characters: 40, duration: 10))
        #expect(!TypingMetrics.isFullExercise(characters: 39, duration: 60))
        #expect(!TypingMetrics.isFullExercise(characters: 400, duration: 9))
    }
}

@Suite("Difficulty")
struct DifficultyTests {
    @Test func levelIsClamped() {
        #expect(Difficulty(level: -5).level == 1)
        #expect(Difficulty(level: 99).level == Difficulty.maxLevel)
        #expect(Difficulty(level: Difficulty.maxLevel).raised.level == Difficulty.maxLevel)
        #expect(Difficulty(level: 1).lowered.level == 1)
    }

    @Test func stagesAndSubLevels() {
        #expect(Difficulty(level: 1).stage == .combinations)
        #expect(Difficulty(level: 3).subLevel == 2)
        #expect(Difficulty(level: 4).stage == .shortWords)
        #expect(Difficulty(level: 4).subLevel == 0)
        #expect(Difficulty(level: Difficulty.firstSentenceLevel).stage == .sentences)
        #expect(Difficulty(level: Difficulty.maxLevel).stage == .sentences)
    }

    @Test func targetWPMGrowsWithinStage() {
        #expect(Difficulty(level: 1).targetWPM == 8)
        #expect(Difficulty(level: 3).targetWPM == 12)
        #expect(Difficulty(level: 4).targetWPM == 12)
    }
}
