import SwiftUI

/// Keep Awake at the top of the menu: what it's doing, and one button per length.
struct KeepAwakeMenuView: View {
    let keepAwake: KeepAwakeController
    let preferences: Preferences

    static let width: CGFloat = 280

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Keep Awake").fontWeight(.semibold)
                Text(status).font(.callout).foregroundStyle(.secondary)
            }
            HStack(spacing: 4) {
                ForEach(KeepAwakeDuration.allCases, id: \.self) { duration in
                    let selected = keepAwake.active == duration
                    Button(duration.shortTitle) {
                        if selected {
                            keepAwake.stop()
                        } else {
                            // The length picked here is the one Settings and the shortcut use next.
                            preferences.keepAwakeDuration = duration
                            keepAwake.start(duration)
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.callout.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 26)
                    .background(selected ? Color(red: 1, green: 0.73, blue: 0.18) : Color.primary.opacity(0.08),
                                in: RoundedRectangle(cornerRadius: 6))
                    .foregroundStyle(selected ? Color.black.opacity(0.85) : Color.primary)
                    .accessibilityLabel(duration.title)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(width: Self.width)
    }

    private var status: String {
        if let message = keepAwake.message, !keepAwake.isOn { return message }
        guard keepAwake.isOn else { return "Off" }
        if let endsAt = keepAwake.endsAt {
            return "On until \(endsAt.formatted(date: .omitted, time: .shortened))"
        }
        return "On until turned off"
    }
}

extension KeepAwakeDuration {
    var shortTitle: String {
        switch self {
        case .halfHour: "30m"
        case .hour: "1h"
        case .twoHours: "2h"
        case .fourHours: "4h"
        case .indefinitely: "∞"
        }
    }
}
