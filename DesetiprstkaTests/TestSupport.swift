import Foundation

/// Deterministický generátor náhody (SplitMix64) – stejný seed = stejné cvičení.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

extension SessionResult {
    /// Výsledek s danou rychlostí a přesností (60 s, 5 znaků = 1 slovo).
    static func make(wpm: Double, accuracy: Double, level: Int = 1) -> SessionResult {
        let characters = Int((wpm * 5).rounded())
        let keystrokes = 1000
        let errors = Int((Double(keystrokes) * (1 - accuracy)).rounded())
        let start = Date(timeIntervalSinceReferenceDate: 0)
        return SessionResult(
            text: "",
            difficulty: Difficulty(level: level),
            startedAt: start,
            finishedAt: start.addingTimeInterval(60),
            characters: characters,
            keystrokes: keystrokes,
            errors: errors,
            keyAttempts: [:],
            keyErrors: [:]
        )
    }
}

extension LetterStatSnapshot {
    static func make(_ key: String, attempts: Int, errors: Int) -> LetterStatSnapshot {
        LetterStatSnapshot(
            key: key,
            attempts: attempts,
            errors: errors,
            recentAttempts: Double(attempts),
            recentErrors: Double(errors)
        )
    }
}
