import SwiftUI

#if DEBUG
/// Ruční testování dlouhých režimů: `--autopilot 90` píše sám rychlostí 90 WPM
/// a občas se splete (`--autopilot-chyby 2` = 2 % úhozů). Jen ve vývojové verzi.
private struct TypingAutopilot: ViewModifier {
    let viewModel: PracticeViewModel

    private static func argument(_ name: String) -> Double? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count else { return nil }
        return Double(arguments[index + 1])
    }

    func body(content: Content) -> some View {
        content.task(id: ObjectIdentifier(viewModel.engine)) {
            guard let wpm = Self.argument("--autopilot"), wpm > 0 else { return }
            let errorRate = (Self.argument("--autopilot-chyby") ?? 1) / 100
            try? await Task.sleep(for: .seconds(1))
            while !Task.isCancelled, let expected = viewModel.engine.expected {
                let isMistake = Double.random(in: 0..<1) < errorRate
                viewModel.handleInput(isMistake ? (expected == "x" ? "y" : "x") : String(expected))
                try? await Task.sleep(for: .seconds(60 / (wpm * 5) * Double.random(in: 0.6...1.4)))
            }
        }
    }
}
#endif

extension View {
    @ViewBuilder
    func typingAutopilot(_ viewModel: PracticeViewModel) -> some View {
        #if DEBUG
        modifier(TypingAutopilot(viewModel: viewModel))
        #else
        self
        #endif
    }
}
