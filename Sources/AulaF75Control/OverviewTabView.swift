import AppKit
import AulaF75Core

@MainActor
final class OverviewTabView: NSView, TabRefreshable {
    private let model: AppController
    private let stack = NSStackView()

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

        let deviceCard = buildDeviceCard()
        stack.addArrangedSubview(deviceCard)
        deviceCard.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

        if let led = model.currentLedConfig, model.liveSnapshot != nil {
            let prefsHeader = makeLabel("Keyboard Preferences", size: 12.5, weight: .semibold, color: .secondaryLabelColor)
            stack.addArrangedSubview(prefsHeader)
            let prefsCard = buildPrefsCard(led: led)
            stack.addArrangedSubview(prefsCard)
            prefsCard.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

            let powerHeader = makeLabel("Lighting Bar & Power", size: 12.5, weight: .semibold, color: .secondaryLabelColor)
            stack.addArrangedSubview(powerHeader)
            let powerCard = buildPowerCard(led: led)
            stack.addArrangedSubview(powerCard)
            powerCard.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        } else {
            let emptyCard = buildDisconnectedCard()
            stack.addArrangedSubview(emptyCard)
            emptyCard.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }

        let safetyCard = buildSafetyCard()
        stack.addArrangedSubview(safetyCard)
        safetyCard.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
    }

    private func buildDeviceCard() -> NSView {
        let card = CardView(cornerRadius: 12)
        let iconBox = CardView(
            fillColor: NSColor.controlAccentColor.withAlphaComponent(0.14),
            borderColor: .clear,
            cornerRadius: 12
        )
        let iconView = NSImageView()
        iconView.image = makeSymbolImage(model.deviceInfo?.transport.symbolName ?? "keyboard", size: 24, color: .controlAccentColor)
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconBox.addSubview(iconView)
        NSLayoutConstraint.activate([
            iconBox.widthAnchor.constraint(equalToConstant: 54),
            iconBox.heightAnchor.constraint(equalToConstant: 54),
            iconView.centerXAnchor.constraint(equalTo: iconBox.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),
        ])

        let title = makeLabel(model.deviceInfo?.modelName ?? "AULA F75", size: 19, weight: .semibold)
        let titleRow = NSStackView(views: [title])
        titleRow.orientation = .horizontal
        titleRow.alignment = .centerY
        titleRow.spacing = 8
        if let info = model.deviceInfo {
            let tint: NSColor = info.transport.allowsWrites ? .systemGreen : .systemOrange
            titleRow.addArrangedSubview(PillView(text: info.transport.rawValue, tint: tint))
        }

        let infoStack = NSStackView()
        infoStack.orientation = .vertical
        infoStack.alignment = .leading
        infoStack.spacing = 4
        infoStack.addArrangedSubview(titleRow)

        if let info = model.deviceInfo {
            let metaRow = NSStackView()
            metaRow.orientation = .horizontal
            metaRow.alignment = .centerY
            metaRow.spacing = 12
            metaRow.addArrangedSubview(makeLabel("ID \(info.vidPidHex)", size: 11.5, color: .secondaryLabelColor, monospaced: true))
            metaRow.addArrangedSubview(makeLabel(info.isOnline ? "Awake" : "Asleep", size: 11.5, color: info.isOnline ? .systemGreen : .systemOrange))
            if let batt = info.batteryPercent {
                let chargeStr = info.isCharging == true ? " · Charging" : ""
                let battLabel = makeLabel("\(batt)%\(chargeStr)", size: 11.5, weight: .medium, color: batt > 20 ? .labelColor : .systemRed)
                let battIcon = NSImageView(image: makeSymbolImage(info.isCharging == true ? "battery.100percent.bolt" : (batt > 20 ? "battery.75percent" : "battery.25percent"), size: 13, color: batt > 20 ? .systemGreen : .systemRed) ?? NSImage())
                let battRow = NSStackView(views: [battIcon, battLabel])
                battRow.spacing = 4
                metaRow.addArrangedSubview(battRow)
                if let rawHex = info.rawBatteryHex {
                    metaRow.addArrangedSubview(makeLabel("(0x4A: \(rawHex))", size: 10.5, color: .tertiaryLabelColor, monospaced: true))
                }
            }
            infoStack.addArrangedSubview(metaRow)
            if info.batteryPercent != nil {
                infoStack.addArrangedSubview(makeLabel("Firmware estimate — press Fn+B on the keyboard to verify LED gauge.", size: 10.5, color: .tertiaryLabelColor))
            }
        } else {
            infoStack.addArrangedSubview(makeLabel("Connect via USB-C cable or 2.4 GHz dongle to configure settings.", size: 12, color: .secondaryLabelColor))
        }

        let mainRow = NSStackView(views: [iconBox, infoStack])
        mainRow.orientation = .horizontal
        mainRow.alignment = .centerY
        mainRow.spacing = 14
        mainRow.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(mainRow)

        var constraints = [
            mainRow.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            mainRow.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
            mainRow.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
        ]

        if let info = model.deviceInfo, let batt = info.batteryPercent {
            let pct = makeLabel("\(batt)%", size: 18, weight: .semibold, monospaced: true)
            let bar = NSProgressIndicator()
            bar.style = .bar
            bar.isIndeterminate = false
            bar.minValue = 0
            bar.maxValue = 100
            bar.doubleValue = Double(batt)
            bar.translatesAutoresizingMaskIntoConstraints = false
            let battCol = NSStackView(views: [pct, bar])
            battCol.orientation = .vertical
            battCol.alignment = .trailing
            battCol.spacing = 4
            battCol.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(battCol)
            constraints += [
                bar.widthAnchor.constraint(equalToConstant: 96),
                battCol.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),
                battCol.centerYAnchor.constraint(equalTo: card.centerYAnchor),
                mainRow.trailingAnchor.constraint(lessThanOrEqualTo: battCol.leadingAnchor, constant: -12),
            ]
            battCol.toolTip = "Reported by keyboard firmware (0x4A). On the F75 this 4000 mAh gauge can hold at 100% for days; press Fn+B to verify."
        } else {
            constraints.append(mainRow.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16))
        }

        NSLayoutConstraint.activate(constraints)
        return card
    }

    private func buildPrefsCard(led: LedConfig) -> NSView {
        let card = CardView(cornerRadius: 10)
        let osSeg = NSSegmentedControl(labels: OSMode.allCases.map(\.title), trackingMode: .selectOne, target: self, action: #selector(osChanged(_:)))
        osSeg.selectedSegment = OSMode.allCases.firstIndex(of: led.osMode) ?? 0

        let knobPopup = NSPopUpButton()
        knobPopup.addItems(withTitles: KnobMode.allCases.map(\.title))
        knobPopup.selectItem(at: KnobMode.allCases.firstIndex(of: led.knobMode) ?? 0)
        knobPopup.target = self
        knobPopup.action = #selector(knobChanged(_:))

        let winLockSwitch = NSSwitch()
        winLockSwitch.state = led.winLock ? .on : .off
        winLockSwitch.target = self
        winLockSwitch.action = #selector(winLockChanged(_:))

        let rows = [
            makeFormRow("OS Mode", control: osSeg),
            HairlineView(.horizontal),
            makeFormRow("Rotary Knob Mode", control: knobPopup),
            HairlineView(.horizontal),
            makeFormRow("Lock Win / Cmd Key", control: winLockSwitch),
        ]
        layoutFormRows(rows, in: card)
        return card
    }

    private func buildPowerCard(led: LedConfig) -> NSView {
        let card = CardView(cornerRadius: 10)
        let sideSeg = NSSegmentedControl(labels: SideLightMode.allCases.map(\.title), trackingMode: .selectOne, target: self, action: #selector(sideLightChanged(_:)))
        sideSeg.selectedSegment = SideLightMode.allCases.firstIndex(of: led.sideLightMode) ?? 0

        let sleepPopup = NSPopUpButton()
        sleepPopup.addItems(withTitles: SleepPreset.allCases.map(\.title))
        let currentSleep = led.sleepPreset ?? .fiveMinutes
        sleepPopup.selectItem(at: SleepPreset.allCases.firstIndex(of: currentSleep) ?? 0)
        sleepPopup.target = self
        sleepPopup.action = #selector(sleepChanged(_:))

        let rows = [
            makeFormRow("Side Light Bar", control: sideSeg),
            HairlineView(.horizontal),
            makeFormRow("Backlight Sleep Timeout", control: sleepPopup),
        ]
        layoutFormRows(rows, in: card)
        return card
    }

    private func makeFormRow(_ title: String, control: NSView) -> NSView {
        let row = NSView()
        row.translatesAutoresizingMaskIntoConstraints = false
        let lbl = makeLabel(title, size: 13)
        control.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(lbl)
        row.addSubview(control)
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 44),
            lbl.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            lbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            control.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
            control.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            control.leadingAnchor.constraint(greaterThanOrEqualTo: lbl.trailingAnchor, constant: 16),
        ])
        return row
    }

    private func layoutFormRows(_ rows: [NSView], in card: NSView) {
        let vstack = NSStackView(views: rows)
        vstack.orientation = .vertical
        vstack.alignment = .leading
        vstack.spacing = 0
        vstack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(vstack)
        for row in rows {
            row.widthAnchor.constraint(equalTo: vstack.widthAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            vstack.topAnchor.constraint(equalTo: card.topAnchor),
            vstack.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            vstack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            vstack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
        ])
    }

    private func buildDisconnectedCard() -> NSView {
        let card = CardView(cornerRadius: 12)
        let needsPerm = model.needsInputMonitoringPermission
        let isBT = model.deviceInfo?.transport == .bluetooth
        let isAsleep = model.deviceInfo?.isOnline == false

        let iconName = needsPerm ? "hand.raised.fill" : (isBT ? "lock.shield" : (isAsleep ? "moon.zzz" : "cable.connector"))
        let titleText = needsPerm ? "Input Monitoring Permission Required" :
            (isBT ? "Bluetooth Read-Only Mode" : (isAsleep ? "Keyboard Is Asleep" : "No Writable Keyboard Connected"))
        let bodyText = needsPerm
            ? "macOS requires Input Monitoring permission to communicate with your AULA F75's composite HID interface. Grant access, then click Refresh (or reopen the app)."
            : (isBT
               ? "For safety, Bluetooth LE writes are blocked because macOS drops multi-packet replies. Flip the keyboard switch to USB Wired or 2.4 GHz dongle and press Refresh."
               : (isAsleep
                  ? "Press any key on your AULA F75 to wake it up, then click Refresh (⌘R)."
                  : "Plug in the USB-C cable or 2.4 GHz dongle, then click Refresh (⌘R)."))

        let icon = NSImageView(image: makeSymbolImage(iconName, size: 32, color: needsPerm || isBT ? .systemOrange : .secondaryLabelColor) ?? NSImage())
        let title = makeLabel(titleText, size: 16, weight: .semibold)
        let body = makeWrappingLabel(bodyText, size: 12.5, color: .secondaryLabelColor)
        body.alignment = .center
        body.widthAnchor.constraint(lessThanOrEqualToConstant: 480).isActive = true

        let btnRow = NSStackView()
        btnRow.orientation = .horizontal
        btnRow.spacing = 10
        if needsPerm {
            let reqBtn = NSButton(title: "Request Permission", target: self, action: #selector(requestPermissionClicked))
            reqBtn.bezelColor = .controlAccentColor
            let openBtn = NSButton(title: "Open Input Monitoring Settings", target: self, action: #selector(openSettingsClicked))
            let refBtn = NSButton(title: "Refresh", target: self, action: #selector(refreshClicked))
            btnRow.addArrangedSubview(reqBtn)
            btnRow.addArrangedSubview(openBtn)
            btnRow.addArrangedSubview(refBtn)
        } else {
            let refBtn = NSButton(title: "Refresh", target: self, action: #selector(refreshClicked))
            refBtn.bezelColor = .controlAccentColor
            btnRow.addArrangedSubview(refBtn)
        }

        let vstack = NSStackView(views: [icon, title, body, btnRow])
        vstack.orientation = .vertical
        vstack.alignment = .centerX
        vstack.spacing = 10
        vstack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(vstack)
        NSLayoutConstraint.activate([
            card.heightAnchor.constraint(greaterThanOrEqualToConstant: 210),
            vstack.centerXAnchor.constraint(equalTo: card.centerXAnchor),
            vstack.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            vstack.leadingAnchor.constraint(greaterThanOrEqualTo: card.leadingAnchor, constant: 24),
            vstack.trailingAnchor.constraint(lessThanOrEqualTo: card.trailingAnchor, constant: -24),
        ])
        return card
    }

    private func buildSafetyCard() -> NSView {
        let card = CardView(
            fillColor: NSColor.systemGreen.withAlphaComponent(0.06),
            borderColor: NSColor.systemGreen.withAlphaComponent(0.24),
            cornerRadius: 12
        )
        let headingIcon = NSImageView(image: makeSymbolImage("checkmark.shield.fill", size: 14, color: .systemGreen) ?? NSImage())
        let headingLabel = makeLabel("Hardware Safety Guards Active", size: 13, weight: .semibold, color: .systemGreen)
        let headingRow = NSStackView(views: [headingIcon, headingLabel])
        headingRow.spacing = 6

        let guards = [
            ("No firmware-flash or factory-reset opcodes exist in this app.", "Every write validates the 5A A5 trailer and allowlisted offsets."),
            ("Automatic factory & pre-write backups before any change.", "Every write is re-read and verified byte-for-byte."),
            ("Bluetooth LE is strictly read-only to prevent dropped packets.", "Fn, Esc, and Fn+Esc reset keys are locked against overwrites."),
        ]

        let vstack = NSStackView()
        vstack.orientation = .vertical
        vstack.alignment = .leading
        vstack.spacing = 7
        vstack.translatesAutoresizingMaskIntoConstraints = false
        vstack.addArrangedSubview(headingRow)

        for (left, right) in guards {
            let row = NSStackView(views: [makeGuardItem(left), makeGuardItem(right)])
            row.orientation = .horizontal
            row.distribution = .fillEqually
            row.spacing = 16
            vstack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: vstack.widthAnchor).isActive = true
        }

        card.addSubview(vstack)
        NSLayoutConstraint.activate([
            vstack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            vstack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
            vstack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            vstack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
        ])
        return card
    }

    private func makeGuardItem(_ text: String) -> NSView {
        let icon = NSImageView(image: makeSymbolImage("checkmark.circle.fill", size: 11, color: .systemGreen) ?? NSImage())
        icon.setContentHuggingPriority(.required, for: .horizontal)
        let lbl = makeWrappingLabel(text, size: 11.5, color: .secondaryLabelColor)
        let row = NSStackView(views: [icon, lbl])
        row.orientation = .horizontal
        row.alignment = .firstBaseline
        row.spacing = 6
        return row
    }

    // MARK: - Actions

    @objc private func osChanged(_ sender: NSSegmentedControl) {
        guard OSMode.allCases.indices.contains(sender.selectedSegment) else { return }
        let mode = OSMode.allCases[sender.selectedSegment]
        model.updateLed { $0.osMode = mode }
    }

    @objc private func knobChanged(_ sender: NSPopUpButton) {
        guard KnobMode.allCases.indices.contains(sender.indexOfSelectedItem) else { return }
        let mode = KnobMode.allCases[sender.indexOfSelectedItem]
        model.updateLed { $0.knobMode = mode }
    }

    @objc private func winLockChanged(_ sender: NSSwitch) {
        let locked = sender.state == .on
        model.updateLed { $0.winLock = locked }
    }

    @objc private func sideLightChanged(_ sender: NSSegmentedControl) {
        guard SideLightMode.allCases.indices.contains(sender.selectedSegment) else { return }
        let mode = SideLightMode.allCases[sender.selectedSegment]
        model.updateLed { $0.sideLightMode = mode }
    }

    @objc private func sleepChanged(_ sender: NSPopUpButton) {
        guard SleepPreset.allCases.indices.contains(sender.indexOfSelectedItem) else { return }
        model.requestSleepPreset(SleepPreset.allCases[sender.indexOfSelectedItem])
    }

    @objc private func requestPermissionClicked() {
        model.requestInputMonitoringPermission()
    }

    @objc private func openSettingsClicked() {
        model.openInputMonitoringSettings()
    }

    @objc private func refreshClicked() {
        Task { await model.refresh() }
    }
}
