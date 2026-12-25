import AppKit
import AulaF75Core

@MainActor
final class LightingTabView: NSView, TabRefreshable {
    private let model: AppController
    private let stack = NSStackView()
    private var activeEffectID: UInt8 = 6

    init(model: AppController) {
        self.model = model
        super.init(frame: .zero)
        let doc = FlippedView()
        doc.translatesAutoresizingMaskIntoConstraints = false

        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        doc.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: doc.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: doc.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: doc.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: doc.bottomAnchor, constant: -20),
        ])

        let scroll = makeScrollContainer(documentView: doc)
        addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])

        refreshFromModel()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func refreshFromModel() {
        for v in stack.arrangedSubviews {
            stack.removeArrangedSubview(v)
            v.removeFromSuperview()
        }

        guard let led = model.currentLedConfig, let staged = model.stagedSnapshot else {
            let empty = makeWrappingLabel("Connect via USB-C cable or 2.4 GHz dongle to read and edit firmware lighting effects.", size: 13, color: .secondaryLabelColor)
            stack.addArrangedSubview(empty)
            return
        }

        let activeID: UInt8 = led.effectID == 21 ? 32 : led.effectID
        activeEffectID = activeID
        let activeEffect = LightingEffect.effect(for: activeID) ?? LightingEffect.allEffects[0]
        let slot = led.slot(forEffect: activeID)

        stack.addArrangedSubview(makeLabel("Built-In Firmware Effects", size: 13, weight: .semibold))

        // 5-column responsive grid
        let cols = 5
        let grid = NSStackView()
        grid.orientation = .vertical
        grid.alignment = .leading
        grid.spacing = 8
        grid.translatesAutoresizingMaskIntoConstraints = false

        let effects = LightingEffect.allEffects
        for rowStart in stride(from: 0, to: effects.count, by: cols) {
            let row = NSStackView()
            row.orientation = .horizontal
            row.distribution = .fillEqually
            row.spacing = 8
            for col in 0..<cols {
                let idx = rowStart + col
                if idx < effects.count {
                    let eff = effects[idx]
                    row.addArrangedSubview(EffectTileView(effect: eff, isSelected: eff.hwID == activeID) { [weak self] in
                        self?.model.updateLed { $0.effectID = eff.hwID }
                    })
                } else {
                    let spacer = NSView()
                    spacer.translatesAutoresizingMaskIntoConstraints = false
                    row.addArrangedSubview(spacer)
                }
            }
            grid.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: grid.widthAnchor).isActive = true
        }
        stack.addArrangedSubview(grid)
        grid.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

        if !activeEffect.isOff && !activeEffect.isCustomPerKey {
            stack.addArrangedSubview(makeLabel("\(activeEffect.name) Settings", size: 12.5, weight: .semibold, color: .secondaryLabelColor))
            let card = buildEffectSettingsCard(effect: activeEffect, slot: slot, paletteBlock: staged.paletteBlock)
            stack.addArrangedSubview(card)
            card.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        } else if activeEffect.isCustomPerKey {
            let card = CardView(
                fillColor: NSColor.controlAccentColor.withAlphaComponent(0.10),
                borderColor: NSColor.controlAccentColor.withAlphaComponent(0.25),
                cornerRadius: 10
            )
            let lbl = makeLabel("Using your custom per-key RGB map. Edit individual key colors in Per-Key RGB.", size: 12.5)
            let btn = NSButton(title: "Open Per-Key RGB", target: self, action: #selector(openPerKeyClicked))
            btn.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(lbl)
            card.addSubview(btn)
            NSLayoutConstraint.activate([
                lbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
                lbl.centerYAnchor.constraint(equalTo: card.centerYAnchor),
                btn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
                btn.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
                btn.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),
            ])
            stack.addArrangedSubview(card)
            card.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
    }

    private func buildEffectSettingsCard(effect: LightingEffect, slot: EffectSlot, paletteBlock: [UInt8]) -> NSView {
        let card = CardView(cornerRadius: 10)
        let rows = NSStackView()
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = 0
        rows.translatesAutoresizingMaskIntoConstraints = false

        // Brightness slider
        let brightSlider = NSSlider(value: Double(slot.brightness), minValue: 0, maxValue: 9, target: self, action: #selector(brightnessChanged(_:)))
        brightSlider.numberOfTickMarks = 10
        brightSlider.allowsTickMarkValuesOnly = true
        brightSlider.isContinuous = false
        let brightVal = makeLabel("\(slot.brightness)/9", size: 12, color: .secondaryLabelColor, monospaced: true)
        brightVal.widthAnchor.constraint(equalToConstant: 36).isActive = true
        let brightRow = makeSliderRow(title: "Brightness", slider: brightSlider, valueLabel: brightVal)
        rows.addArrangedSubview(brightRow)
        brightRow.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true

        if effect.supportsSpeed {
            let sep = HairlineView(.horizontal)
            rows.addArrangedSubview(sep)
            sep.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true

            let speedSlider = NSSlider(value: Double(slot.speed), minValue: 0, maxValue: 4, target: self, action: #selector(speedChanged(_:)))
            speedSlider.numberOfTickMarks = 5
            speedSlider.allowsTickMarkValuesOnly = true
            speedSlider.isContinuous = false
            let speedVal = makeLabel("\(slot.speed)/4", size: 12, color: .secondaryLabelColor, monospaced: true)
            speedVal.widthAnchor.constraint(equalToConstant: 36).isActive = true
            let speedRow = makeSliderRow(title: "Speed", slider: speedSlider, valueLabel: speedVal)
            rows.addArrangedSubview(speedRow)
            speedRow.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true
        }

        if effect.supportsColor {
            let sep = HairlineView(.horizontal)
            rows.addArrangedSubview(sep)
            sep.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true

            let paletteRow = NSView()
            paletteRow.translatesAutoresizingMaskIntoConstraints = false
            let titleLbl = makeLabel("Effect Palette", size: 13)
            let swatchStack = NSStackView()
            swatchStack.orientation = .horizontal
            swatchStack.alignment = .centerY
            swatchStack.spacing = 8
            swatchStack.translatesAutoresizingMaskIntoConstraints = false

            for idx in 0..<7 {
                let c = PaletteTable.color(in: paletteBlock, effect: effect.hwID, colorIndex: idx)
                let sw = SwatchButton(color: c, size: 24, selected: slot.colorIndex == UInt8(idx)) { [weak self] in
                    self?.model.updateLed { cfg in
                        var s = cfg.slot(forEffect: effect.hwID)
                        s.colorIndex = UInt8(idx)
                        cfg.setSlot(s, forEffect: effect.hwID)
                    }
                }
                sw.toolTip = "Palette swatch \(idx + 1) (\(c.hexString))"
                swatchStack.addArrangedSubview(sw)
            }

            if effect.supportsMulticolor {
                let multiBtn = NSButton(title: "Multi", target: self, action: #selector(multiClicked))
                multiBtn.bezelStyle = .rounded
                multiBtn.state = slot.colorIndex == 7 ? .on : .off
                if slot.colorIndex == 7 { multiBtn.bezelColor = .controlAccentColor }
                swatchStack.addArrangedSubview(multiBtn)
            }

            if slot.colorIndex < 7 {
                let well = NSColorWell()
                well.color = NSColor(keyRGB: PaletteTable.color(in: paletteBlock, effect: effect.hwID, colorIndex: Int(slot.colorIndex)))
                well.target = self
                well.action = #selector(paletteColorChanged(_:))
                well.translatesAutoresizingMaskIntoConstraints = false
                well.widthAnchor.constraint(equalToConstant: 36).isActive = true
                well.heightAnchor.constraint(equalToConstant: 24).isActive = true
                swatchStack.addArrangedSubview(well)
            }

            paletteRow.addSubview(titleLbl)
            paletteRow.addSubview(swatchStack)
            NSLayoutConstraint.activate([
                paletteRow.heightAnchor.constraint(equalToConstant: 48),
                titleLbl.leadingAnchor.constraint(equalTo: paletteRow.leadingAnchor, constant: 16),
                titleLbl.centerYAnchor.constraint(equalTo: paletteRow.centerYAnchor),
                swatchStack.trailingAnchor.constraint(equalTo: paletteRow.trailingAnchor, constant: -16),
                swatchStack.centerYAnchor.constraint(equalTo: paletteRow.centerYAnchor),
            ])
            rows.addArrangedSubview(paletteRow)
            paletteRow.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true
        }

        card.addSubview(rows)
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: card.topAnchor),
            rows.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            rows.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            rows.trailingAnchor.constraint(equalTo: card.trailingAnchor),
        ])
        return card
    }

    private func makeSliderRow(title: String, slider: NSSlider, valueLabel: NSTextField) -> NSView {
        let row = NSView()
        row.translatesAutoresizingMaskIntoConstraints = false
        let lbl = makeLabel(title, size: 13)
        slider.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(lbl)
        row.addSubview(slider)
        row.addSubview(valueLabel)
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 46),
            lbl.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            lbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            lbl.widthAnchor.constraint(equalToConstant: 90),
            slider.leadingAnchor.constraint(equalTo: lbl.trailingAnchor, constant: 12),
            slider.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            valueLabel.leadingAnchor.constraint(equalTo: slider.trailingAnchor, constant: 12),
            valueLabel.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
            valueLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ])
        return row
    }

    @objc private func brightnessChanged(_ sender: NSSlider) {
        let id = activeEffectID
        let val = UInt8(sender.doubleValue.rounded())
        model.updateLed { cfg in
            var s = cfg.slot(forEffect: id)
            s.brightness = val
            cfg.setSlot(s, forEffect: id)
        }
    }

    @objc private func speedChanged(_ sender: NSSlider) {
        let id = activeEffectID
        let val = UInt8(sender.doubleValue.rounded())
        model.updateLed { cfg in
            var s = cfg.slot(forEffect: id)
            s.speed = val
            cfg.setSlot(s, forEffect: id)
        }
    }

    @objc private func multiClicked() {
        let id = activeEffectID
        model.updateLed { cfg in
            var s = cfg.slot(forEffect: id)
            s.colorIndex = 7
            cfg.setSlot(s, forEffect: id)
        }
    }

    @objc private func paletteColorChanged(_ sender: NSColorWell) {
        guard let led = model.currentLedConfig else { return }
        let slot = led.slot(forEffect: activeEffectID)
        guard slot.colorIndex < 7 else { return }
        model.setPaletteColor(sender.color.toKeyRGB(), effect: activeEffectID, colorIndex: Int(slot.colorIndex))
    }

    @objc private func openPerKeyClicked() {
        model.selectTab(.perKey)
    }
}

@MainActor
private final class EffectTileView: NSView {
    private let effect: LightingEffect
    private let isSelected: Bool
    private let onClick: () -> Void

    init(effect: LightingEffect, isSelected: Bool, onClick: @escaping () -> Void) {
        self.effect = effect
        self.isSelected = isSelected
        self.onClick = onClick
        super.init(frame: .zero)
        wantsLayer = true
        translatesAutoresizingMaskIntoConstraints = false

        let icon = NSImageView(image: makeSymbolImage(effect.symbolName, size: 13, color: isSelected ? .controlAccentColor : .secondaryLabelColor) ?? NSImage())
        icon.translatesAutoresizingMaskIntoConstraints = false
        let name = makeLabel(effect.name, size: 12, weight: .semibold)
        let desc = makeWrappingLabel(effect.summary, size: 10.5, color: .secondaryLabelColor)
        desc.maximumNumberOfLines = 2

        addSubview(icon)
        addSubview(name)
        addSubview(desc)

        var constraints = [
            heightAnchor.constraint(equalToConstant: 78),
            icon.topAnchor.constraint(equalTo: topAnchor, constant: 9),
            icon.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            name.topAnchor.constraint(equalTo: icon.bottomAnchor, constant: 5),
            name.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            name.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            desc.topAnchor.constraint(equalTo: name.bottomAnchor, constant: 2),
            desc.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            desc.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
        ]

        if isSelected {
            let check = NSImageView(image: makeSymbolImage("checkmark.circle.fill", size: 12, color: .controlAccentColor) ?? NSImage())
            check.translatesAutoresizingMaskIntoConstraints = false
            addSubview(check)
            constraints += [
                check.topAnchor.constraint(equalTo: topAnchor, constant: 9),
                check.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -9),
            ]
        }

        NSLayoutConstraint.activate(constraints)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        guard let layer else { return }
        layer.cornerRadius = 9
        layer.backgroundColor = (isSelected ? NSColor.controlAccentColor.withAlphaComponent(0.14) : NSColor.controlBackgroundColor).cgColor
        layer.borderColor = (isSelected ? NSColor.controlAccentColor : NSColor.labelColor.withAlphaComponent(0.10)).cgColor
        layer.borderWidth = isSelected ? 1.5 : 1
    }

    override func mouseDown(with event: NSEvent) {
        onClick()
    }
}

@MainActor
final class SwatchButton: NSView {
    private let swatchColor: KeyRGB
    private let isSelected: Bool
    private let onClick: () -> Void

    init(color: KeyRGB, size: CGFloat, selected: Bool, onClick: @escaping () -> Void) {
        self.swatchColor = color
        self.isSelected = selected
        self.onClick = onClick
        super.init(frame: .zero)
        wantsLayer = true
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: size).isActive = true
        heightAnchor.constraint(equalToConstant: size).isActive = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        guard let layer else { return }
        layer.cornerRadius = bounds.height / 2
        layer.backgroundColor = NSColor(keyRGB: swatchColor).cgColor
        layer.borderColor = (isSelected ? NSColor.controlAccentColor : NSColor.labelColor.withAlphaComponent(0.26)).cgColor
        layer.borderWidth = isSelected ? 2.5 : 1
    }

    override func mouseDown(with event: NSEvent) {
        onClick()
    }
}
