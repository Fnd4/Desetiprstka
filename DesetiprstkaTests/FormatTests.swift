import Foundation
import Testing

@Suite("Format")
struct FormatTests {
    /// 2 chyby z 2 900 úhozů nejsou „100 %“.
    @Test func fullPercentOnlyWithoutMistakes() {
        #expect(Format.percent(1).hasPrefix("100"))
        #expect(Format.percent(0.9993).hasPrefix("99"))
        #expect(Format.percent(0.974).hasPrefix("97"))
        #expect(Format.percent(0) == Format.percent(0.001))
    }
}
