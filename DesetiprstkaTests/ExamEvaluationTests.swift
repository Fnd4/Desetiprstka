import Foundation
import Testing

@Suite("ExamEvaluation")
struct ExamEvaluationTests {
    @Test func netStrokesSubtractPenalty() {
        let exam = ExamEvaluation(grossStrokes: 2700, errors: 2, duration: 600)
        #expect(exam.netStrokes == 2500)
        #expect(exam.grossPerMinute == 270)
        #expect(exam.netPerMinute == 250)
        #expect(exam.grade == .excellent)
    }

    @Test func netStrokesNeverNegative() {
        let exam = ExamEvaluation(grossStrokes: 150, errors: 5, duration: 60)
        #expect(exam.netStrokes == 0)
        #expect(exam.grade == .insufficient)
    }

    @Test func emptyExamIsInsufficient() {
        let exam = ExamEvaluation(grossStrokes: 0, errors: 0, duration: 0)
        #expect(exam.errorPercent == 0)
        #expect(exam.grade == .insufficient)
    }

    @Test("Hranice známek", arguments: [
        (250.0, 0.3, 1), (249.9, 0.3, 2), (250, 0.31, 2), (200, 0.5, 2),
        (199, 0.5, 3), (150, 1.0, 3), (100, 2.0, 4), (99, 0, 5), (300, 2.1, 5),
    ])
    func gradeBoundaries(net: Double, errors: Double, grade: Int) {
        #expect(ExamEvaluation.Grade.evaluate(netPerMinute: net, errorPercent: errors).rawValue == grade)
    }

    @Test func bestGradeHasNoNextStep() {
        #expect(ExamEvaluation.Grade.excellent.nextStep(netPerMinute: 300, errorPercent: 0) == nil)
    }

    @Test func nextStepNamesEverythingMissing() throws {
        let both = try #require(ExamEvaluation.Grade.good.nextStep(netPerMinute: 160, errorPercent: 0.9))
        #expect(both.contains("+40"))
        #expect(both.contains(" a "))
        let one = try #require(ExamEvaluation.Grade.good.nextStep(netPerMinute: 160, errorPercent: 0.1))
        #expect(one.contains("+40"))
        #expect(!one.contains("%"))
    }
}

@Suite("Rady ke klávesám")
struct CurriculumTipTests {
    @Test("Číslice na anglické klávesnici nechtějí Shift", arguments: (0...9).map(String.init))
    func digitTipFollowsLayout(digit: String) {
        let czech = Curriculum.tip(for: digit, finger: .leftIndex, layout: .czechQWERTZ)
        let english = Curriculum.tip(for: digit, finger: .leftIndex, layout: .usQWERTY)
        #expect(czech.contains("Shift"))
        #expect(!english.contains("Shift"))
    }
}
