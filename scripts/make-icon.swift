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

/// A hexagon with flat sides at the top and bottom.
func hexagon(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> CGPath {
    let path = CGMutablePath()
    path.addLines(between: (0..<6).map { corner in
        let angle = CGFloat(corner) * .pi / 3
        return CGPoint(x: x + radius * cos(angle), y: y + radius * sin(angle))
    })
    path.closeSubpath()
    return path
}

/// Fills `path` with a gradient running from its top to its bottom, with y pointing down.
func shade(_ cg: CGContext, _ path: CGPath, _ top: Int, _ bottom: Int) {
    cg.saveGState()
    cg.addPath(path)
    cg.clip()
    let gradient = CGGradient(colorsSpace: nil, colors: [rgb(top), rgb(bottom)] as CFArray, locations: nil)!
    let bounds = path.boundingBox
    cg.drawLinearGradient(
        gradient, start: CGPoint(x: bounds.midX, y: bounds.minY), end: CGPoint(x: bounds.midX, y: bounds.maxY), options: [])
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

// A template image when there's no colour, where only alpha matters.
func renderMenuBar(scale: Int, color: CGColor = .black) -> Data {
    let cg = context(pixels: 18 * scale)
    cg.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
    let nut = hexagon(9, 9, 8)
    cg.addPath(nut)
    cg.setFillColor(color)
    cg.setStrokeColor(color)
    // A round-joined edge softens the corners.
    cg.setLineWidth(1)
    cg.setLineJoin(.round)
    cg.drawPath(using: .fillStroke)
    cg.setBlendMode(.clear)
    fill(cg, circle(9, 9, 3.75), .black)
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
    shade(cg, CGPath(rect: rect, transform: nil), 0x35363F, 0x15161B)

    // A brass nut. Each ring's gradient runs against the one outside it, which reads as a bevel.
    let nut = hexagon(512, 512, 330)
    cg.saveGState()
    // Shadows are sized in pixels, whatever the transform.
    let unit = CGFloat(pixels) / 1024
    cg.setShadow(offset: CGSize(width: 0, height: -12 * unit), blur: 28 * unit, color: CGColor(gray: 0, alpha: 0.55))
    fill(cg, nut, rgb(0x8A5A1E))
    cg.restoreGState()
    shade(cg, nut, 0xFFD98A, 0x8A5A1E)
    shade(cg, circle(512, 512, 240), 0xA8722A, 0xF0C060)
    shade(cg, circle(512, 512, 215), 0xF7CC70, 0xB57C2C)
    shade(cg, circle(512, 512, 150), 0x0E0F13, 0x3A2A14)
    // The thread would only be noise on the smallest icons.
    if pixels >= 64 {
        cg.setStrokeColor(rgb(0x6B4A1C))
        cg.setLineWidth(8)
        for radius: CGFloat in [128, 102, 76] { cg.strokeEllipse(in: circle(512, 512, radius).boundingBox) }
    }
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
// Shown while Keep Awake is on: the same mark, in amber-gold.
let awakeOutput = URL(filePath: "Doodad/Resources/Assets.xcassets/MenuBarIconAwake.imageset")
try FileManager.default.createDirectory(at: awakeOutput, withIntermediateDirectories: true)
var awakeImages: [[String: String]] = []
for scale in [1, 2] {
    let name = "awake@\(scale)x.png"
    try renderMenuBar(scale: scale, color: rgb(0xC8892E)).write(to: awakeOutput.appending(path: name))
    awakeImages.append(["idiom": "mac", "scale": "\(scale)x", "filename": name])
}
try write(awakeImages, to: awakeOutput, properties: ["template-rendering-intent": "original"])

// The README's copy. GitHub caches images by name, so change the number along with the artwork.
try FileManager.default.createDirectory(at: URL(filePath: "docs"), withIntermediateDirectories: true)
try render(pixels: 256).write(to: URL(filePath: "docs/icon-3.png"))
print("Wrote the icons")
