import AppKit
import AulaF75Core

@MainActor
final class KeyRemapTabView: NSView, TabRefreshable {
    private let model: AppController
    private let layerSeg = NSSegmentedControl(labels: KeyLayer.allCases.map(\.title), trackingMode: .selectOne, target: nil, action: nil)
    private let canvas = KeyboardCanvasView()
    private let editorCard = CardView(cornerRadius: 12)
    private let editorStack = NSStackView()
    private let contentStack = NSStackView()
    private let emptyLabel = makeWrappingLabel("Connect via USB-C cable or 2.4 GHz dongle to inspect and remap the Base and Fn layers safely.", size: 13, color: .secondaryLabelColor)

    private enum Category: Int, CaseIterable {
        case key, media, mouse, special, disabled
        var title: String {
            switch self {
            case .key: return "Key / Combo"
            case .media: return "Media"
            case .mouse: return "Mouse"
            case .special: return "Special / Lighting"
            case .disabled: return "Disabled"
            }
        }
    }

    private var category: Category = .key
    private var selectedHIDUsage: UInt8 = 0x04
    private var selectedModifiers: UInt8 = 0
    private var selectedPresetIndex = 0
    private let sortedHIDKeys = F75Layout.hidKeyNames.sorted { $0.value < $1.value }

    init(model: AppController) {
        self.model = model
        super.init(frame: .zero)

        layerSeg.target = self
        layerSeg.action = #selector(layerChanged(_:))
        let lockIcon = NSImageView(image: makeSymbolImage("lock.fill", size: 11, color: .systemOrange) ?? NSImage())
        let lockText = makeLabel("Locked keys (Fn, Esc, Fn+Esc) cannot be overwritten", size: 11.5, color: .systemOrange)
        let resetLayerBtn = NSButton(title: "Reset Layer", target: self, action: #selector(resetLayerClicked))
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let topRow = NSStackView(views: [makeLabel("Layer", size: 12.5, weight: .medium), layerSeg, spacer, lockIcon, lockText, resetLayerBtn])
        topRow.orientation = .horizontal
        topRow.alignment = .centerY
        topRow.spacing = 10

        canvas.onSelectKeymapKey = { [weak self] idx in
            guard let self, let staged = self.model.stagedSnapshot else { return }
            self.model.selectedMatrixIndex = idx
            let matrix = self.model.activeLayer == .base ? staged.matrixBase : staged.matrixFn
            self.syncEditor(from: KeymapTable.binding(in: matrix, matrixIndex: idx))
            self.refreshFromModel()
        }

        editorStack.orientation = .vertical
        editorStack.alignment = .leading
        editorStack.spacing = 10
        editorStack.translatesAutoresizingMaskIntoConstraints = false
        editorCard.addSubview(editorStack)
        NSLayoutConstraint.activate([
            editorStack.topAnchor.constraint(equalTo: editorCard.topAnchor, constant: 14),
            editorStack.bottomAnchor.constraint(equalTo: editorCard.bottomAnchor, constant: -14),
            editorStack.leadingAnchor.constraint(equalTo: editorCard.leadingAnchor, constant: 14),
            editorStack.trailingAnchor.constraint(equalTo: editorCard.trailingAnchor, constant: -14),
        ])

        contentStack.orientation = .vertical
        contentStack.alignment = .leading
        contentStack.spacing = 14
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.addArrangedSubview(topRow)
        contentStack.addArrangedSubview(canvas)
        contentStack.addArrangedSubview(editorCard)

        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(contentStack)
        addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: topAnchor, constant: 20),
            contentStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            contentStack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -20),
            topRow.widthAnchor.constraint(equalTo: contentStack.widthAnchor),
            canvas.widthAnchor.constraint(equalTo: contentStack.widthAnchor),
            canvas.heightAnchor.constraint(equalToConstant: 315),
            editorCard.widthAnchor.constraint(equalTo: contentStack.widthAnchor),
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

        layerSeg.selectedSegment = model.activeLayer.rawValue
        let stagedMatrix = model.activeLayer == .base ? staged.matrixBase : staged.matrixFn
        let liveMatrix = model.activeLayer == .base ? live.matrixBase : live.matrixFn
        let protected = model.protectedIndicesForActiveLayer

        canvas.mode = .keymap(matrix: stagedMatrix, baseline: liveMatrix, protected: protected, selected: model.selectedMatrixIndex)

        for v in editorStack.arrangedSubviews {
            editorStack.removeArrangedSubview(v)
            v.removeFromSuperview()
        }

        guard let idx = model.selectedMatrixIndex, let def = F75Layout.byMatrixIndex[idx] else {
            let icon = NSImageView(image: makeSymbolImage("hand.tap", size: 14, color: .secondaryLabelColor) ?? NSImage())
            let lbl = makeLabel("Click any key on the keyboard above to inspect or remap it.", size: 12.5, color: .secondaryLabelColor)
            let row = NSStackView(views: [icon, lbl])
            row.spacing = 8
            editorStack.addArrangedSubview(row)
            return
        }

        let current = KeymapTable.binding(in: stagedMatrix, matrixIndex: idx)
        let orig = KeymapTable.binding(in: liveMatrix, matrixIndex: idx)
        let titleLbl = makeLabel("\(def.name) — \(model.activeLayer.title)", size: 13.5, weight: .semibold)
        let metaLbl = makeLabel("Current: \(F75Layout.describe(current).long)  [\(current.hexString)] · Matrix #\(idx)", size: 11.5, color: .secondaryLabelColor, monospaced: true)
        let headerText = NSStackView(views: [titleLbl, metaLbl])
        headerText.orientation = .vertical
        headerText.alignment = .leading
        headerText.spacing = 2
        let hSpacer = NSView()
        let headerRow = NSStackView(views: [headerText, hSpacer])
        if current != orig {
            headerRow.addArrangedSubview(NSButton(title: "Revert Key", target: self, action: #selector(revertKeyClicked)))
        }
        editorStack.addArrangedSubview(headerRow)
        headerRow.widthAnchor.constraint(equalTo: editorStack.widthAnchor).isActive = true

        if let reason = protected[idx] {
            let lockCard = CardView(
                fillColor: NSColor.systemOrange.withAlphaComponent(0.12),
                borderColor: NSColor.systemOrange.withAlphaComponent(0.28),
                cornerRadius: 8
            )
            let lockIcon = NSImageView(image: makeSymbolImage("lock.shield.fill", size: 15, color: .systemOrange) ?? NSImage())
            let lockMsg = makeWrappingLabel(reason, size: 12.5, color: .labelColor)
            let row = NSStackView(views: [lockIcon, lockMsg])
            row.spacing = 8
            row.translatesAutoresizingMaskIntoConstraints = false
            lockCard.addSubview(row)
            NSLayoutConstraint.activate([
                row.topAnchor.constraint(equalTo: lockCard.topAnchor, constant: 10),
                row.bottomAnchor.constraint(equalTo: lockCard.bottomAnchor, constant: -10),
                row.leadingAnchor.constraint(equalTo: lockCard.leadingAnchor, constant: 12),
                row.trailingAnchor.constraint(equalTo: lockCard.trailingAnchor, constant: -12),
            ])
            editorStack.addArrangedSubview(lockCard)
            lockCard.widthAnchor.constraint(equalTo: editorStack.widthAnchor).isActive = true
            return
        }

        let sep = HairlineView(.horizontal)
        editorStack.addArrangedSubview(sep)
        sep.widthAnchor.constraint(equalTo: editorStack.widthAnchor).isActive = true

        let catPopup = NSPopUpButton()
        catPopup.addItems(withTitles: Category.allCases.map(\.title))
        catPopup.selectItem(at: category.rawValue)
        catPopup.target = self
        catPopup.action = #selector(categoryChanged(_:))

        let controlRow = NSStackView(views: [makeLabel("Type", size: 12), catPopup])
        controlRow.orientation = .horizontal
        controlRow.alignment = .centerY
        controlRow.spacing = 10

        if category == .key {
            let keyPopup = NSPopUpButton()
            keyPopup.addItem(withTitle: "None (modifier only)")
            for (_, label) in sortedHIDKeys { keyPopup.addItem(withTitle: label) }
            if selectedHIDUsage == 0 {
                keyPopup.selectItem(at: 0)
            } else if let pos = sortedHIDKeys.firstIndex(where: { $0.key == selectedHIDUsage }) {
                keyPopup.selectItem(at: pos + 1)
            }
            keyPopup.target = self
            keyPopup.action = #selector(hidKeyChanged(_:))
            controlRow.addArrangedSubview(makeLabel("Key", size: 12))
            controlRow.addArrangedSubview(keyPopup)
        } else if let list = currentPresetList() {
            let presetPopup = NSPopUpButton()
            presetPopup.addItems(withTitles: list.map(\.label))
            presetPopup.selectItem(at: min(selectedPresetIndex, max(0, list.count - 1)))
            presetPopup.target = self
            presetPopup.action = #selector(presetChanged(_:))
            controlRow.addArrangedSubview(makeLabel("Action", size: 12))
            controlRow.addArrangedSubview(presetPopup)
        }

        controlRow.addArrangedSubview(NSView())
        let stageBtn = NSButton(title: "Stage Remap", target: self, action: #selector(stageRemapClicked))
        stageBtn.bezelColor = .controlAccentColor
        controlRow.addArrangedSubview(stageBtn)
        editorStack.addArrangedSubview(controlRow)
        controlRow.widthAnchor.constraint(equalTo: editorStack.widthAnchor).isActive = true

        if category == .key {
            let modRow = NSStackView(views: [makeLabel("Modifiers:", size: 11.5, color: .secondaryLabelColor)])
            modRow.orientation = .horizontal
            modRow.spacing = 10
            for mod in F75Layout.modifiers.prefix(4) {
                let cb = NSButton(checkboxWithTitle: mod.shortLabel, target: self, action: #selector(modifierToggled(_:)))
                cb.tag = Int(mod.bit)
                cb.state = (selectedModifiers & mod.bit) != 0 ? .on : .off
                modRow.addArrangedSubview(cb)
            }
            editorStack.addArrangedSubview(modRow)
        }
    }

    private func currentPresetList() -> [F75Layout.PresetBinding]? {
        switch category {
        case .media: return F75Layout.mediaPresets
        case .mouse: return F75Layout.mousePresets
        case .special: return F75Layout.specialPresets
        case .key, .disabled: return nil
        }
    }

    private func buildBinding() -> KeyBinding {
        switch category {
        case .disabled: return .disabled
        case .key: return KeyBinding(0x00, selectedModifiers, 0x00, selectedHIDUsage)
        case .media, .mouse, .special:
            if let list = currentPresetList(), list.indices.contains(selectedPresetIndex) {
                return list[selectedPresetIndex].binding
            }
            return .disabled
        }
    }

    private func syncEditor(from binding: KeyBinding) {
        if binding.isDisabled {
            category = .disabled
        } else if binding.b0 == 0x00 {
            category = .key
            selectedModifiers = binding.b1
            selectedHIDUsage = binding.b3
        } else if binding.b0 == 0x02, let i = F75Layout.mediaPresets.firstIndex(where: { $0.binding == binding }) {
            category = .media; selectedPresetIndex = i
        } else if binding.b0 == 0x01, let i = F75Layout.mousePresets.firstIndex(where: { $0.binding == binding }) {
            category = .mouse; selectedPresetIndex = i
        } else if (binding.b0 == 0x07 || binding.b0 == 0x08), let i = F75Layout.specialPresets.firstIndex(where: { $0.binding == binding }) {
            category = .special; selectedPresetIndex = i
        }
    }

    @objc private func layerChanged(_ sender: NSSegmentedControl) {
        guard let next = KeyLayer(rawValue: sender.selectedSegment) else { return }
        model.activeLayer = next
        model.selectedMatrixIndex = nil
        refreshFromModel()
    }

    @objc private func categoryChanged(_ sender: NSPopUpButton) {
        category = Category(rawValue: sender.indexOfSelectedItem) ?? .key
        selectedPresetIndex = 0
        refreshFromModel()
    }

    @objc private func hidKeyChanged(_ sender: NSPopUpButton) {
        let idx = sender.indexOfSelectedItem
        selectedHIDUsage = idx == 0 ? 0 : sortedHIDKeys[idx - 1].key
    }

    @objc private func presetChanged(_ sender: NSPopUpButton) {
        selectedPresetIndex = sender.indexOfSelectedItem
    }

    @objc private func modifierToggled(_ sender: NSButton) {
        let bit = UInt8(sender.tag)
        if sender.state == .on { selectedModifiers |= bit } else { selectedModifiers &= ~bit }
    }

    @objc private func stageRemapClicked() {
        guard let idx = model.selectedMatrixIndex else { return }
        model.setKeyBinding(buildBinding(), at: idx, layer: model.activeLayer)
    }

    @objc private func revertKeyClicked() {
        guard let idx = model.selectedMatrixIndex else { return }
        model.resetKeyToLive(idx, layer: model.activeLayer)
    }

    @objc private func resetLayerClicked() {
        model.resetLayerToLive(model.activeLayer)
    }
}
