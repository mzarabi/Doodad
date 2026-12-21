import SwiftUI

/// Covers a screen while the keyboard is locked.
struct CleaningView: View {
    let cleaning: CleaningController

    private var time: String {
        Duration.seconds(cleaning.secondsLeft).formatted(.time(pattern: .minuteSecond))
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "sparkles")
                .font(.system(size: 34))
            Text("Keyboard locked")
                .font(.title.weight(.semibold))
            Text(time)
                .font(.system(size: 52, weight: .light))
                .monospacedDigit()
            Text(cleaning.locksPointer
                ? "Wipe away. Clicks are ignored too, until the countdown ends."
                : "Wipe away. It unlocks when the countdown ends.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if !cleaning.locksPointer {
                Button("Done") { cleaning.stop() }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .padding(.top, 6)
            }
        }
        .padding(32)
        .frame(width: 380)
        .background(ClearGlass(cornerRadius: 24, dim: 0.45, dark: true))
        .environment(\.colorScheme, .dark)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.55))
    }
}
