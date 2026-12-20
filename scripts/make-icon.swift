// Renders the app icon and menu bar icon PNGs into the asset catalog.
// Usage: swift scripts/make-icon.swift
import AppKit

let output = URL(filePath: "Doodad/Resources/Assets.xcassets/AppIcon.appiconset")
let menuBarOutput = URL(filePath: "Doodad/Resources/Assets.xcassets/MenuBarIcon.imageset")

/// A four-point sparkle centered on `center`.
func sparkle(center: CGPoint, radius: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let tips = [CGPoint(x: 0, y: -1), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: -1, y: 0)]
    func point(_ unit: CGPoint, _ length: CGFloat) -> CGPoint {
        CGPoint(x: center.x + unit.x * length, y: center.y + unit.y * length)
    }
    path.move(to: point(tips[0], radius))
    for index in 1...4 {
        path.addQuadCurve(to: point(tips[index % 4], radius), control: center)
    }
    path.closeSubpath()
    return path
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

// A template image: only alpha matters.
func renderMenuBar(scale: Int) -> Data {
    let cg = context(pixels: 18 * scale)
    cg.translateBy(x: 0, y: CGFloat(18 * scale))
    cg.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
    cg.addPath(sparkle(center: CGPoint(x: 8, y: 10), radius: 7.5))
    cg.addPath(sparkle(center: CGPoint(x: 14, y: 4), radius: 3.5))
    cg.setFillColor(.black)
    cg.fillPath()
    return png(cg)
}

func render(pixels: Int) -> Data {
    let cg = context(pixels: pixels)
    // Laid out on a 1024 grid with y pointing down.
    cg.translateBy(x: 0, y: CGFloat(pixels))
    cg.scaleBy(x: CGFloat(pixels) / 1024, y: -CGFloat(pixels) / 1024)

    // Standard macOS icon grid: an 824/1024 rounded rectangle, centered.
    let rect = CGRect(x: 100, y: 100, width: 824, height: 824)
    cg.addPath(CGPath(roundedRect: rect, cornerWidth: 185, cornerHeight: 185, transform: nil))
    cg.setFillColor(CGColor(srgbRed: 0x5B / 255, green: 0x4B / 255, blue: 0xD6 / 255, alpha: 1))
    cg.fillPath()

    cg.addPath(sparkle(center: CGPoint(x: 470, y: 554), radius: 290))
    cg.setFillColor(CGColor(gray: 1, alpha: 1))
    cg.fillPath()
    cg.addPath(sparkle(center: CGPoint(x: 718, y: 306), radius: 130))
    cg.setFillColor(CGColor(srgbRed: 1, green: 0xC8 / 255, blue: 0x4A / 255, alpha: 1))
    cg.fillPath()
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
