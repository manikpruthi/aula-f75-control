import AppKit
import AulaF75Core

@MainActor
final class PerKeyRGBTabView: NSView, TabRefreshable {
    private let model: AppController
    private let canvas = KeyboardCanvasView()
    private let colorWell = NSColorWell()
    private let hexLabel = makeLabel("", size: 11.5, color: .secondaryLabelColor, monospaced: true)
    private let endColorWell = NSColorWell()
    private let paintSelectedButton = NSButton(title: "Paint Selected (0)", target: nil, action: nil)
    private let clearButton = NSButton(title: "Clear", target: nil, action: nil)
    private let swatchStack = NSStackView()
    private let contentStack = NSStackView()
    private let emptyLabel = makeWrappingLabel("Connect via USB-C cable or 2.4 GHz dongle to customize individual key colors.", size: 13, color: .secondaryLabelColor)

    private let quickSwatches: [KeyRGB] = [
        KeyRGB(r: 255, g: 59, b: 48),
        KeyRGB(r: 255, g: 149, b: 0),
        KeyRGB(r: 255, g: 204, b: 0),
        KeyRGB(r: 52, g: 199, b: 89),
        KeyRGB(r: 0, g: 199, b: 255),
        KeyRGB(r: 0, g: 122, b: 255),
        KeyRGB(r: 175, g: 82, b: 222),
        KeyRGB(r: 255, g: 45, b: 85),
        KeyRGB(r: 255, g: 255, b: 255),
        KeyRGB(r: 0, g: 0, b: 0),
    ]

    init(model: AppController) {
        self.model = model
        super.init(frame: .zero)

        let intro = makeWrappingLabel("Click or drag across keys to select them, then paint a color or apply a preset. Saving switches the active effect to Custom Per-Key (#32).", size: 12.5)

        canvas.onToggleRGBKey = { [weak self] idx, selectOn in
            guard let self else { return }
            if selectOn { self.model.selectedRGBKeys.insert(idx) } else { self.model.selectedRGBKeys.remove(idx) }
            self.refreshFromModel()
        }

        let controlsCard = CardView(cornerRadius: 12)
        colorWell.target = self
        colorWell.action = #selector(colorChanged(_:))
        colorWell.translatesAutoresizingMaskIntoConstraints = false
        colorWell.widthAnchor.constraint(equalToConstant: 42).isActive = true
        colorWell.heightAnchor.constraint(equalToConstant: 24).isActive = true

        swatchStack.orientation = .horizontal
        swatchStack.alignment = .centerY
        swatchStack.spacing = 6

        let topRow = NSStackView(views: [makeLabel("Color", size: 12.5, weight: .medium), colorWell, hexLabel, HairlineView(.vertical), swatchStack])
        topRow.orientation = .horizontal
        topRow.alignment = .centerY
        topRow.spacing = 10

        paintSelectedButton.target = self
        paintSelectedButton.action = #selector(paintSelectedClicked)
        paintSelectedButton.bezelColor = .controlAccentColor

        let paintAllBtn = NSButton(title: "Paint All", target: self, action: #selector(paintAllClicked))
        let selectAllBtn = NSButton(title: "Select All", target: self, action: #selector(selectAllClicked))
        clearButton.target = self
        clearButton.action = #selector(clearClicked)
        let rainbowBtn = NSButton(title: "Rainbow", target: self, action: #selector(rainbowClicked))

        endColorWell.target = self
        endColorWell.action = #selector(endColorChanged(_:))
        endColorWell.translatesAutoresizingMaskIntoConstraints = false
        endColorWell.widthAnchor.constraint(equalToConstant: 38).isActive = true
        endColorWell.heightAnchor.constraint(equalToConstant: 24).isActive = true
        let gradientBtn = NSButton(title: "Gradient", target: self, action: #selector(gradientClicked))

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let btnRow = NSStackView(views: [paintSelectedButton, paintAllBtn, selectAllBtn, clearButton, spacer, rainbowBtn, endColorWell, gradientBtn])
        btnRow.orientation = .horizontal
        btnRow.alignment = .centerY
        btnRow.spacing = 8

        let controlsInner = NSStackView(views: [topRow, btnRow])
        controlsInner.orientation = .vertical
        controlsInner.alignment = .leading
        controlsInner.spacing = 12
        controlsInner.translatesAutoresizingMaskIntoConstraints = false
        controlsCard.addSubview(controlsInner)
        btnRow.widthAnchor.constraint(equalTo: controlsInner.widthAnchor).isActive = true
        NSLayoutConstraint.activate([
            controlsInner.topAnchor.constraint(equalTo: controlsCard.topAnchor, constant: 14),
            controlsInner.bottomAnchor.constraint(equalTo: controlsCard.bottomAnchor, constant: -14),
            controlsInner.leadingAnchor.constraint(equalTo: controlsCard.leadingAnchor, constant: 14),
            controlsInner.trailingAnchor.constraint(equalTo: controlsCard.trailingAnchor, constant: -14),
            topRow.heightAnchor.constraint(equalToConstant: 26),
        ])

        contentStack.orientation = .vertical
        contentStack.alignment = .leading
        contentStack.spacing = 14
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.addArrangedSubview(intro)
        contentStack.addArrangedSubview(canvas)
        contentStack.addArrangedSubview(controlsCard)

        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(contentStack)
        addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: topAnchor, constant: 20),
            contentStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            contentStack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -20),
            canvas.widthAnchor.constraint(equalTo: contentStack.widthAnchor),
            canvas.heightAnchor.constraint(equalToConstant: 315),
            controlsCard.widthAnchor.constraint(equalTo: contentStack.widthAnchor),
            emptyLabel.topAnchor.constraint(equalTo: topAnchor, constant: 28),
            emptyLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 24),
            emptyLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -24),
        ])

        refreshFromModel()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func refreshFromModel() {
        guard let staged = model.stagedSnapshot, let live = model.liveSnapshot else {
            contentStack.isHidden = true
            emptyLabel.isHidden = false
            return
        }
        contentStack.isHidden = false
        emptyLabel.isHidden = true

        canvas.mode = .rgb(colors: staged.perKeyRGB, baseline: live.perKeyRGB, selected: model.selectedRGBKeys)
        colorWell.color = NSColor(keyRGB: model.paintColor)
        hexLabel.stringValue = model.paintColor.hexString
        endColorWell.color = NSColor(keyRGB: model.gradientEndColor)

        paintSelectedButton.title = "Paint Selected (\(model.selectedRGBKeys.count))"
        let hasSel = !model.selectedRGBKeys.isEmpty
        paintSelectedButton.isEnabled = hasSel
        paintSelectedButton.bezelColor = hasSel ? .controlAccentColor : nil
        clearButton.isEnabled = hasSel

        for v in swatchStack.arrangedSubviews {
            swatchStack.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        for swColor in quickSwatches {
            let sw = SwatchButton(color: swColor, size: 22, selected: model.paintColor == swColor) { [weak self] in
                self?.model.paintColor = swColor
                self?.refreshFromModel()
            }
            sw.toolTip = swColor.hexString
            swatchStack.addArrangedSubview(sw)
        }
    }

    @objc private func colorChanged(_ sender: NSColorWell) {
        model.paintColor = sender.color.toKeyRGB()
        refreshFromModel()
    }

    @objc private func endColorChanged(_ sender: NSColorWell) {
        model.gradientEndColor = sender.color.toKeyRGB()
    }

    @objc private func paintSelectedClicked() {
        model.paintKeys(model.selectedRGBKeys, color: model.paintColor)
    }

    @objc private func paintAllClicked() {
        model.paintKeys(F75Layout.keys.map(\.matrixIndex), color: model.paintColor)
    }

    @objc private func selectAllClicked() {
        model.selectedRGBKeys = Set(F75Layout.keys.map(\.matrixIndex))
        refreshFromModel()
    }

    @objc private func clearClicked() {
        model.selectedRGBKeys.removeAll()
        refreshFromModel()
    }

    @objc private func rainbowClicked() {
        model.applyRainbowPreset()
    }

    @objc private func gradientClicked() {
        model.applyGradientPreset()
    }
}
