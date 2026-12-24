import Foundation

/// Jednotné formátování čísel v celé aplikaci.
enum Format {
    /// Čísla a data podle jazyka aplikace, ne podle regionu Macu. Texty mají čísla
    /// napevno („do 0,3 %“) a vedle nich by „0.88 %“ vypadalo jako chyba.
    static let locale: Locale = {
        guard Bundle.main.preferredLocalizations.first == "en" else { return Locale(identifier: "cs_CZ") }
        return Locale(identifier: Locale.current.region?.identifier == "GB" ? "en_GB" : "en_US")
    }()

    static func wpm(_ value: Double) -> String {
        String(Int(value.rounded()))
    }

    /// Desetinné číslo (česky 0,25, anglicky 0.25).
    static func decimal(_ value: Double, digits: Int = 2) -> String {
        value.formatted(.number.precision(.fractionLength(0...digits)).locale(locale))
    }

    /// Česky „97 %“, anglicky „97%“.
    static func percent(_ value: Double) -> String {
        var number = Int((value * 100).rounded())
        // 100 % jen když je to opravdu bez chyby.
        if number == 100, value < 1 { number = 99 }
        return locale.language.languageCode == "en" ? "\(number)%" : "\(number) %"
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let total = max(Int(seconds.rounded()), 0)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }

    /// Celé číslo s oddělovači tisíců (10 000).
    static func number(_ value: Double) -> String {
        Int(value.rounded()).formatted(.number.locale(locale))
    }

    static func number(_ value: Int) -> String {
        value.formatted(.number.locale(locale))
    }

    /// Reakční doba v milisekundách.
    static func milliseconds(_ seconds: Double) -> String {
        String(localized: "\(Int((seconds * 1000).rounded())) ms")
    }

    /// Delší doba jako „2 h 15 min“.
    static func longDuration(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded())
        if minutes < 60 { return String(localized: "\(minutes) min") }
        return String(localized: "\(minutes / 60) h \(minutes % 60) min")
    }

    /// „1 den“, „3 dny“, „7 dní“.
    static func days(_ count: Int) -> String {
        switch count {
        case 1: String(localized: "1 den")
        case 2...4: String(localized: "\(count) dny")
        default: String(localized: "\(count) dní")
        }
    }

    static func date(_ date: Date, withYear: Bool = false) -> String {
        let style = Date.FormatStyle(locale: locale).day().month(.abbreviated).hour().minute()
        return date.formatted(withYear ? style.year() : style)
    }

    /// „24. 12. 2026“
    static func day(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale))
    }
}
