import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Obrázková karta s výsledkem cvičení – k poslání kamarádům, učiteli nebo na sociální sítě.
/// Vzhled je pevný (tmavá karta), aby vypadala stejně v každém tématu i na každém Macu.
struct ShareCardView: View {
    let result: SessionResult
    let accent: Color

    /// Adresa v patičce karty.
    static let siteText = "desetiprstka.cz"
    static let size = CGSize(width: 1080, height: 1080)

    private var isExam: Bool { result.mode == .exam }

    private var headline: String {
        isExam ? result.exam.grade.title : result.mode.title
    }

    private var accuracyColor: Color {
        switch result.accuracy {
        case 0.97...: Color(hex: 0x4ADE80)
        case 0.9..<0.97: Color(hex: 0xFACC15)
        default: Color(hex: 0xFB923C)
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0x0B0F1A), Color(hex: 0x151B2E)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            Circle()
                .fill(accent.opacity(0.22))
                .frame(width: 700, height: 700)
                .blur(radius: 140)
                .offset(x: 260, y: -300)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 14) {
                    Image(systemName: "keyboard")
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(accent)
                    Text("Desítca")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Text(result.finishedAt.formatted(date: .abbreviated, time: .omitted))
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }

                Spacer()

                Text(headline)
                    .font(.system(size: 40, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))

                HStack(alignment: .firstTextBaseline, spacing: 18) {
                    Text(Format.wpm(result.wpm))
                        .font(.system(size: 280, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Text("WPM")
                        .font(.system(size: 64, weight: .bold, design: .rounded))
                        .foregroundStyle(accent)
                }

                Spacer()

                HStack(spacing: 20) {
                    statBox(title: String(localized: "Přesnost"),
                            value: Format.percent(result.accuracy),
                            tint: accuracyColor)
                    statBox(title: String(localized: "Chyby"),
                            value: "\(result.errors)",
                            tint: result.errors == 0 ? Color(hex: 0x4ADE80) : .white)
                    statBox(title: String(localized: "Čas"),
                            value: Format.duration(result.duration),
                            tint: .white)
                }

                Spacer().frame(height: 44)

                Text(Self.siteText)
                    .font(.system(size: 30, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.5))
            }
            .padding(72)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .environment(\.colorScheme, .dark)
    }

    private func statBox(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
            Text(value)
                .font(.system(size: 54, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .padding(28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

/// Vykreslení karty do obrázku a práce se schránkou / souborem.
@MainActor
enum ShareCardExporter {
    static func image(for result: SessionResult, accent: Color) -> NSImage? {
        let renderer = ImageRenderer(content: ShareCardView(result: result, accent: accent))
        renderer.scale = 1
        return renderer.nsImage
    }

    static func copy(_ image: NSImage) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([image])
    }

    static func pngData(from image: NSImage) -> Data? {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(using: .png, properties: [:])
    }

    /// Nabídne uložení PNG. Vrací `true`, pokud se soubor uložil.
    @discardableResult
    static func save(_ image: NSImage) -> Bool {
        guard let data = pngData(from: image) else { return false }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "Desitca-vysledek.png"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        do {
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}

/// Tlačítko „Sdílet výsledek“ pro obrazovku výsledků.
struct ShareResultButton: View {
    @Environment(\.theme) private var theme
    let result: SessionResult

    @State private var image: NSImage?

    var body: some View {
        Menu {
            if let image {
                ShareLink(
                    item: Image(nsImage: image),
                    preview: SharePreview(String(localized: "Můj výsledek"), image: Image(nsImage: image))
                ) {
                    Label("Sdílet…", systemImage: "square.and.arrow.up")
                }
                Button {
                    ShareCardExporter.copy(image)
                } label: {
                    Label("Kopírovat obrázek", systemImage: "doc.on.doc")
                }
                Button {
                    ShareCardExporter.save(image)
                } label: {
                    Label("Uložit jako obrázek…", systemImage: "square.and.arrow.down")
                }
            }
        } label: {
            Label("Sdílet výsledek", systemImage: "square.and.arrow.up")
        }
        .menuStyle(.button)
        .fixedSize()
        .task(id: result.startedAt) {
            image = ShareCardExporter.image(for: result, accent: theme.accent)
        }
    }
}
