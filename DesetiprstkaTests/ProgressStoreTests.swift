import Foundation
import SwiftData
import Testing

/// Databáze jen v paměti – skutečného postupu uživatele se testy nedotknou.
@MainActor
private func makeStore() -> ProgressStore {
    ProgressStore(context: ModelContext(Persistence.makePreviewContainer()))
}

@Suite("ProgressStore", .serialized)
@MainActor
struct ProgressStoreTests {
    @Test func recordSavesSessionStatsAndXP() throws {
        let store = makeStore()
        var result = SessionResult.make(wpm: 40, accuracy: 0.98)
        result.mode = .speedTest
        let outcome = store.record(result, evaluation: nil)

        let sessions = try store.context.fetch(FetchDescriptor<PracticeSession>())
        #expect(sessions.count == 1)
        #expect(sessions.first?.mode == .speedTest)
        #expect(outcome.xp.total > 0)
        #expect(store.playerProgress().totalXP == outcome.xp.total)
        #expect(store.playerProgress().totalSessions == 1)
        #expect(outcome.streak == 1 || result.finishedAt < Date(timeIntervalSinceNow: -86_400))
        #expect(store.recordValues()[.bestWPM] == 40)
    }

    @Test func firstRecordIsSilentAndSecondIsAnnounced() {
        let store = makeStore()
        let first = store.record(.make(wpm: 30, accuracy: 0.97), evaluation: nil)
        let second = store.record(.make(wpm: 45, accuracy: 0.97), evaluation: nil)
        #expect(first.newRecords.isEmpty)
        #expect(second.newRecords.contains(.bestWPM))
    }

    @Test func emptyResultIsNotSaved() throws {
        let store = makeStore()
        store.record(.make(wpm: 0, accuracy: 1), evaluation: nil)
        #expect(try store.context.fetch(FetchDescriptor<PracticeSession>()).isEmpty)
    }

    @Test func placementSetsSpeedAndLevel() {
        let store = makeStore()
        store.completeOnboarding(knownKeys: PlacementTest.knownKeys(), markAsIntroduced: true)
        store.apply(PlacementTest.placement(wpm: 62, accuracy: 0.98))

        let profile = store.profile()
        #expect(profile.hasCompletedOnboarding)
        #expect(profile.difficulty.stage == .sentences)
        #expect(profile.activeKeySet.subtracting(profile.introducedKeys).isEmpty)
        #expect(store.playerProgress().speedSetting.mode == .expert)
    }

    /// Po přepnutí na jinou osnovu se do cvičení nesmí dostat klávesy, které na ní nejsou.
    @Test func activeKeysMatchCurriculum() {
        let profile = UserProfile(knownKeys: ["f", "j", "ě", "ß", ";", "'"])
        #expect(profile.activeKeySet.isSubset(of: Curriculum.allKeySet))
        #expect(profile.activeKeySet.isSuperset(of: ["f", "j"]))
        #expect(!profile.activeKeySet.contains("ß"))
    }

    @Test func resetKeepsLettersAndSpeed() {
        let store = makeStore()
        store.completeOnboarding(knownKeys: ["f", "j", "d", "k", "s"], markAsIntroduced: true)
        store.setSpeed(SpeedSetting(mode: .hard, customWPM: 25))
        store.record(.make(wpm: 40, accuracy: 0.98), evaluation: nil)
        store.resetAllProgress()

        #expect(store.playerProgress().totalXP == 0)
        #expect(store.playerProgress().speedSetting.mode == .hard)
        #expect(store.profile().knownKeySet == ["f", "j", "d", "k", "s"])
        #expect(store.recordValues().isEmpty)
    }
}

@Suite("Zálohy", .serialized)
@MainActor
struct BackupTests {
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent("desitca-testy-\(UUID().uuidString)")

    private func makeDefaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: "desitca-testy-\(UUID().uuidString)"))
    }

    private func filledStore() -> ProgressStore {
        let store = makeStore()
        store.completeOnboarding(knownKeys: ["f", "j", "d", "k", "ě", Curriculum.shiftKey], markAsIntroduced: true)
        store.setSpeed(SpeedSetting(mode: .custom, customWPM: 80))
        store.record(.make(wpm: 41, accuracy: 0.97), evaluation: nil)
        store.record(.make(wpm: 52, accuracy: 0.99), evaluation: nil)
        store.todaysChallengeRecord()
        return store
    }

    @Test func roundTripRestoresEverything() throws {
        let source = filledStore()
        let sourceDefaults = try makeDefaults()
        sourceDefaults.set("ocean", forKey: "appearance.theme")
        sourceDefaults.set(true, forKey: SettingsKey.showsHands)
        sourceDefaults.set("Tajné jméno", forKey: SettingsKey.examStudentName)
        let file = try BackupService.encode(BackupService.makeBackup(context: source.context, defaults: sourceDefaults))

        // Cíl má jiný postup, který má obnova celý nahradit.
        let target = makeStore()
        target.record(.make(wpm: 12, accuracy: 0.9), evaluation: nil)
        let targetDefaults = try makeDefaults()
        try BackupService.restore(
            BackupService.decode(file), context: target.context, defaults: targetDefaults, safetyFolder: folder
        )

        #expect(target.profile().knownKeySet == source.profile().knownKeySet)
        #expect(target.profile().hasCompletedOnboarding)
        #expect(target.playerProgress().totalXP == source.playerProgress().totalXP)
        #expect(target.playerProgress().speedSetting == source.playerProgress().speedSetting)
        #expect(target.recordValues() == source.recordValues())
        #expect(target.unlockedAchievementIDs() == source.unlockedAchievementIDs())
        let wpm = try target.context.fetch(FetchDescriptor<PracticeSession>()).map(\.wpm).sorted()
        #expect(wpm == [41, 52])
        #expect(targetDefaults.string(forKey: "appearance.theme") == "ocean")
        #expect(targetDefaults.bool(forKey: SettingsKey.showsHands))
        // Jméno z protokolu do zálohy nepatří.
        #expect(targetDefaults.string(forKey: SettingsKey.examStudentName) == nil)

        // Původní stav cíle se před obnovou uložil a jde otevřít.
        let safety = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        #expect(safety.count == 1)
        let previous = try BackupService.decode(Data(contentsOf: try #require(safety.first)))
        #expect(previous.sessions.map(\.wpm) == [12])
        try? FileManager.default.removeItem(at: folder)
    }

    @Test func contentIsNotReadable() throws {
        let file = try BackupService.encode(BackupService.makeBackup(context: filledStore().context, defaults: makeDefaults()))
        #expect(file.prefix(4) == Data("DPZ1".utf8))
        #expect(file.range(of: Data("totalXP".utf8)) == nil)
        #expect(file.range(of: Data("knownKeys".utf8)) == nil)
    }

    @Test("Upravená záloha se odmítne", arguments: [4, 20, 60, -1])
    func tamperedBackupIsRejected(offset: Int) throws {
        var file = try BackupService.encode(BackupService.makeBackup(context: filledStore().context, defaults: makeDefaults()))
        let index = offset >= 0 ? offset : file.count - 1
        file[index] ^= 0x01
        #expect(throws: BackupError.self) { try BackupService.decode(file) }
    }

    @Test func foreignAndTruncatedFilesAreRejected() throws {
        let file = try BackupService.encode(BackupService.makeBackup(context: filledStore().context, defaults: makeDefaults()))
        #expect(throws: BackupError.self) { try BackupService.decode(Data()) }
        #expect(throws: BackupError.self) { try BackupService.decode(Data("{\"totalXP\": 999999}".utf8)) }
        #expect(throws: BackupError.self) { try BackupService.decode(file.dropLast(10)) }
    }

    @Test func backupFromNewerVersionIsRejected() throws {
        var backup = try BackupService.makeBackup(context: filledStore().context, defaults: makeDefaults())
        backup.version = ProgressBackup.currentVersion + 1
        let file = try BackupService.encode(backup)
        #expect(throws: BackupError.self) { try BackupService.decode(file) }
    }
}
