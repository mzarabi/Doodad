import SwiftUI

struct SettingsPage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                content
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct SettingsSection<Content: View>: View {
    var title: String?
    var subtitle: String?
    @ViewBuilder var content: Content
    @Environment(\.settingsQuery) private var query

    private var headerMatches: Bool {
        SettingsSearch.matches(query, in: [title ?? "", subtitle ?? ""])
    }

    var body: some View {
        Group(subviews: content) { subviews in
            let visible = subviews.filter { rowIsVisible($0) }
            if !visible.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    if let title {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(title)
                                .font(.headline)
                            if let subtitle {
                                Text(subtitle)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                    VStack(spacing: 0) {
                        ForEach(Array(visible.enumerated()), id: \.offset) { index, subview in
                            if index > 0 { Divider().padding(.leading, 14) }
                            subview
                        }
                    }
                    .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
                }
            }
        }
    }

    private func rowIsVisible(_ subview: Subview) -> Bool {
        let text = query.trimmingCharacters(in: .whitespaces)
        if text.isEmpty || headerMatches { return true }
        return subview.containerValues.settingsItem?.matches(text) ?? false
    }
}

struct SettingsRow<Control: View>: View {
    let item: SettingsItem
    var title: String?
    var subtitle: String?
    /// `.top` keeps the control from moving when the subtitle's line count changes.
    var controlAlignment: VerticalAlignment = .center
    @ViewBuilder var control: Control

    init(
        _ item: SettingsItem,
        title: String? = nil,
        subtitle: String? = nil,
        controlAlignment: VerticalAlignment = .center,
        @ViewBuilder control: () -> Control
    ) {
        assert(SettingsItem.all.contains(item), "Add \(item.title) to SettingsItem.all")
        self.item = item
        self.title = title
        self.subtitle = subtitle
        self.controlAlignment = controlAlignment
        self.control = control()
    }

    var body: some View {
        HStack(alignment: controlAlignment, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title ?? item.title)
                if let subtitle = subtitle ?? item.subtitle {
                    Text(subtitle)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            control
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .containerValue(\.settingsItem, item)
    }
}

extension View {
    func settingsMenu() -> some View { modifier(SettingsMenuStyle()) }
}

private struct SettingsMenuStyle: ViewModifier {
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .pickerStyle(.menu)
            .buttonStyle(.borderless)
            .menuIndicator(.hidden)
            .fixedSize()
            .padding(.trailing, 14)
            .overlay(alignment: .trailing) {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .allowsHitTesting(false)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(hovering ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 6))
            .onHover { hovering = $0 }
            .animation(.easeOut(duration: 0.12), value: hovering)
            .frame(width: 220, alignment: .trailing)
    }
}

struct SettingsSwitch: View {
    @Binding var isOn: Bool

    var body: some View {
        Toggle("", isOn: $isOn)
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
    }
}

extension View {
    /// Settings that don't apply right now stay in place, dimmed and inactive, rather than
    /// disappearing, so the page doesn't jump around.
    func settingsEnabled(_ enabled: Bool) -> some View {
        disabled(!enabled).opacity(enabled ? 1 : 0.4)
    }
}

struct SettingsSlider<Readout: View>: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    @ViewBuilder var readout: Readout

    var body: some View {
        HStack {
            // Snapped here instead of with `step:`, which makes macOS draw a tick mark per step.
            Slider(value: snapped, in: range)
                .frame(width: 140)
            readout
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 76, alignment: .trailing)
        }
    }

    private var snapped: Binding<Double> {
        Binding {
            value
        } set: {
            let rounded = ($0 / step).rounded() * step
            let clamped = range.clamp(rounded)
            if clamped != value { value = clamped }
        }
    }
}

struct ErrorLabel: View {
    let message: String?

    var body: some View {
        if let message {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red).font(.callout).lineLimit(2)
        }
    }
}

/// Grey explanatory text that lines up with the section titles.
struct Callout: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }
}
