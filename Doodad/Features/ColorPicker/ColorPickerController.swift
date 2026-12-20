import AppKit

/// Picks a color with the system loupe, which needs no Screen Recording permission.
final class ColorPickerController {
    private let preferences: Preferences
    /// Kept while the loupe is open.
    private var sampler: NSColorSampler?

    init(preferences: Preferences) {
        self.preferences = preferences
    }

    func pick() {
        guard sampler == nil else { return }
        let sampler = NSColorSampler()
        self.sampler = sampler
        sampler.show { color in
            Task { @MainActor [weak self] in
                self?.sampler = nil
                if let color { self?.picked(color) }
            }
        }
    }

    func copy(_ color: PickedColor) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(preferences.colorFormat.string(for: color), forType: .string)
    }

    private func picked(_ color: NSColor) {
        // The loupe answers in the display's color space.
        guard let srgb = color.usingColorSpace(.sRGB) else { return }
        let picked = PickedColor(red: srgb.redComponent, green: srgb.greenComponent, blue: srgb.blueComponent)
        preferences.recentColors = PickedColor.recents(preferences.recentColors, adding: picked)
        copy(picked)
    }
}
