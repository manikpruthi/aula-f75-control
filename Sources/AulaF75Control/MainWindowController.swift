import AppKit
import AulaF75Core

@MainActor
final class MainWindowController: NSWindowController, NSWindowDelegate, NSToolbarDelegate {
    private let model: AppController
    private var sidebarRows: [SidebarTab: SidebarRowView] = [:]
    private let sidebarStatusIcon = NSImageView()
    private let sidebarStatusTitle = makeLabel("Not Connected", size: 11.5, weight: .semibold)
    private let sidebarStatusSub = makeLabel("Plug in USB or 2.4 GHz", size: 10.5, color: .secondaryLabelColor)

    private let bannerContainer = NSView()
    private let bannerIcon = NSImageView()
    private let bannerLabel = makeWrappingLabel("", size: 12, color: .labelColor)
    private var bannerHeightConstraint: NSLayoutConstraint?

    private let tabContainer = NSView()
    private var currentTab: SidebarTab?
    private var activeTabView: NSView?

    private let footerContainer = NSView()
    private let footerProgress = NSProgressIndicator()
    private let footerDot = NSImageView()
    private let footerStatusLabel = makeLabel("", size: 12, color: .secondaryLabelColor)
    private let discardButton = NSButton(title: "Discard", target: nil, action: nil)
    private let previewButton = NSButton(title: "Preview Diff", target: nil, action: nil)
    private let applyButton = NSButton(title: "Apply to Keyboard", target: nil, action: nil)

    private let refreshItemID = NSToolbarItem.Identifier("refresh")
    private let demoItemID = NSToolbarItem.Identifier("demo")
    private var refreshMenuItem: NSMenuItem?
    private var applyMenuItem: NSMenuItem?
    private var discardMenuItem: NSMenuItem?
    private var toolbarRefreshButton: NSButton?

    init(model: AppController) {
        self.model = model
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1020, height: 670),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = model.selectedTab.title
        window.minSize = NSSize(width: 860, height: 560)
        window.center()
        super.init(window: window)
        window.delegate = self

        let toolbar = NSToolbar(identifier: "MainToolbar")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar

        buildUI(in: window)
        bindModel()
        installActiveTabView(force: true)
        updateChrome()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func attachMenuItems(refresh: NSMenuItem, apply: NSMenuItem, discard: NSMenuItem) {
        refreshMenuItem = refresh
        applyMenuItem = apply
        discardMenuItem = discard
        updateChrome()
    }

    private func buildUI(in window: NSWindow) {
        let root = NSView()
        root.translatesAutoresizingMaskIntoConstraints = false
        window.contentView = root

        // Sidebar (205 pt)
        let sidebar = NSView()
        sidebar.wantsLayer = true
        sidebar.translatesAutoresizingMaskIntoConstraints = false

        let navStack = NSStackView()
        navStack.orientation = .vertical
        navStack.alignment = .leading
        navStack.spacing = 4
        navStack.translatesAutoresizingMaskIntoConstraints = false
        for tab in SidebarTab.allCases {
            let row = SidebarRowView(tab: tab) { [weak self] in
                self?.model.selectTab(tab)
            }
            sidebarRows[tab] = row
            navStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: navStack.widthAnchor).isActive = true
        }
        sidebar.addSubview(navStack)

        let sidebarDividerTop = HairlineView(.horizontal)
        sidebar.addSubview(sidebarDividerTop)

        sidebarStatusIcon.translatesAutoresizingMaskIntoConstraints = false
        let statusTextStack = NSStackView(views: [sidebarStatusTitle, sidebarStatusSub])
        statusTextStack.orientation = .vertical
        statusTextStack.alignment = .leading
        statusTextStack.spacing = 1
        statusTextStack.translatesAutoresizingMaskIntoConstraints = false

        let statusRow = NSStackView(views: [sidebarStatusIcon, statusTextStack])
        statusRow.orientation = .horizontal
        statusRow.alignment = .centerY
        statusRow.spacing = 8
        statusRow.translatesAutoresizingMaskIntoConstraints = false
        sidebar.addSubview(statusRow)

        let verticalDivider = HairlineView(.vertical)

        // Detail column
        let detail = NSView()
        detail.translatesAutoresizingMaskIntoConstraints = false

        buildBanner()
        tabContainer.translatesAutoresizingMaskIntoConstraints = false
        buildFooter()

        let footerDivider = HairlineView(.horizontal)

        detail.addSubview(bannerContainer)
        detail.addSubview(tabContainer)
        detail.addSubview(footerDivider)
        detail.addSubview(footerContainer)

        root.addSubview(sidebar)
        root.addSubview(verticalDivider)
        root.addSubview(detail)

        let bHeight = bannerContainer.heightAnchor.constraint(equalToConstant: 0)
        bannerHeightConstraint = bHeight

        NSLayoutConstraint.activate([
            sidebar.topAnchor.constraint(equalTo: root.topAnchor),
            sidebar.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            sidebar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            sidebar.widthAnchor.constraint(equalToConstant: 205),

            navStack.topAnchor.constraint(equalTo: sidebar.topAnchor, constant: 16),
            navStack.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor, constant: 10),
            navStack.trailingAnchor.constraint(equalTo: sidebar.trailingAnchor, constant: -10),

            sidebarDividerTop.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor),
            sidebarDividerTop.trailingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            sidebarDividerTop.bottomAnchor.constraint(equalTo: statusRow.topAnchor, constant: -10),

            statusRow.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor, constant: 12),
            statusRow.trailingAnchor.constraint(equalTo: sidebar.trailingAnchor, constant: -12),
            statusRow.bottomAnchor.constraint(equalTo: sidebar.bottomAnchor, constant: -12),
            sidebarStatusIcon.widthAnchor.constraint(equalToConstant: 18),
            sidebarStatusIcon.heightAnchor.constraint(equalToConstant: 18),

            verticalDivider.topAnchor.constraint(equalTo: root.topAnchor),
            verticalDivider.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            verticalDivider.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),

            detail.topAnchor.constraint(equalTo: root.topAnchor),
            detail.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            detail.leadingAnchor.constraint(equalTo: verticalDivider.trailingAnchor),
            detail.trailingAnchor.constraint(equalTo: root.trailingAnchor),

            bannerContainer.topAnchor.constraint(equalTo: detail.topAnchor),
            bannerContainer.leadingAnchor.constraint(equalTo: detail.leadingAnchor),
            bannerContainer.trailingAnchor.constraint(equalTo: detail.trailingAnchor),
            bHeight,

            tabContainer.topAnchor.constraint(equalTo: bannerContainer.bottomAnchor),
            tabContainer.leadingAnchor.constraint(equalTo: detail.leadingAnchor),
            tabContainer.trailingAnchor.constraint(equalTo: detail.trailingAnchor),
            tabContainer.bottomAnchor.constraint(equalTo: footerDivider.topAnchor),

            footerDivider.leadingAnchor.constraint(equalTo: detail.leadingAnchor),
            footerDivider.trailingAnchor.constraint(equalTo: detail.trailingAnchor),
            footerDivider.bottomAnchor.constraint(equalTo: footerContainer.topAnchor),

            footerContainer.leadingAnchor.constraint(equalTo: detail.leadingAnchor),
            footerContainer.trailingAnchor.constraint(equalTo: detail.trailingAnchor),
            footerContainer.bottomAnchor.constraint(equalTo: detail.bottomAnchor),
            footerContainer.heightAnchor.constraint(equalToConstant: 48),
        ])
    }

    private func buildBanner() {
        bannerContainer.wantsLayer = true
        bannerContainer.translatesAutoresizingMaskIntoConstraints = false
        bannerContainer.clipsToBounds = true

        bannerIcon.translatesAutoresizingMaskIntoConstraints = false
        let dismissBtn = NSButton(image: makeSymbolImage("xmark", size: 11) ?? NSImage(), target: self, action: #selector(dismissBanner))
        dismissBtn.isBordered = false
        dismissBtn.toolTip = "Dismiss message"
        dismissBtn.translatesAutoresizingMaskIntoConstraints = false

        bannerContainer.addSubview(bannerIcon)
        bannerContainer.addSubview(bannerLabel)
        bannerContainer.addSubview(dismissBtn)

        NSLayoutConstraint.activate([
            bannerIcon.leadingAnchor.constraint(equalTo: bannerContainer.leadingAnchor, constant: 16),
            bannerIcon.centerYAnchor.constraint(equalTo: bannerContainer.centerYAnchor),
            bannerIcon.widthAnchor.constraint(equalToConstant: 16),

            bannerLabel.leadingAnchor.constraint(equalTo: bannerIcon.trailingAnchor, constant: 8),
            bannerLabel.trailingAnchor.constraint(equalTo: dismissBtn.leadingAnchor, constant: -8),
            bannerLabel.centerYAnchor.constraint(equalTo: bannerContainer.centerYAnchor),

            dismissBtn.trailingAnchor.constraint(equalTo: bannerContainer.trailingAnchor, constant: -14),
            dismissBtn.centerYAnchor.constraint(equalTo: bannerContainer.centerYAnchor),
        ])
    }

    private func buildFooter() {
        footerContainer.wantsLayer = true
        footerContainer.translatesAutoresizingMaskIntoConstraints = false

        footerProgress.style = .bar
        footerProgress.isIndeterminate = false
        footerProgress.minValue = 0
        footerProgress.maxValue = 1
        footerProgress.translatesAutoresizingMaskIntoConstraints = false
        footerProgress.isHidden = true

        footerDot.translatesAutoresizingMaskIntoConstraints = false

        discardButton.target = self
        discardButton.action = #selector(discardClicked)
        discardButton.bezelStyle = .rounded
        discardButton.translatesAutoresizingMaskIntoConstraints = false

        previewButton.target = self
        previewButton.action = #selector(previewClicked)
        previewButton.bezelStyle = .rounded
        previewButton.translatesAutoresizingMaskIntoConstraints = false

        applyButton.target = self
        applyButton.action = #selector(applyClicked)
        applyButton.bezelStyle = .rounded
        applyButton.keyEquivalent = "\r"
        applyButton.bezelColor = .controlAccentColor
        applyButton.translatesAutoresizingMaskIntoConstraints = false

        let leftStack = NSStackView(views: [footerProgress, footerDot, footerStatusLabel])
        leftStack.orientation = .horizontal
        leftStack.alignment = .centerY
        leftStack.spacing = 8
        leftStack.translatesAutoresizingMaskIntoConstraints = false

        let rightStack = NSStackView(views: [discardButton, previewButton, applyButton])
        rightStack.orientation = .horizontal
        rightStack.alignment = .centerY
        rightStack.spacing = 8
        rightStack.translatesAutoresizingMaskIntoConstraints = false

        footerContainer.addSubview(leftStack)
        footerContainer.addSubview(rightStack)

        NSLayoutConstraint.activate([
            footerProgress.widthAnchor.constraint(equalToConstant: 120),
            footerDot.widthAnchor.constraint(equalToConstant: 14),
            footerDot.heightAnchor.constraint(equalToConstant: 14),

            leftStack.leadingAnchor.constraint(equalTo: footerContainer.leadingAnchor, constant: 18),
            leftStack.centerYAnchor.constraint(equalTo: footerContainer.centerYAnchor),
            leftStack.trailingAnchor.constraint(lessThanOrEqualTo: rightStack.leadingAnchor, constant: -12),

            rightStack.trailingAnchor.constraint(equalTo: footerContainer.trailingAnchor, constant: -18),
            rightStack.centerYAnchor.constraint(equalTo: footerContainer.centerYAnchor),
        ])
    }

    private func bindModel() {
        model.onStateChanged = { [weak self] in
            guard let self else { return }
            self.installActiveTabView(force: false)
            self.updateChrome()
            self.refreshActiveTab()
        }
        model.onShowDiffSheet = { [weak self] diffs in
            self?.presentDiffSheet(diffs)
        }
        model.onConfirmNeverSleep = { [weak self] in
            self?.presentNeverSleepAlert()
        }
    }

    /// Lazily instantiates only the currently visible tab view and releases inactive ones to minimize RAM.
    private func installActiveTabView(force: Bool) {
        if !force && currentTab == model.selectedTab && activeTabView != nil { return }
        activeTabView?.removeFromSuperview()
        activeTabView = nil
        currentTab = model.selectedTab
        window?.title = model.selectedTab.title

        let nextView: NSView = switch model.selectedTab {
        case .overview: OverviewTabView(model: model)
        case .lighting: LightingTabView(model: model)
        case .perKey: PerKeyRGBTabView(model: model)
        case .keymap: KeyRemapTabView(model: model)
        case .backups: BackupsSafetyTabView(model: model)
        }
        nextView.translatesAutoresizingMaskIntoConstraints = false
        tabContainer.addSubview(nextView)
        NSLayoutConstraint.activate([
            nextView.topAnchor.constraint(equalTo: tabContainer.topAnchor),
            nextView.bottomAnchor.constraint(equalTo: tabContainer.bottomAnchor),
            nextView.leadingAnchor.constraint(equalTo: tabContainer.leadingAnchor),
            nextView.trailingAnchor.constraint(equalTo: tabContainer.trailingAnchor),
        ])
        activeTabView = nextView
    }

    private func refreshActiveTab() {
        (activeTabView as? TabRefreshable)?.refreshFromModel()
    }

    private func updateChrome() {
        // Sidebar selection
        for (tab, row) in sidebarRows {
            row.setSelected(tab == model.selectedTab)
        }

        // Sidebar footer status
        if let info = model.deviceInfo {
            sidebarStatusTitle.stringValue = info.modelName
            if !info.transport.allowsWrites {
                sidebarStatusIcon.image = makeSymbolImage("lock.shield", size: 16, color: .systemOrange)
                sidebarStatusSub.stringValue = "Bluetooth · Read-only"
            } else if !info.isOnline {
                sidebarStatusIcon.image = makeSymbolImage("moon.zzz.fill", size: 16, color: .systemYellow)
                sidebarStatusSub.stringValue = "\(info.transport.shortLabel) · Asleep"
            } else {
                sidebarStatusIcon.image = makeSymbolImage("checkmark.shield.fill", size: 16, color: .systemGreen)
                if let batt = info.batteryPercent {
                    sidebarStatusSub.stringValue = "\(info.transport.shortLabel) · \(batt)%"
                } else {
                    sidebarStatusSub.stringValue = "\(info.transport.shortLabel) · Verified Safe"
                }
            }
        } else {
            sidebarStatusIcon.image = makeSymbolImage("keyboard.badge.ellipsis", size: 16, color: .secondaryLabelColor)
            sidebarStatusTitle.stringValue = "Not Connected"
            sidebarStatusSub.stringValue = "Plug in USB or 2.4 GHz"
        }

        // Banner
        if let msg = model.bannerMessage {
            bannerLabel.stringValue = msg
            let color: NSColor = model.bannerIsError ? .systemRed : .controlAccentColor
            bannerIcon.image = makeSymbolImage(model.bannerIsError ? "exclamationmark.triangle.fill" : "info.circle.fill", size: 14, color: color)
            bannerContainer.layer?.backgroundColor = color.withAlphaComponent(0.11).cgColor
            bannerHeightConstraint?.constant = 40
            bannerContainer.isHidden = false
        } else {
            bannerHeightConstraint?.constant = 0
            bannerContainer.isHidden = true
        }

        // Footer visibility & content
        let hasLive = model.liveSnapshot != nil
        footerContainer.isHidden = !hasLive
        if model.isBusy && model.progressValue > 0 {
            footerProgress.isHidden = false
            footerProgress.doubleValue = model.progressValue
            footerDot.isHidden = true
            footerStatusLabel.stringValue = model.progressLabel
            footerStatusLabel.textColor = .secondaryLabelColor
        } else if model.hasPendingChanges {
            footerProgress.isHidden = true
            footerDot.isHidden = false
            footerDot.image = makeSymbolImage("circle.fill", size: 8, color: .systemOrange)
            footerStatusLabel.stringValue = "Pending: \(model.dirtyBlocks.map(\.rawValue).joined(separator: ", "))"
            footerStatusLabel.textColor = .labelColor
        } else {
            footerProgress.isHidden = true
            footerDot.isHidden = false
            footerDot.image = makeSymbolImage("checkmark.circle.fill", size: 13, color: .systemGreen)
            footerStatusLabel.stringValue = "Keyboard in sync · All writes verified byte-for-byte"
            footerStatusLabel.textColor = .secondaryLabelColor
        }

        let dirty = model.hasPendingChanges
        discardButton.isEnabled = dirty && !model.isBusy
        previewButton.isEnabled = dirty && !model.isBusy
        applyButton.isEnabled = model.canWrite && dirty && !model.isBusy

        toolbarRefreshButton?.isEnabled = !model.isBusy
        refreshMenuItem?.isEnabled = !model.isBusy
        applyMenuItem?.isEnabled = model.canWrite && dirty && !model.isBusy
        discardMenuItem?.isEnabled = dirty && !model.isBusy
    }

    // MARK: - Actions

    @objc func refreshClicked() {
        Task { await model.refresh() }
    }

    @objc func discardClicked() {
        model.discardChanges()
    }

    @objc func previewClicked() {
        Task { await model.previewDiff() }
    }

    @objc func applyClicked() {
        Task { await model.applyChanges() }
    }

    @objc private func dismissBanner() {
        model.bannerMessage = nil
        updateChrome()
    }

    private func presentNeverSleepAlert() {
        guard let window else { return }
        let alert = NSAlert()
        alert.messageText = "Disable Backlight Sleep?"
        alert.informativeText = "When sleep is set to Never, the keyboard's LEDs stay on continuously in wireless mode and will drain the battery much faster."
        alert.addButton(withTitle: "Keep Current")
        let destructive = alert.addButton(withTitle: "Set to Never")
        destructive.hasDestructiveAction = true
        alert.beginSheetModal(for: window) { [weak self] response in
            if response == .alertSecondButtonReturn {
                self?.model.confirmNeverSleep()
            } else {
                self?.refreshActiveTab()
            }
        }
    }

    private func presentDiffSheet(_ diffs: [ByteDiff]) {
        guard let window else { return }
        let sheet = DiffSheetController(diffs: diffs, canWrite: model.canWrite) { [weak self] in
            Task { await self?.model.applyChanges() }
        }
        window.beginSheet(sheet.window!) { _ in
            _ = sheet
        }
    }

    // MARK: - NSWindowDelegate (reclaim memory when idle)

    func windowDidResignKey(_ notification: Notification) {
        model.releaseIdleMemory()
    }

    func windowDidMiniaturize(_ notification: Notification) {
        model.releaseIdleMemory()
    }

    // MARK: - NSToolbarDelegate

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        model.isDemoMode ? [.flexibleSpace, demoItemID, refreshItemID] : [.flexibleSpace, refreshItemID]
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        model.isDemoMode ? [.flexibleSpace, demoItemID, refreshItemID] : [.flexibleSpace, refreshItemID]
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        if itemIdentifier == demoItemID {
            let item = NSToolbarItem(itemIdentifier: demoItemID)
            item.view = PillView(text: "DEMO", tint: .systemPurple, fontSize: 10, bold: true)
            return item
        }
        if itemIdentifier == refreshItemID {
            let item = NSToolbarItem(itemIdentifier: refreshItemID)
            let btn = NSButton(image: makeSymbolImage("arrow.clockwise", size: 13) ?? NSImage(), target: self, action: #selector(refreshClicked))
            btn.bezelStyle = .texturedRounded
            btn.toolTip = "Re-read state from keyboard (⌘R)"
            toolbarRefreshButton = btn
            item.view = btn
            item.label = "Refresh"
            return item
        }
        return nil
    }
}

@MainActor
protocol TabRefreshable: AnyObject {
    func refreshFromModel()
}

@MainActor
private final class SidebarRowView: NSView {
    private let tab: SidebarTab
    private let onClick: () -> Void
    private let icon = NSImageView()
    private let titleLabel = makeLabel("", size: 13)
    private var selected = false

    init(tab: SidebarTab, onClick: @escaping () -> Void) {
        self.tab = tab
        self.onClick = onClick
        super.init(frame: .zero)
        wantsLayer = true
        translatesAutoresizingMaskIntoConstraints = false

        icon.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.stringValue = tab.title
        addSubview(icon)
        addSubview(titleLabel)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 32),
            icon.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            icon.centerYAnchor.constraint(equalTo: centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 18),
            icon.heightAnchor.constraint(equalToConstant: 18),
            titleLabel.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.cornerRadius = 7
        layer?.backgroundColor = selected ? NSColor.controlAccentColor.withAlphaComponent(0.16).cgColor : NSColor.clear.cgColor
        icon.image = makeSymbolImage(tab.symbolName, size: 14, color: selected ? .controlAccentColor : .secondaryLabelColor)
        titleLabel.font = .systemFont(ofSize: 13, weight: selected ? .medium : .regular)
    }

    func setSelected(_ isSelected: Bool) {
        selected = isSelected
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        onClick()
    }
}

@MainActor
private final class DiffSheetController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate {
    private let diffs: [ByteDiff]
    private let onConfirm: () -> Void
    private let tableView = NSTableView()

    init(diffs: [ByteDiff], canWrite: Bool, onConfirm: @escaping () -> Void) {
        self.diffs = diffs
        self.onConfirm = onConfirm

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 380),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        super.init(window: win)

        let root = NSView()
        root.translatesAutoresizingMaskIntoConstraints = false
        win.contentView = root

        let header = makeLabel("Review Changes Before Writing", size: 15, weight: .semibold)
        let sub = makeWrappingLabel("Every change below passed the safety allowlist. A fresh backup is saved before any byte is written.", size: 12)

        let colBlock = NSTableColumn(identifier: .init("block"))
        colBlock.title = "Block"
        colBlock.width = 120
        let colOff = NSTableColumn(identifier: .init("offset"))
        colOff.title = "Offset"
        colOff.width = 64
        let colDesc = NSTableColumn(identifier: .init("desc"))
        colDesc.title = "Change"
        colDesc.width = 300
        let colBytes = NSTableColumn(identifier: .init("bytes"))
        colBytes.title = "Bytes"
        colBytes.width = 100

        tableView.addTableColumn(colBlock)
        tableView.addTableColumn(colOff)
        tableView.addTableColumn(colDesc)
        tableView.addTableColumn(colBytes)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 24
        tableView.usesAlternatingRowBackgroundColors = true

        let scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.documentView = tableView
        scroll.borderType = .bezelBorder

        let cancelBtn = NSButton(title: "Cancel", target: self, action: #selector(cancelTapped))
        cancelBtn.keyEquivalent = "\u{1b}"
        cancelBtn.translatesAutoresizingMaskIntoConstraints = false

        let writeBtn = NSButton(title: "Write & Verify", target: self, action: #selector(writeTapped))
        writeBtn.bezelStyle = .rounded
        writeBtn.bezelColor = .controlAccentColor
        writeBtn.keyEquivalent = "\r"
        writeBtn.isEnabled = canWrite && !diffs.isEmpty
        writeBtn.translatesAutoresizingMaskIntoConstraints = false

        root.addSubview(header)
        root.addSubview(sub)
        root.addSubview(scroll)
        root.addSubview(cancelBtn)
        root.addSubview(writeBtn)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: root.topAnchor, constant: 18),
            header.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),
            sub.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 4),
            sub.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),
            sub.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -20),
            scroll.topAnchor.constraint(equalTo: sub.bottomAnchor, constant: 12),
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -20),
            scroll.bottomAnchor.constraint(equalTo: writeBtn.topAnchor, constant: -14),
            writeBtn.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -20),
            writeBtn.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -16),
            cancelBtn.trailingAnchor.constraint(equalTo: writeBtn.leadingAnchor, constant: -8),
            cancelBtn.centerYAnchor.constraint(equalTo: writeBtn.centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func numberOfRows(in tableView: NSTableView) -> Int { diffs.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let diff = diffs[row]
        let id = tableColumn?.identifier.rawValue ?? ""
        let text: String
        var mono = false
        switch id {
        case "block": text = diff.block.rawValue
        case "offset": text = diff.offsetHex; mono = true
        case "desc": text = diff.description
        default: text = String(format: "0x%02X → 0x%02X", diff.oldValue, diff.newValue); mono = true
        }
        return makeLabel(text, size: 11.5, color: id == "offset" || id == "bytes" ? .secondaryLabelColor : .labelColor, monospaced: mono)
    }

    @objc private func cancelTapped() {
        guard let window, let parent = window.sheetParent else { return }
        parent.endSheet(window, returnCode: .cancel)
    }

    @objc private func writeTapped() {
        guard let window, let parent = window.sheetParent else { return }
        parent.endSheet(window, returnCode: .OK)
        onConfirm()
    }
}
