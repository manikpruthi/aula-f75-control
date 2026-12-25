import AppKit
import AulaF75Core

@MainActor
final class CardView: NSView {
    private let fillColor: NSColor
    private let borderColor: NSColor
    private let cornerRadius: CGFloat

    init(
        fillColor: NSColor = .controlBackgroundColor,
        borderColor: NSColor = NSColor.labelColor.withAlphaComponent(0.09),
        cornerRadius: CGFloat = 10
    ) {
        self.fillColor = fillColor
        self.borderColor = borderColor
        self.cornerRadius = cornerRadius
        super.init(frame: .zero)
        wantsLayer = true
        translatesAutoresizingMaskIntoConstraints = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        guard let layer else { return }
        layer.backgroundColor = fillColor.cgColor
        layer.borderColor = borderColor.cgColor
        layer.borderWidth = 1
        layer.cornerRadius = cornerRadius
    }
}

@MainActor
final class PillView: NSView {
    private let label = NSTextField(labelWithString: "")
    private let tint: NSColor

    init(text: String, tint: NSColor, textColor: NSColor? = nil, fontSize: CGFloat = 11, bold: Bool = false) {
        self.tint = tint
        super.init(frame: .zero)
        wantsLayer = true
        translatesAutoresizingMaskIntoConstraints = false
        label.stringValue = text
        label.font = .systemFont(ofSize: fontSize, weight: bold ? .bold : .semibold)
        label.textColor = textColor ?? tint
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 3),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -3),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = tint.withAlphaComponent(0.15).cgColor
        layer?.cornerRadius = bounds.height / 2
    }

    func setText(_ text: String) {
        label.stringValue = text
    }
}

@MainActor
final class HairlineView: NSView {
    private let axis: NSLayoutConstraint.Orientation

    init(_ axis: NSLayoutConstraint.Orientation) {
        self.axis = axis
        super.init(frame: .zero)
        wantsLayer = true
        translatesAutoresizingMaskIntoConstraints = false
        if axis == .horizontal {
            heightAnchor.constraint(equalToConstant: 1).isActive = true
        } else {
            widthAnchor.constraint(equalToConstant: 1).isActive = true
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = NSColor.separatorColor.cgColor
    }
}

@MainActor
final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

extension NSColor {
    convenience init(keyRGB c: KeyRGB) {
        self.init(srgbRed: CGFloat(c.r) / 255.0, green: CGFloat(c.g) / 255.0, blue: CGFloat(c.b) / 255.0, alpha: 1.0)
    }

    func toKeyRGB() -> KeyRGB {
        let srgb = usingColorSpace(.sRGB) ?? self
        return KeyRGB(
            r: UInt8(max(0, min(255, (srgb.redComponent * 255).rounded()))),
            g: UInt8(max(0, min(255, (srgb.greenComponent * 255).rounded()))),
            b: UInt8(max(0, min(255, (srgb.blueComponent * 255).rounded())))
        )
    }
}

@MainActor
func makeSymbolImage(_ name: String, size: CGFloat = 14, color: NSColor? = nil) -> NSImage? {
    let config = NSImage.SymbolConfiguration(pointSize: size, weight: .regular)
    guard let img = NSImage(systemSymbolName: name, accessibilityDescription: name)?.withSymbolConfiguration(config) else {
        return nil
    }
    if let color {
        return img.withSymbolConfiguration(NSImage.SymbolConfiguration(hierarchicalColor: color))
    }
    return img
}

@MainActor
func makeLabel(_ text: String, size: CGFloat = 13, weight: NSFont.Weight = .regular, color: NSColor = .labelColor, monospaced: Bool = false) -> NSTextField {
    let tf = NSTextField(labelWithString: text)
    tf.font = monospaced ? .monospacedSystemFont(ofSize: size, weight: weight) : .systemFont(ofSize: size, weight: weight)
    tf.textColor = color
    tf.lineBreakMode = .byTruncatingTail
    tf.translatesAutoresizingMaskIntoConstraints = false
    return tf
}

@MainActor
func makeWrappingLabel(_ text: String, size: CGFloat = 12, color: NSColor = .secondaryLabelColor) -> NSTextField {
    let tf = NSTextField(wrappingLabelWithString: text)
    tf.font = .systemFont(ofSize: size)
    tf.textColor = color
    tf.translatesAutoresizingMaskIntoConstraints = false
    return tf
}

@MainActor
func makeScrollContainer(documentView: NSView) -> NSScrollView {
    let scroll = NSScrollView()
    scroll.translatesAutoresizingMaskIntoConstraints = false
    scroll.hasVerticalScroller = true
    scroll.autohidesScrollers = true
    scroll.drawsBackground = false
    scroll.borderType = .noBorder
    scroll.documentView = documentView

    if let clip = documentView.superview {
        NSLayoutConstraint.activate([
            documentView.topAnchor.constraint(equalTo: clip.topAnchor),
            documentView.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            documentView.trailingAnchor.constraint(equalTo: clip.trailingAnchor),
        ])
    }
    return scroll
}
