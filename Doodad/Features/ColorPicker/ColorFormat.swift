import Foundation

/// An sRGB color with 8 bits per channel.
nonisolated struct PickedColor: Codable, Equatable, Hashable, Sendable {
    var red: Int
    var green: Int
    var blue: Int

    init(red: Int, green: Int, blue: Int) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Components from 0 to 1. Values outside the range (wide-gamut colors) are clipped.
    init(red: Double, green: Double, blue: Double) {
        func byte(_ value: Double) -> Int { Int((min(max(value, 0), 1) * 255).rounded()) }
        self.init(red: byte(red), green: byte(green), blue: byte(blue))
    }

    /// Hue in degrees, saturation and lightness in percent.
    var hsl: (hue: Int, saturation: Int, lightness: Int) {
        let r = Double(red) / 255, g = Double(green) / 255, b = Double(blue) / 255
        let high = max(r, g, b), low = min(r, g, b), delta = high - low
        let lightness = (high + low) / 2
        guard delta > 0 else { return (0, 0, Int((lightness * 100).rounded())) }
        let saturation = delta / (1 - abs(2 * lightness - 1))
        var hue = switch high {
        case r: (g - b) / delta
        case g: (b - r) / delta + 2
        default: (r - g) / delta + 4
        }
        hue *= 60
        if hue < 0 { hue += 360 }
        return (Int(hue.rounded()) % 360, Int((saturation * 100).rounded()), Int((lightness * 100).rounded()))
    }

    /// The list with `color` first, without duplicates, at most `limit` long.
    static func recents(_ list: [PickedColor], adding color: PickedColor, limit: Int = 10) -> [PickedColor] {
        Array(([color] + list.filter { $0 != color }).prefix(limit))
    }
}

nonisolated enum ColorFormat: String, PreferenceOption {
    case hex, rgb, hsl

    var title: String { rawValue.uppercased() }

    func string(for color: PickedColor) -> String {
        switch self {
        case .hex:
            return String(format: "#%02X%02X%02X", color.red, color.green, color.blue)
        case .rgb:
            return "rgb(\(color.red), \(color.green), \(color.blue))"
        case .hsl:
            let hsl = color.hsl
            return "hsl(\(hsl.hue), \(hsl.saturation)%, \(hsl.lightness)%)"
        }
    }
}
