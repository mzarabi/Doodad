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

    /// Reads `#RRGGBB` (with optional alpha, or short `#RGB`), `rgb()` and `hsl()`. The whole
    /// text has to be the color. Alpha is ignored.
    init?(code: String) {
        let code = code.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if code.hasPrefix("#") {
            var digits = String(code.dropFirst())
            guard digits.allSatisfy(\.isHexDigit) else { return nil }
            // `#123` is more likely an issue number than a color.
            if digits.count == 3, digits.contains(where: \.isLetter) { digits = digits.map { "\($0)\($0)" }.joined() }
            guard digits.count == 6 || digits.count == 8, let value = Int(digits.prefix(6), radix: 16) else { return nil }
            self.init(red: value >> 16, green: value >> 8 & 0xFF, blue: value & 0xFF)
            return
        }
        guard let match = code.wholeMatch(of: /(rgb|hsl)a?\(([^()]*)\)/) else { return nil }
        let numbers = match.2.split(whereSeparator: { " ,/%".contains($0) }).map { Double($0) }
        guard numbers.count == 3 || numbers.count == 4, numbers.allSatisfy({ $0 != nil }) else { return nil }
        let values = numbers.compactMap(\.self)
        if match.1 == "rgb" {
            guard values.prefix(3).allSatisfy({ (0...255).contains($0) }) else { return nil }
            self.init(red: values[0] / 255, green: values[1] / 255, blue: values[2] / 255)
        } else {
            guard (0...360).contains(values[0]), values[1...2].allSatisfy({ (0...100).contains($0) }) else { return nil }
            let saturation = values[1] / 100, lightness = values[2] / 100
            func channel(_ offset: Double) -> Double {
                let k = (offset + values[0] / 30).truncatingRemainder(dividingBy: 12)
                return lightness - saturation * min(lightness, 1 - lightness) * max(-1, min(k - 3, 9 - k, 1))
            }
            self.init(red: channel(0), green: channel(8), blue: channel(4))
        }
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
