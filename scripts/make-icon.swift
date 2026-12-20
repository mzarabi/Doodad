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

/// Five tools fanned around one pivot, each lying over the one before, on a 1024 grid with y
/// pointing down. `separate` draws whatever sets a tool apart from the one underneath it.
func tools(_ cg: CGContext, colors: [CGColor], separate: (CGPath, () -> Void) -> Void) {
    let blade = rounded(CGRect(x: -90, y: -310, width: 180, height: 340), 90)
    /// Another tool's outline, `places` round from the one being drawn.
    func outline(_ places: CGFloat) -> CGPath {
        var turn = CGAffineTransform(rotationAngle: places * 72 * .pi / 180)
        return blade.copy(using: &turn)!
    }
    func clipOutside(_ path: CGPath) {
        cg.addRect(CGRect(x: -1024, y: -1024, width: 2048, height: 2048))
        cg.addPath(path)
        cg.clip(using: .evenOdd)
    }
    func tool(_ index: Int, clip: () -> Void) {
        turned(cg, 512, 525, CGFloat(index) * 72 - 10) {
            clip()
            separate(blade) { fill(cg, blade, colors[index]) }
        }
    }
    for index in 0..<4 { tool(index) {} }
    // The first tool lies over the last one. So the last one stays off it altogether, and then
    // only the first one's edge is added where they meet. Redrawing it would leave a seam.
    tool(4) { clipOutside(outline(1)) }
    tool(0) {
        cg.addPath(outline(-1))
        cg.clip()
        clipOutside(blade)
    }
}

let colors = [0xFF6B6B, 0xFFC84A, 0x35C9A5, 0x4C8DFF, 0xB07CFF].map(rgb)

// Without colours it's a template image, where only alpha matters.
func renderMenuBar(scale: Int, colors: [CGColor] = Array(repeating: .black, count: 5)) -> Data {
    let cg = context(pixels: 18 * scale)
    cg.translateBy(x: 0, y: CGFloat(18 * scale))
    cg.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
    // The tools reach 320 from the pivot; fit that into the 18 points.
    cg.translateBy(x: 9, y: 9)
    cg.scaleBy(x: 8.53 / 320, y: 8.53 / 320)
    cg.translateBy(x: -512, y: -525)
    // In one colour, a cut-out edge tells the tools apart.
    tools(cg, colors: colors) { blade, draw in
        cg.saveGState()
        cg.setBlendMode(.clear)
        cg.addPath(blade)
        cg.setLineWidth(52)
        cg.strokePath()
        cg.restoreGState()
        draw()
    }
    cg.setBlendMode(.clear)
    fill(cg, circle(512, 525, 62), .black)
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
    let gradient = CGGradient(colorsSpace: nil, colors: [rgb(0x35363F), rgb(0x15161B)] as CFArray, locations: nil)!
    cg.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])

    tools(cg, colors: colors) { _, draw in
        cg.saveGState()
        // Shadows are sized in pixels, whatever the transform.
        cg.setShadow(offset: .zero, blur: 22 * CGFloat(pixels) / 1024, color: CGColor(gray: 0, alpha: 0.6))
        draw()
        cg.restoreGState()
    }
    fill(cg, circle(512, 525, 80), rgb(0xFFF6E6))
    fill(cg, circle(512, 525, 30), rgb(0x1B1C22))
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
// Shown while Keep Awake is on: the same mark, in colour.
let awakeOutput = URL(filePath: "Doodad/Resources/Assets.xcassets/MenuBarIconAwake.imageset")
try FileManager.default.createDirectory(at: awakeOutput, withIntermediateDirectories: true)
var awakeImages: [[String: String]] = []
for scale in [1, 2] {
    let name = "awake@\(scale)x.png"
    try renderMenuBar(scale: scale, colors: colors).write(to: awakeOutput.appending(path: name))
    awakeImages.append(["idiom": "mac", "scale": "\(scale)x", "filename": name])
}
try write(awakeImages, to: awakeOutput, properties: ["template-rendering-intent": "original"])

// The README's copy. GitHub caches images by name, so change the number along with the artwork.
try FileManager.default.createDirectory(at: URL(filePath: "docs"), withIntermediateDirectories: true)
try render(pixels: 256).write(to: URL(filePath: "docs/icon-2.png"))
print("Wrote the icons")
