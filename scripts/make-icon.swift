// Renders the app icon and menu bar icon PNGs into the asset catalog.
// Usage: swift scripts/make-icon.swift
import AppKit

let output = URL(filePath: "Doodad/Resources/Assets.xcassets/AppIcon.appiconset")
let menuBarOutput = URL(filePath: "Doodad/Resources/Assets.xcassets/MenuBarIcon.imageset")

func rgb(_ hex: Int) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

func fill(_ cg: CGContext, _ path: CGPath, _ color: CGColor) {
    cg.addPath(path)
    cg.setFillColor(color)
    cg.fillPath()
}

func rounded(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> CGPath {
    CGPath(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2), transform: nil)
}

/// Draws `body` rotated by `degrees` around a point.
func turned(_ cg: CGContext, _ x: CGFloat, _ y: CGFloat, _ degrees: CGFloat, _ body: () -> Void) {
    cg.saveGState()
    cg.translateBy(x: x, y: y)
    cg.rotate(by: degrees * .pi / 180)
    body()
    cg.restoreGState()
}

func context(pixels: Int) -> CGContext {
    CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
}

func png(_ context: CGContext) -> Data {
    NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
}

/// Five tools opened around one pivot, on a 1024 grid with y pointing down.
func tools(_ cg: CGContext, colors: [CGColor], hub: CGColor, pin: CGColor?) {
    for (index, color) in colors.enumerated() {
        turned(cg, 512, 525, CGFloat(index) * 72) {
            fill(cg, rounded(CGRect(x: -65, y: -300, width: 130, height: 365), 65), color)
        }
    }
    fill(cg, circle(512, 525, 108), hub)
    // Without a colour for it, the pin is cut out.
    cg.saveGState()
    if pin == nil { cg.setBlendMode(.clear) }
    fill(cg, circle(512, 525, 38), pin ?? .black)
    cg.restoreGState()
}

// A template image: only alpha matters.
func renderMenuBar(scale: Int) -> Data {
    let cg = context(pixels: 18 * scale)
    cg.translateBy(x: 0, y: CGFloat(18 * scale))
    cg.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
    // The tools reach 300 from the pivot; fit that into the 18 points.
    cg.translateBy(x: 9, y: 9.5)
    cg.scaleBy(x: 8.5 / 300, y: 8.5 / 300)
    cg.translateBy(x: -512, y: -525)
    tools(cg, colors: Array(repeating: .black, count: 5), hub: .black, pin: nil)
    return png(cg)
}

func render(pixels: Int) -> Data {
    let cg = context(pixels: pixels)
    // Laid out on a 1024 grid with y pointing down.
    cg.translateBy(x: 0, y: CGFloat(pixels))
    cg.scaleBy(x: CGFloat(pixels) / 1024, y: -CGFloat(pixels) / 1024)

    // Standard macOS icon grid: an 824/1024 rounded rectangle, centered.
    let rect = CGRect(x: 100, y: 100, width: 824, height: 824)
    cg.addPath(rounded(rect, 185))
    cg.clip()
    let gradient = CGGradient(colorsSpace: nil, colors: [rgb(0xFFFDF7), rgb(0xEDE6D8)] as CFArray, locations: nil)!
    cg.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])

    let colors = [0xFF6B6B, 0xFFC84A, 0x35C9A5, 0x4C8DFF, 0xB07CFF].map(rgb)
    tools(cg, colors: colors, hub: rgb(0x2B2350), pin: rgb(0xFFFDF7))
    return png(cg)
}

func write(_ images: [[String: String]], to folder: URL, properties: [String: String] = [:]) throws {
    var contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
    if !properties.isEmpty { contents["properties"] = properties }
    try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
        .write(to: folder.appending(path: "Contents.json"))
}

for folder in [output, menuBarOutput] {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
}

var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)@\(scale)x.png"
        try render(pixels: points * scale).write(to: output.appending(path: name))
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}
try write(images, to: output)

var menuBarImages: [[String: String]] = []
for scale in [1, 2] {
    let name = "menubar@\(scale)x.png"
    try renderMenuBar(scale: scale).write(to: menuBarOutput.appending(path: name))
    menuBarImages.append(["idiom": "mac", "scale": "\(scale)x", "filename": name])
}
try write(menuBarImages, to: menuBarOutput, properties: ["template-rendering-intent": "template"])
print("Wrote the icons")
