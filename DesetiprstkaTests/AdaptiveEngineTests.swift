import Foundation
import Testing

@Suite("AdaptiveEngine")
struct AdaptiveEngineTests {
    let engine = AdaptiveEngine()
    let level1 = Difficulty(level: 1)
    /// Cíl 20 WPM × 0,7 (kombinace znaků) = 14 WPM.
    let speedTarget = 20.0

    // MARK: Obtížnost

    @Test func excellentResultLevelsUpImmediately() {
        let evaluation = engine.evaluate(
            result: .make(wpm: 30, accuracy: 0.98), current: level1, goodStreak: 0, speedTarget: speedTarget
        )
        #expect(evaluation.change == .levelUp)
        #expect(evaluation.next.level == 2)
        #expect(evaluation.goodStreak == 0)
    }

    @Test func goodResultBuildsStreakThenLevelsUp() {
        let good = SessionResult.make(wpm: 15, accuracy: 0.95)
        let first = engine.evaluate(result: good, current: level1, goodStreak: 0, speedTarget: speedTarget)
        #expect(first.change == .stay)
        #expect(first.goodStreak == 1)

        let second = engine.evaluate(result: good, current: level1, goodStreak: first.goodStreak, speedTarget: speedTarget)
        #expect(second.change == .levelUp)
        #expect(second.next.level == 2)
    }

    @Test func goodAccuracyButTooSlowStays() {
        let evaluation = engine.evaluate(
            result: .make(wpm: 10, accuracy: 0.99), current: level1, goodStreak: 1, speedTarget: speedTarget
        )
        #expect(evaluation.change == .stay)
        #expect(evaluation.goodStreak == 0)
    }

    @Test func relaxedModeIgnoresSpeed() {
        let evaluation = engine.evaluate(
            result: .make(wpm: 3, accuracy: 0.95), current: level1, goodStreak: 1, speedTarget: nil
        )
        #expect(evaluation.change == .levelUp)
    }

    @Test func speedTargetScalesWithStage() {
        // Věty mají faktor 1,0 → 15 WPM nestačí na cíl 20.
        let sentences = Difficulty(level: Difficulty.firstSentenceLevel)
        let evaluation = engine.evaluate(
            result: .make(wpm: 15, accuracy: 0.99), current: sentences, goodStreak: 1, speedTarget: speedTarget
        )
        #expect(evaluation.change == .stay)
    }

    @Test func poorAccuracyLevelsDown() {
        let current = Difficulty(level: 5)
        let evaluation = engine.evaluate(
            result: .make(wpm: 40, accuracy: 0.8), current: current, goodStreak: 1, speedTarget: speedTarget
        )
        #expect(evaluation.change == .levelDown)
        #expect(evaluation.next.level == 4)
        #expect(evaluation.goodStreak == 0)
    }

    @Test func poorAccuracyAtBottomStays() {
        let evaluation = engine.evaluate(
            result: .make(wpm: 40, accuracy: 0.5), current: level1, goodStreak: 0, speedTarget: speedTarget
        )
        #expect(evaluation.change == .stay)
        #expect(evaluation.next == level1)
    }

    @Test func topLevelNeverLevelsUp() {
        let top = Difficulty(level: Difficulty.maxLevel)
        let evaluation = engine.evaluate(
            result: .make(wpm: 120, accuracy: 1), current: top, goodStreak: 5, speedTarget: speedTarget
        )
        #expect(evaluation.change == .stay)
        #expect(evaluation.next == top)
        #expect(evaluation.goodStreak == 0)
    }

    @Test func mediocreAccuracyStaysWithoutStreak() {
        let evaluation = engine.evaluate(
            result: .make(wpm: 40, accuracy: 0.9), current: Difficulty(level: 5), goodStreak: 1, speedTarget: speedTarget
        )
        #expect(evaluation.change == .stay)
        #expect(evaluation.goodStreak == 0)
    }

    // MARK: Váhy

    @Test func unknownKeysGetPriorAndNewKeyBonus() {
        let weights = engine.practiceWeights(knownKeys: ["f"], snapshots: [:])
        #expect(weights["f"] == 1 + 10 * LetterStatSnapshot.priorErrorRate + 1.5)
    }

    @Test func weakKeysWeighMoreThanStrongOnes() throws {
        let snapshots: [String: LetterStatSnapshot] = [
            "f": .make("f", attempts: 200, errors: 2),
            "j": .make("j", attempts: 200, errors: 60),
        ]
        let weights = engine.practiceWeights(knownKeys: ["f", "j"], snapshots: snapshots)
        let f = try #require(weights["f"])
        let j = try #require(weights["j"])
        #expect(j > f)
        #expect(f < 1.5)
        #expect(Set(weights.keys) == ["f", "j"])
    }

    @Test func recentErrorRateIsSmoothed() {
        // Jedna chyba z jednoho pokusu nesmí znamenat 100 % chybovost.
        let snapshot = LetterStatSnapshot.make("f", attempts: 1, errors: 1)
        #expect(snapshot.recentErrorRate == 1.5 / 6)
    }

    // MARK: Doporučení

    private func mastered(_ keys: Set<String>) -> [String: LetterStatSnapshot] {
        Dictionary(uniqueKeysWithValues: keys.map { ($0, .make($0, attempts: 100, errors: 2)) })
    }

    @Test func recommendsNextCurriculumKeyWhenMastered() {
        let known = Set(Curriculum.orderedKeys.prefix(4))
        let recommendation = engine.recommendNewKey(knownKeys: known, snapshots: mastered(known), recentAccuracy: 0.97)
        #expect(recommendation != nil)
        #expect(recommendation == Curriculum.nextKey(after: known))
    }

    @Test func noRecommendationWithLowAccuracy() {
        let known = Set(Curriculum.orderedKeys.prefix(4))
        #expect(engine.recommendNewKey(knownKeys: known, snapshots: mastered(known), recentAccuracy: 0.9) == nil)
    }

    @Test func noRecommendationWithWeakKey() {
        let known = Set(Curriculum.orderedKeys.prefix(4))
        var snapshots = mastered(known)
        let weak = Curriculum.orderedKeys[0]
        snapshots[weak] = .make(weak, attempts: 100, errors: 40)
        #expect(engine.recommendNewKey(knownKeys: known, snapshots: snapshots, recentAccuracy: 0.99) == nil)
    }

    @Test func noRecommendationWithoutEnoughPractice() {
        let known = Set(Curriculum.orderedKeys.prefix(5))
        let snapshots = mastered(Set(Curriculum.orderedKeys.prefix(3)))
        #expect(engine.recommendNewKey(knownKeys: known, snapshots: snapshots, recentAccuracy: 0.99) == nil)
    }

    @Test func weakestKeysAreFilteredAndSorted() {
        let snapshots: [String: LetterStatSnapshot] = [
            "a": .make("a", attempts: 100, errors: 40),
            "s": .make("s", attempts: 100, errors: 20),
            "d": .make("d", attempts: 100, errors: 1),   // dobrá klávesa
            "f": .make("f", attempts: 5, errors: 5),     // málo dat
            "g": .make("g", attempts: 100, errors: 30),
        ]
        let weakest = engine.weakestKeys(knownKeys: ["a", "s", "d", "f", "g"], snapshots: snapshots, limit: 2)
        #expect(weakest.map(\.key) == ["a", "g"])
    }
}
