import Foundation

/// Vstupní test: kdo už všemi deseti píše, nemusí začínat na F a J.
/// Z půlminutového Testu rychlosti nastaví cílovou rychlost a obtížnost textu.
struct PlacementTest {
    struct Placement: Equatable, Sendable {
        let speed: SpeedSetting
        let level: Int
        var difficulty: Difficulty { Difficulty(level: level) }
    }

    static let duration: TimeAttackDuration = .seconds30

    /// Klávesy, které zkušený písař zná: písmena, Shift a běžná interpunkce.
    /// Číslice a další znaky zůstanou v osnově k naučení.
    static func knownKeys(in course: Course = .current) -> Set<String> {
        course.allLetters
            .union([Curriculum.shiftKey, ".", ",", "-", "'"])
            .intersection(course.allKeySet)
    }

    /// Cíl má být o kousek výš, než kolik člověk napíše bez námahy –
    /// ale jen když píše přesně. S chybami má přednost přesnost.
    static func placement(wpm: Double, accuracy: Double) -> Placement {
        let isAccurate = accuracy >= 0.93
        return Placement(speed: speed(wpm: wpm, isAccurate: isAccurate), level: level(wpm: wpm, isAccurate: isAccurate))
    }

    private static func speed(wpm: Double, isAccurate: Bool) -> SpeedSetting {
        let expert = SpeedDifficulty.expert.presetWPM ?? 55
        if isAccurate, wpm >= expert * 1.2 {
            // Nad nejvyšší předvolbou: vlastní cíl zaokrouhlený nahoru na 5 WPM.
            let target = min((wpm * 1.05 / 5).rounded(.up) * 5, SpeedDifficulty.customRange.upperBound)
            return SpeedSetting(mode: .custom, customWPM: target)
        }
        let presets = SpeedDifficulty.presets.filter { ($0.presetWPM ?? 0) > 0 }
        let reachable = presets.last { ($0.presetWPM ?? 0) <= wpm * (isAccurate ? 1.1 : 0.9) }
        return SpeedSetting(mode: reachable ?? .easy, customWPM: SpeedSetting.default.customWPM)
    }

    private static func level(wpm: Double, isAccurate: Bool) -> Int {
        let step = Difficulty.levelsPerStage
        switch wpm {
        case 30... where isAccurate: return Difficulty.firstSentenceLevel
        case 15...: return ExerciseStage.longWords.rawValue * step + 1
        default: return ExerciseStage.shortWords.rawValue * step + 1
        }
    }
}
