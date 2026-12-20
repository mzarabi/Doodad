import AppKit
import SwiftUI

/// Liquid Glass tuned like the system HUDs: a blur and a dim sit underneath for legibility, a
/// specular rim catches the light on top, and the glass is grown 1 pt past the card and clipped
/// back so its own window-like border is cut off. Drawn behind the card's content.
struct ClearGlass: NSViewRepresentable {
    var cornerRadius: CGFloat
    /// 0...1 strength of the dim behind the content.
    var dim: Double
    var dark: Bool

    private static let bleed: CGFloat = 1

    func makeNSView(context: Context) -> Host {
        let host = Host()
        host.wantsLayer = true
        host.layer?.cornerCurve = .continuous
        host.layer?.masksToBounds = true

        let inner = NSView()
        let haze = NSVisualEffectView()
        haze.material = .hudWindow
        haze.blendingMode = .behindWindow
        haze.state = .active
        haze.alphaValue = 1
        let rim = GlassRimView()
        for layer in [haze, host.dimView, rim] { pin(layer, in: inner) }
        host.rim = rim

        let glass = NSGlassEffectView()
        // Frosted rather than clear (as in Orb), so what's behind doesn't compete with the text.
        glass.style = .regular
        glass.contentView = inner
        glass.translatesAutoresizingMaskIntoConstraints = false
        host.glass = glass
        host.addSubview(glass)
        let bleed = Self.bleed
        NSLayoutConstraint.activate([
            glass.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: -bleed),
            glass.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: bleed),
            glass.topAnchor.constraint(equalTo: host.topAnchor, constant: -bleed),
            glass.bottomAnchor.constraint(equalTo: host.bottomAnchor, constant: bleed),
        ])
        return host
    }

    func updateNSView(_ host: Host, context: Context) {
        host.layer?.cornerRadius = cornerRadius
        host.glass?.cornerRadius = cornerRadius + Self.bleed
        host.rim?.cornerRadius = cornerRadius
        host.dimView.layer?.backgroundColor = (dark ? NSColor.black : NSColor.white)
            .withAlphaComponent(min(max(dim, 0), 1) * 0.8).cgColor
    }

    private func pin(_ view: NSView, in container: NSView) {
        view.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            view.topAnchor.constraint(equalTo: container.topAnchor),
            view.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
    }

    final class Host: NSView {
        var glass: NSGlassEffectView?
        var rim: GlassRimView?
        let dimView: NSView = {
            let view = NSView()
            view.wantsLayer = true
            return view
        }()

        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}
