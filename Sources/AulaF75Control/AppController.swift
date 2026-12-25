import AppKit
import AulaF75Core
import Darwin.malloc
import Foundation
import IOKit.hid

enum SidebarTab: String, CaseIterable, Sendable {
    case overview = "overview"
    case lighting = "lighting"
    case perKey = "perkey"
    case keymap = "keymap"
    case backups = "backups"

    var title: String {
        switch self {
        case .overview: return "Overview"
        case .lighting: return "Lighting"
        case .perKey: return "Per-Key RGB"
        case .keymap: return "Key Remap"
        case .backups: return "Backups & Safety"
        }
    }

    var symbolName: String {
        switch self {
        case .overview: return "keyboard"
        case .lighting: return "sparkles"
        case .perKey: return "paintpalette"
        case .keymap: return "command"
        case .backups: return "checkmark.shield"
        }
    }
}

@MainActor
final class AppController {
    let isDemoMode: Bool
    let defaults: UserDefaults
    let controller: KeyboardController
    let backupStore: BackupStore

    var selectedTab: SidebarTab = .overview
    var deviceInfo: DeviceInfo?
    var liveSnapshot: DeviceStateSnapshot?
    var stagedSnapshot: DeviceStateSnapshot?
    var backupItems: [BackupMetadata] = []
    var auditLog: [AuditLogEntry] = []

    var isBusy = false
    var progressValue: Double = 0
    var progressLabel: String = ""
    var bannerMessage: String?
    var bannerIsError = false
    var needsInputMonitoringPermission = false

    // Per-key RGB state
    var selectedRGBKeys: Set<Int> = []
    var paintColor = KeyRGB(r: 0, g: 205, b: 255)
    var gradientEndColor = KeyRGB(r: 170, g: 85, b: 255)

    // Key remap state
    var activeLayer: KeyLayer = .base
    var selectedMatrixIndex: Int?

    var onStateChanged: (() -> Void)?
    var onShowDiffSheet: (([ByteDiff]) -> Void)?
    var onConfirmNeverSleep: (() -> Void)?

    init() {
        let env = ProcessInfo.processInfo.environment
        let demo = env["AULA_F75_DEMO"] == "1"
        self.isDemoMode = demo
        if demo {
            self.defaults = UserDefaults(suiteName: "com.manikpruthi.aula-f75-control.demo") ?? .standard
            let demoStore = BackupStore(directoryURL: BackupStore.defaultDirectory(isDemo: true))
            self.backupStore = demoStore
            let mockMode: TransportMode = switch env["AULA_F75_DEMO_TRANSPORT"] {
            case "wired": .wired
            case "bluetooth": .bluetooth
            default: .dongle
            }
            let mock = MockHIDTransport(mode: mockMode, isAsleep: false, batteryPercent: 86, isCharging: false)
            self.controller = KeyboardController(transport: mock, backupStore: demoStore, settleDelayMilliseconds: 10)
            if let tabRaw = env["AULA_F75_DEMO_TAB"], let tab = SidebarTab(rawValue: tabRaw) {
                self.selectedTab = tab
            }
        } else {
            self.defaults = .standard
            let realStore = BackupStore(directoryURL: BackupStore.defaultDirectory(isDemo: false))
            self.backupStore = realStore
            let hid = IOKitHIDTransport()
            self.controller = KeyboardController(transport: hid, backupStore: realStore, settleDelayMilliseconds: 400)
        }
        self.backupItems = backupStore.listBackupMetadata()
    }

    var canWrite: Bool {
        guard let info = deviceInfo else { return false }
        return info.transport.allowsWrites && info.isOnline
    }

    var dirtyBlocks: [BlockKind] {
        guard let live = liveSnapshot, let staged = stagedSnapshot else { return [] }
        return staged.dirtyBlocks(comparedTo: live)
    }

    var hasPendingChanges: Bool {
        !dirtyBlocks.isEmpty
    }

    var currentLedConfig: LedConfig? {
        guard let raw = stagedSnapshot?.ledBlock else { return nil }
        return try? LedConfig(raw: raw)
    }

    var protectedIndicesForActiveLayer: [Int: String] {
        guard let live = liveSnapshot else { return [:] }
        let block = activeLayer == .base ? live.matrixBase : live.matrixFn
        return KeymapTable.protectedIndices(in: block, layer: activeLayer)
    }

    func notifyChanged() {
        onStateChanged?()
    }

    func releaseIdleMemory() {
        malloc_zone_pressure_relief(nil, 0)
    }

    private func seedDemoPendingChangeIfRequested() {
        guard isDemoMode, ProcessInfo.processInfo.environment["AULA_F75_DEMO_DIRTY"] == "1" else { return }
        guard var staged = stagedSnapshot else { return }
        staged.ledBlock[LedConfig.sleepOffset] = SleepPreset.tenMinutes.rawValue
        staged.ledBlock[LedConfig.knobModeOffset] = KnobMode.lighting.rawValue
        stagedSnapshot = staged
    }

    func refresh() async {
        guard !isBusy else { return }
        isBusy = true
        bannerMessage = nil
        progressValue = 0.2
        progressLabel = "Scanning for AULA F75…"
        notifyChanged()

        defer {
            isBusy = false
            progressValue = 0
            progressLabel = ""
            releaseIdleMemory()
            notifyChanged()
        }

        do {
            let info = try await controller.readStatus()
            deviceInfo = info
            needsInputMonitoringPermission = false
            if !info.transport.allowsWrites {
                liveSnapshot = nil
                stagedSnapshot = nil
                bannerIsError = false
                bannerMessage = "Connected via Bluetooth LE (read-only). Connect USB cable or 2.4 GHz dongle to read and edit onboard settings safely."
            } else if !info.isOnline {
                liveSnapshot = nil
                stagedSnapshot = nil
                bannerIsError = false
                bannerMessage = "Keyboard is asleep. Press any key on the F75 to wake it, then press Refresh (⌘R)."
            } else {
                progressValue = 0.6
                progressLabel = "Reading onboard settings…"
                notifyChanged()
                let snap = try await controller.readLiveState()
                liveSnapshot = snap
                stagedSnapshot = snap
                backupItems = backupStore.listBackupMetadata()
                if isDemoMode {
                    seedDemoPendingChangeIfRequested()
                }
            }
            auditLog = await controller.auditLog
        } catch let aulaError as AulaError {
            if case .permissionDenied = aulaError {
                needsInputMonitoringPermission = true
            }
            bannerIsError = true
            bannerMessage = aulaError.localizedDescription
            auditLog = await controller.auditLog
        } catch {
            bannerIsError = true
            bannerMessage = error.localizedDescription
            auditLog = await controller.auditLog
        }
    }

    func requestInputMonitoringPermission() {
        _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        bannerIsError = false
        bannerMessage = "After enabling Aula F75 Control in Input Monitoring, quit and reopen the app (or click Refresh)."
        notifyChanged()
    }

    func openInputMonitoringSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    func selectTab(_ tab: SidebarTab) {
        guard selectedTab != tab else { return }
        selectedTab = tab
        notifyChanged()
        releaseIdleMemory()
    }

    func discardChanges() {
        guard let live = liveSnapshot else { return }
        stagedSnapshot = live
        bannerMessage = nil
        notifyChanged()
    }

    func updateLed(_ mutate: (inout LedConfig) -> Void) {
        guard var staged = stagedSnapshot, var led = try? LedConfig(raw: staged.ledBlock) else { return }
        mutate(&led)
        staged.ledBlock = led.raw
        stagedSnapshot = staged
        notifyChanged()
    }

    func requestSleepPreset(_ preset: SleepPreset) {
        if preset == .never {
            onConfirmNeverSleep?()
            return
        }
        updateLed { $0.sleepPreset = preset }
    }

    func confirmNeverSleep() {
        updateLed { $0.sleepPreset = .never }
    }

    func setPaletteColor(_ color: KeyRGB, effect hwID: UInt8, colorIndex: Int) {
        guard var staged = stagedSnapshot else { return }
        staged.paletteBlock = PaletteTable.settingColor(color, in: staged.paletteBlock, effect: hwID, colorIndex: colorIndex)
        stagedSnapshot = staged
        notifyChanged()
    }

    func paintKeys(_ indices: some Sequence<Int>, color: KeyRGB) {
        guard var staged = stagedSnapshot else { return }
        var rgb = staged.perKeyRGB
        for idx in indices {
            rgb = PerKeyRGBTable.settingColor(color, in: rgb, matrixIndex: idx)
        }
        staged.perKeyRGB = rgb
        if var led = try? LedConfig(raw: staged.ledBlock), led.effectID != 32 {
            led.effectID = 32
            staged.ledBlock = led.raw
        }
        stagedSnapshot = staged
        notifyChanged()
    }

    func applyRainbowPreset() {
        guard var staged = stagedSnapshot else { return }
        var rgb = staged.perKeyRGB
        for key in F75Layout.keys {
            let t = max(0, min(1, (key.x + key.width / 2 - F75Layout.minX) / F75Layout.totalWidth))
            let color = PerKeyRGBTable.hsvToRGB(h: t * 0.85, s: 1.0, v: 1.0)
            rgb = PerKeyRGBTable.settingColor(color, in: rgb, matrixIndex: key.matrixIndex)
        }
        staged.perKeyRGB = rgb
        if var led = try? LedConfig(raw: staged.ledBlock), led.effectID != 32 {
            led.effectID = 32
            staged.ledBlock = led.raw
        }
        stagedSnapshot = staged
        notifyChanged()
    }

    func applyGradientPreset() {
        guard var staged = stagedSnapshot else { return }
        var rgb = staged.perKeyRGB
        for key in F75Layout.keys {
            let t = max(0, min(1, (key.x + key.width / 2 - F75Layout.minX) / F75Layout.totalWidth))
            let r = UInt8(Double(paintColor.r) * (1 - t) + Double(gradientEndColor.r) * t)
            let g = UInt8(Double(paintColor.g) * (1 - t) + Double(gradientEndColor.g) * t)
            let b = UInt8(Double(paintColor.b) * (1 - t) + Double(gradientEndColor.b) * t)
            rgb = PerKeyRGBTable.settingColor(KeyRGB(r: r, g: g, b: b), in: rgb, matrixIndex: key.matrixIndex)
        }
        staged.perKeyRGB = rgb
        if var led = try? LedConfig(raw: staged.ledBlock), led.effectID != 32 {
            led.effectID = 32
            staged.ledBlock = led.raw
        }
        stagedSnapshot = staged
        notifyChanged()
    }

    func setKeyBinding(_ binding: KeyBinding, at matrixIndex: Int, layer: KeyLayer) {
        guard var staged = stagedSnapshot, let live = liveSnapshot else { return }
        let liveBlock = layer == .base ? live.matrixBase : live.matrixFn
        let protected = KeymapTable.protectedIndices(in: liveBlock, layer: layer)
        if let reason = protected[matrixIndex] {
            bannerIsError = true
            bannerMessage = reason
            notifyChanged()
            return
        }
        do {
            try SafetyValidator.validateKeyBinding(binding)
        } catch {
            bannerIsError = true
            bannerMessage = error.localizedDescription
            notifyChanged()
            return
        }
        if layer == .base {
            staged.matrixBase = KeymapTable.settingBinding(binding, in: staged.matrixBase, matrixIndex: matrixIndex)
        } else {
            staged.matrixFn = KeymapTable.settingBinding(binding, in: staged.matrixFn, matrixIndex: matrixIndex)
        }
        stagedSnapshot = staged
        bannerMessage = nil
        notifyChanged()
    }

    func resetKeyToLive(_ matrixIndex: Int, layer: KeyLayer) {
        guard var staged = stagedSnapshot, let live = liveSnapshot else { return }
        if layer == .base {
            let orig = KeymapTable.binding(in: live.matrixBase, matrixIndex: matrixIndex)
            staged.matrixBase = KeymapTable.settingBinding(orig, in: staged.matrixBase, matrixIndex: matrixIndex)
        } else {
            let orig = KeymapTable.binding(in: live.matrixFn, matrixIndex: matrixIndex)
            staged.matrixFn = KeymapTable.settingBinding(orig, in: staged.matrixFn, matrixIndex: matrixIndex)
        }
        stagedSnapshot = staged
        notifyChanged()
    }

    func resetLayerToLive(_ layer: KeyLayer) {
        guard var staged = stagedSnapshot, let live = liveSnapshot else { return }
        if layer == .base {
            staged.matrixBase = live.matrixBase
        } else {
            staged.matrixFn = live.matrixFn
        }
        stagedSnapshot = staged
        notifyChanged()
    }

    func previewDiff() async {
        guard let live = liveSnapshot, let staged = stagedSnapshot else { return }
        do {
            let diffs = try await controller.computeDiff(freshLive: live, staged: staged)
            bannerMessage = nil
            onShowDiffSheet?(diffs)
        } catch {
            bannerIsError = true
            bannerMessage = error.localizedDescription
            notifyChanged()
        }
    }

    func applyChanges() async {
        guard let staged = stagedSnapshot, !isBusy else { return }
        isBusy = true
        bannerMessage = nil
        progressValue = 0.05
        progressLabel = "Validating changes…"
        notifyChanged()

        defer {
            isBusy = false
            progressValue = 0
            progressLabel = ""
            releaseIdleMemory()
            notifyChanged()
        }

        do {
            let result = try await controller.commit(staged: staged) { [weak self] pct, label in
                Task { @MainActor in
                    self?.progressValue = pct
                    self?.progressLabel = label
                    self?.notifyChanged()
                }
            }
            liveSnapshot = result.snapshot
            stagedSnapshot = result.snapshot
            backupItems = backupStore.listBackupMetadata()
            auditLog = await controller.auditLog
            bannerIsError = false
            if result.diffs.isEmpty {
                bannerMessage = "No bytes changed — nothing written to keyboard."
            } else {
                bannerMessage = "Applied and verified \(result.diffs.count) change\(result.diffs.count == 1 ? "" : "s") byte-for-byte."
            }
        } catch {
            auditLog = await controller.auditLog
            bannerIsError = true
            bannerMessage = error.localizedDescription
        }
    }

    func createManualBackup() {
        guard let live = liveSnapshot else { return }
        do {
            try backupStore.saveBackup(live, label: "Manual Snapshot")
            backupItems = backupStore.listBackupMetadata()
            bannerIsError = false
            bannerMessage = "Manual backup saved."
        } catch {
            bannerIsError = true
            bannerMessage = error.localizedDescription
        }
        notifyChanged()
    }

    func stageRestore(from meta: BackupMetadata) {
        guard let live = liveSnapshot else { return }
        do {
            let backup = try backupStore.loadBackup(from: meta.fileURL)
            let mode = live.sourceTransport
            var next = live
            next.ledBlock = try SafetyValidator.patchLedBlock(freshLive: live.ledBlock, desired: backup.snapshot.ledBlock)
            next.paletteBlock = try SafetyValidator.patchPaletteBlock(freshLive: live.paletteBlock, desired: backup.snapshot.paletteBlock, transport: mode)
            next.perKeyRGB = backup.snapshot.perKeyRGB
            next.matrixBase = try SafetyValidator.patchMatrixBlock(freshLive: live.matrixBase, desired: backup.snapshot.matrixBase, layer: .base, transport: mode)
            next.matrixFn = try SafetyValidator.patchMatrixBlock(freshLive: live.matrixFn, desired: backup.snapshot.matrixFn, layer: .fn, transport: mode)
            stagedSnapshot = next
            selectedTab = .overview
            bannerIsError = false
            bannerMessage = "Staged restore from “\(meta.label)”. Review Diff and click Apply to write safely."
        } catch {
            bannerIsError = true
            bannerMessage = error.localizedDescription
        }
        notifyChanged()
    }

    func exportBackup(_ meta: BackupMetadata) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "aula-f75-backup.json"
        panel.allowedContentTypes = [.json]
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let record = try backupStore.loadBackup(from: meta.fileURL)
                try backupStore.exportBackup(record, to: url)
                bannerIsError = false
                bannerMessage = "Exported backup to \(url.lastPathComponent)."
            } catch {
                bannerIsError = true
                bannerMessage = error.localizedDescription
            }
            notifyChanged()
        }
    }

    func importBackup() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let record = try backupStore.importBackup(from: url)
                backupItems = backupStore.listBackupMetadata()
                bannerIsError = false
                bannerMessage = "Imported “\(record.label)”."
            } catch {
                bannerIsError = true
                bannerMessage = error.localizedDescription
            }
            notifyChanged()
        }
    }
}
