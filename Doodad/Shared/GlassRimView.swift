import AppKit

/// The specular rim of a Liquid Glass surface: a hairline stroke that is bright along the top-left,
/// nearly gone through the lower third, and picks up again at the bottom corners, the way the macOS 26
/// HUDs catch light. A gradient masked by a stroked rounded rect; a flat color would read as an outline.
/// Never takes a hit, so it can sit over interactive content.
final class GlassRimView: NSView {
    var cornerRadius: CGFloat = 20 {
        didSet { if cornerRadius != oldValue { needsLayout = true } }
    }

    private let gradient = CAGradientLayer()
    private let stroke = CAShapeLayer()

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        gradient.colors = [0.42, 0.20, 0.10, 0.24].map { NSColor.white.withAlphaComponent($0).cgColor }
        gradient.locations = [0, 0.32, 0.66, 1]
        gradient.startPoint = NSPoint(x: 0.35, y: 1)
        gradient.endPoint = NSPoint(x: 0.65, y: 0)
        stroke.fillColor = nil
        stroke.strokeColor = NSColor.black.cgColor
        stroke.lineWidth = 1
        gradient.mask = stroke
        layer?.addSublayer(gradient)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        let scale = window?.backingScaleFactor ?? 2
        gradient.contentsScale = scale
        stroke.contentsScale = scale
    }

    override func layout() {
        super.layout()
        guard bounds.width > 1 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = bounds
        stroke.frame = bounds
        let outline = bounds.insetBy(dx: 0.5, dy: 0.5)
        stroke.path = CGPath(roundedRect: outline,
                             cornerWidth: min(cornerRadius, outline.width / 2),
                             cornerHeight: min(cornerRadius, outline.height / 2), transform: nil)
        CATransaction.commit()
    }
}
