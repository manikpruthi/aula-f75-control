import AppKit
import AulaF75Core

/// Draws the entire 80-key AULA F75 layout and rotary knob in a single CoreGraphics pass (0 subviews).
@MainActor
final class KeyboardCanvasView: NSView {
    enum Mode {
        case rgb(colors: [UInt8], baseline: [UInt8], selected: Set<Int>)
        case keymap(matrix: [UInt8], baseline: [UInt8], protected: [Int: String], selected: Int?)
    }

    var mode: Mode = .rgb(colors: [], baseline: [], selected: []) {
        didSet {
            rebuildToolTips()
            needsDisplay = true
        }
    }

    var onToggleRGBKey: ((Int, Bool) -> Void)?
    var onSelectKeymapKey: ((Int) -> Void)?

    private var dragSelecting: Bool?
    private var lastDraggedKey: Int?

    override var isFlipped: Bool { true }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(greaterThanOrEqualToConstant: 260).isActive = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private struct LayoutMetrics {
        let pad: CGFloat
        let scale: CGFloat
        let originX: CGFloat
        let originY: CGFloat
        let chassisRect: NSRect
    }

    private func metrics() -> LayoutMetrics {
        let pad: CGFloat = 16
        let availW = max(120, bounds.width - pad * 2)
        let availH = max(90, bounds.height - pad * 2)
        let scale = min(availW / F75Layout.totalWidth, availH / F75Layout.totalHeight)
        let boardW = F75Layout.totalWidth * scale
        let boardH = F75Layout.totalHeight * scale
        let chassisW = boardW + pad * 2
        let chassisH = boardH + pad * 2
        let ox = (bounds.width - chassisW) / 2
        let oy = (bounds.height - chassisH) / 2
        return LayoutMetrics(
            pad: pad,
            scale: scale,
            originX: ox,
            originY: oy,
            chassisRect: NSRect(x: ox, y: oy, width: chassisW, height: chassisH)
        )
    }

    private func keyRect(for key: KeyDefinition, metrics m: LayoutMetrics) -> NSRect {
        let x = m.originX + m.pad + (key.x - F75Layout.minX) * m.scale
        let y = m.originY + m.pad + (key.y - F75Layout.minY) * m.scale
        return NSRect(x: x, y: y, width: key.width * m.scale, height: key.height * m.scale)
    }

    private func hitTestKey(at point: NSPoint) -> KeyDefinition? {
        let m = metrics()
        for key in F75Layout.keys {
            if keyRect(for: key, metrics: m).contains(point) {
                return key
            }
        }
        return nil
    }

    private func rebuildToolTips() {
        removeAllToolTips()
        let m = metrics()
        for key in F75Layout.keys {
            let rect = keyRect(for: key, metrics: m)
            let tip: String
            switch mode {
            case .rgb(let colors, _, _):
                let c = PerKeyRGBTable.color(in: colors, matrixIndex: key.matrixIndex)
                tip = "\(key.name) — \(c.hexString)"
            case .keymap(let matrix, _, let protected, _):
                let b = KeymapTable.binding(in: matrix, matrixIndex: key.matrixIndex)
                let desc = F75Layout.describe(b).long
                tip = protected[key.matrixIndex] != nil ? "\(key.name): \(desc) (Protected)" : "\(key.name): \(desc)"
            }
            addToolTip(rect, owner: tip as NSString, userData: nil)
        }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        rebuildToolTips()
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard bounds.width > 40, bounds.height > 40 else { return }
        let m = metrics()

        // Chassis backdrop
        let chassisPath = NSBezierPath(roundedRect: m.chassisRect, xRadius: 12, yRadius: 12)
        NSColor.controlBackgroundColor.setFill()
        chassisPath.fill()
        NSColor.labelColor.withAlphaComponent(0.11).setStroke()
        chassisPath.lineWidth = 1
        chassisPath.stroke()

        // Decorative rotary knob at top-right (above Del)
        let knobSize = 26 * m.scale
        let knobCenterX = m.originX + m.pad + (604 - F75Layout.minX + 12.5) * m.scale
        let knobCenterY = m.originY + m.pad + (30 - F75Layout.minY + 13.5) * m.scale
        let knobRect = NSRect(x: knobCenterX - knobSize / 2, y: knobCenterY - knobSize / 2, width: knobSize, height: knobSize)
        let knobPath = NSBezierPath(ovalIn: knobRect)
        NSColor.labelColor.withAlphaComponent(0.09).setFill()
        knobPath.fill()
        NSColor.labelColor.withAlphaComponent(0.28).setStroke()
        knobPath.lineWidth = 1.4
        knobPath.stroke()
        // Knob indicator notch
        let notchPath = NSBezierPath()
        notchPath.move(to: NSPoint(x: knobCenterX, y: knobCenterY - knobSize * 0.12))
        notchPath.line(to: NSPoint(x: knobCenterX, y: knobCenterY - knobSize * 0.36))
        notchPath.lineWidth = 1.5
        notchPath.lineCapStyle = .round
        NSColor.secondaryLabelColor.setStroke()
        notchPath.stroke()

        let radius = max(4, 5 * m.scale)
        let baseFontSize = max(8, min(11.0, 8.2 * m.scale))
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byClipping

        let lockImage = makeSymbolImage("lock.fill", size: max(6.5, 7.5 * m.scale), color: .systemOrange)

        for key in F75Layout.keys {
            let rect = keyRect(for: key, metrics: m)
            let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

            switch mode {
            case .rgb(let colors, let baseline, let selected):
                let c = PerKeyRGBTable.color(in: colors, matrixIndex: key.matrixIndex)
                let orig = PerKeyRGBTable.color(in: baseline, matrixIndex: key.matrixIndex)
                let isSelected = selected.contains(key.matrixIndex)
                let isChanged = c != orig

                NSColor(keyRGB: c).setFill()
                path.fill()

                let strokeColor: NSColor = isSelected ? .controlAccentColor : (isChanged ? .systemOrange : NSColor.labelColor.withAlphaComponent(0.24))
                strokeColor.setStroke()
                path.lineWidth = isSelected ? 2.5 : (isChanged ? 1.6 : 0.8)
                path.stroke()

                let textColor: NSColor = c.relativeLuminance > 140 ? .black : .white
                let fitSize = fittingFontSize(for: key.name, maxWidth: rect.width - 3, base: baseFontSize)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: fitSize, weight: .medium),
                    .foregroundColor: textColor,
                    .paragraphStyle: paragraph,
                ]
                drawCenteredText(key.name, in: rect.insetBy(dx: 1.5, dy: 0), attributes: attrs)

            case .keymap(let matrix, let baseline, let protected, let selected):
                let binding = KeymapTable.binding(in: matrix, matrixIndex: key.matrixIndex)
                let orig = KeymapTable.binding(in: baseline, matrixIndex: key.matrixIndex)
                let isProtected = protected[key.matrixIndex] != nil
                let isSelected = selected == key.matrixIndex
                let isChanged = binding != orig
                let desc = F75Layout.describe(binding)

                let fillColor: NSColor
                let strokeColor: NSColor
                if isSelected {
                    fillColor = NSColor.controlAccentColor.withAlphaComponent(0.24)
                    strokeColor = .controlAccentColor
                } else if isProtected {
                    fillColor = NSColor.systemOrange.withAlphaComponent(0.14)
                    strokeColor = NSColor.systemOrange.withAlphaComponent(0.75)
                } else if isChanged {
                    fillColor = NSColor.systemBlue.withAlphaComponent(0.18)
                    strokeColor = .systemBlue
                } else {
                    fillColor = .textBackgroundColor
                    strokeColor = NSColor.labelColor.withAlphaComponent(0.18)
                }

                fillColor.setFill()
                path.fill()
                strokeColor.setStroke()
                path.lineWidth = isSelected ? 2.0 : 1.0
                path.stroke()

                let fitSize = fittingFontSize(for: desc.short, maxWidth: rect.width - 3, base: baseFontSize)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: fitSize, weight: isSelected ? .semibold : .medium),
                    .foregroundColor: NSColor.labelColor,
                    .paragraphStyle: paragraph,
                ]
                drawCenteredText(desc.short, in: rect.insetBy(dx: 1.5, dy: 0), attributes: attrs)

                if isProtected, let lockImage {
                    let s = max(8, 9.5 * m.scale)
                    lockImage.draw(in: NSRect(x: rect.maxX - s - 2, y: rect.minY + 2, width: s, height: s))
                }
            }
        }
    }

    private func fittingFontSize(for text: String, maxWidth: CGFloat, base: CGFloat) -> CGFloat {
        var size = base
        while size > 6.5 {
            let w = (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: .medium)]).width
            if w <= maxWidth { break }
            size -= 0.5
        }
        return size
    }

    private func drawCenteredText(_ text: String, in rect: NSRect, attributes: [NSAttributedString.Key: Any]) {
        let attr = NSAttributedString(string: text, attributes: attributes)
        let size = attr.size()
        let drawRect = NSRect(
            x: rect.minX,
            y: rect.midY - size.height / 2,
            width: rect.width,
            height: size.height
        )
        attr.draw(in: drawRect)
    }

    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        guard let key = hitTestKey(at: pt) else { return }
        switch mode {
        case .rgb(_, _, let selected):
            let selectOn = !selected.contains(key.matrixIndex)
            dragSelecting = selectOn
            lastDraggedKey = key.matrixIndex
            onToggleRGBKey?(key.matrixIndex, selectOn)
        case .keymap:
            onSelectKeymapKey?(key.matrixIndex)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard case .rgb = mode, let selectOn = dragSelecting else { return }
        let pt = convert(event.locationInWindow, from: nil)
        guard let key = hitTestKey(at: pt), key.matrixIndex != lastDraggedKey else { return }
        lastDraggedKey = key.matrixIndex
        onToggleRGBKey?(key.matrixIndex, selectOn)
    }

    override func mouseUp(with event: NSEvent) {
        dragSelecting = nil
        lastDraggedKey = nil
    }
}
