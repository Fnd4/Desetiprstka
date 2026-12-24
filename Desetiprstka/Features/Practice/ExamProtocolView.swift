import SwiftUI
import UniformTypeIdentifiers

/// Protokol Zkoušky na jednu stránku A4 – k odevzdání učiteli.
/// Vzhled je pevný (černá na bílé), ať se dá vytisknout.
struct ExamProtocolView: View {
    let result: SessionResult
    let studentName: String
    let className: String

    /// A4 v bodech.
    static let pageSize = CGSize(width: 595, height: 842)

    private var exam: ExamEvaluation { result.exam }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline) {
                Text("Protokol o opisu")
                    .font(.system(size: 26, weight: .bold))
                Spacer()
                Text(verbatim: "Desítca")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(gray)
            }

            HStack(alignment: .top, spacing: 24) {
                field(String(localized: "Jméno"), studentName.isEmpty ? "……………………………" : studentName)
                field(String(localized: "Třída"), className.isEmpty ? "……………" : className)
                field(String(localized: "Datum"), Format.date(result.finishedAt, withYear: true))
                field(String(localized: "Délka"), String(localized: "\((result.timeLimit ?? Int(result.duration)) / 60) min"))
            }

            HStack(alignment: .center, spacing: 24) {
                VStack(spacing: 2) {
                    Text(verbatim: "\(exam.grade.rawValue)")
                        .font(.system(size: 64, weight: .bold))
                    Text(exam.grade.title)
                        .font(.system(size: 12, weight: .medium))
                }
                .frame(width: 130)
                .padding(.vertical, 12)
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.black, lineWidth: 1.5))

                VStack(spacing: 0) {
                    row(String(localized: "Čisté úhozy za minutu"), Format.number(exam.netPerMinute), isStrong: true)
                    row(String(localized: "Hrubé úhozy za minutu"), Format.number(exam.grossPerMinute))
                    row(String(localized: "Hrubé úhozy celkem"), Format.number(exam.grossStrokes))
                    row(String(localized: "Počet chyb"), Format.number(exam.errors))
                    row(String(localized: "Chybovost"), "\(Format.decimal(exam.errorPercent)) %", isLast: true)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Čisté úhozy = hrubé úhozy − \(ExamEvaluation.penaltyPerError) za každou chybu. Shift se počítá jako úhoz.")
                if !result.problemKeys.isEmpty {
                    Text("Nejčastější chyby: \(problemKeys)")
                }
            }
            .font(.system(size: 10))
            .foregroundStyle(gray)

            VStack(alignment: .leading, spacing: 8) {
                Text("Opsaný text")
                    .font(.system(size: 13, weight: .semibold))
                Text(verbatim: result.text)
                    .font(.system(size: 9.5))
                    .lineSpacing(3)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }

            HStack(alignment: .bottom) {
                Text("Známka je orientační (1: 250+ čistých úh./min a do 0,3 % chyb, 2: 200+ a 0,5 %, 3: 150+ a 1 %, 4: 100+ a 2 %). Školy mají vlastní tabulky podle ročníku.")
                    .font(.system(size: 8.5))
                    .foregroundStyle(gray)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 40)
                VStack(spacing: 4) {
                    Rectangle().fill(gray).frame(width: 150, height: 0.75)
                    Text("Podpis učitele")
                        .font(.system(size: 8.5))
                        .foregroundStyle(gray)
                }
            }
        }
        .foregroundStyle(.black)
        .padding(48)
        .frame(width: Self.pageSize.width, height: Self.pageSize.height, alignment: .top)
        .background(.white)
        .environment(\.colorScheme, .light)
    }

    private let gray = Color(white: 0.35)

    private var problemKeys: String {
        result.problemKeys.prefix(5)
            .map { "\(Curriculum.list([$0.key])) (\($0.errors)×)" }
            .joined(separator: ", ")
    }

    private func field(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 9))
                .foregroundStyle(gray)
            Text(verbatim: value)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ title: String, _ value: String, isStrong: Bool = false, isLast: Bool = false) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(title)
                Spacer()
                Text(verbatim: value).monospacedDigit()
            }
            .font(.system(size: 12, weight: isStrong ? .bold : .regular))
            .padding(.vertical, 6)
            if !isLast { Rectangle().fill(Color(white: 0.8)).frame(height: 0.5) }
        }
    }
}

/// Vykreslení protokolu do PDF a uložení.
@MainActor
enum ExamProtocolExporter {
    /// Vektorové PDF – text jde označit a tisk je ostrý.
    static func pdfData(for view: ExamProtocolView) -> Data? {
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: ExamProtocolView.pageSize)
        guard let consumer = CGDataConsumer(data: data),
              let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return nil }
        ImageRenderer(content: view).render { _, draw in
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
        }
        context.closePDF()
        return data as Data
    }

    static func fileName(studentName: String, date: Date) -> String {
        let name = studentName
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        let day = date.formatted(.iso8601.year().month().day())
        return ["Opis", name, day].filter { !$0.isEmpty }.joined(separator: "-") + ".pdf"
    }

    /// Vrací `false` jen při chybě zápisu, zrušení dialogu není chyba.
    static func save(_ view: ExamProtocolView) -> Bool {
        guard let data = pdfData(for: view) else { return false }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = fileName(studentName: view.studentName, date: view.result.finishedAt)
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return true }
        do {
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}

/// Doplnění jména a třídy s náhledem protokolu.
struct ExamProtocolSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.examStudentName) private var studentName = ""
    @AppStorage(SettingsKey.examClassName) private var className = ""
    @State private var showsError = false

    let result: SessionResult

    private let previewScale = 0.62

    private var page: ExamProtocolView {
        ExamProtocolView(
            result: result,
            studentName: studentName.trimmingCharacters(in: .whitespaces),
            className: className.trimmingCharacters(in: .whitespaces)
        )
    }

    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            page
                .scaleEffect(previewScale, anchor: .topLeading)
                .frame(width: ExamProtocolView.pageSize.width * previewScale,
                       height: ExamProtocolView.pageSize.height * previewScale, alignment: .topLeading)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Protokol pro učitele")
                        .font(.title3.weight(.semibold))
                    Text("Doplň jméno a třídu a ulož PDF. Údaje zůstanou jen v tomhle Macu.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 10) {
                    TextField("Jméno", text: $studentName, prompt: Text("Jméno a příjmení"))
                    TextField("Třída", text: $className, prompt: Text("Třída"))
                }
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                Spacer()
                HStack {
                    Button("Zavřít", role: .cancel) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                    Spacer()
                    Button {
                        showsError = !ExamProtocolExporter.save(page)
                    } label: {
                        Label("Uložit PDF…", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                }
            }
            .frame(width: 280)
        }
        .padding(24)
        .alert("PDF se nepodařilo uložit", isPresented: $showsError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Zkus vybrat jinou složku.")
        }
    }
}
