import Foundation

public actor KeyboardController {
    public let transport: any HIDTransportProtocol
    public let backupStore: BackupStore
    private let settleDelayNs: UInt64

    public private(set) var auditLog: [AuditLogEntry] = []

    public init(
        transport: any HIDTransportProtocol,
        backupStore: BackupStore,
        settleDelayMilliseconds: UInt64 = 400
    ) {
        self.transport = transport
        self.backupStore = backupStore
        self.settleDelayNs = settleDelayMilliseconds * 1_000_000
    }

    private func log(_ level: AuditLogEntry.Level, _ message: String) {
        auditLog.insert(AuditLogEntry(level: level, message: message), at: 0)
        if auditLog.count > 100 {
            auditLog.removeLast(auditLog.count - 100)
        }
    }

    public func readStatus() async throws -> DeviceInfo {
        let info = try await transport.detectDevice()
        log(.info, "Detected \(info.productName) via \(info.transport.rawValue) (\(info.vidPidHex)).")
        if let pct = info.batteryPercent {
            let state = info.isCharging == true ? "charging" : "on battery"
            let rawPart = info.rawBatteryHex.map { ", raw 0x4A: \($0)" } ?? ""
            log(.info, "Battery: \(pct)% (\(state)\(rawPart)) — firmware estimate; press Fn+B to verify.")
        }
        return info
    }

    public func readLiveState() async throws -> DeviceStateSnapshot {
        let snapshot = try await transport.readSnapshot()
        try SafetyValidator.validateLedBlockStructure(snapshot.ledBlock)
        try SafetyValidator.validatePaletteStructure(snapshot.paletteBlock, transport: snapshot.sourceTransport)
        try SafetyValidator.validatePerKeyRGB(snapshot.perKeyRGB)
        try SafetyValidator.validateMatrixStructure(snapshot.matrixBase, layer: .base, transport: snapshot.sourceTransport)
        try SafetyValidator.validateMatrixStructure(snapshot.matrixFn, layer: .fn, transport: snapshot.sourceTransport)

        if let factory = try backupStore.saveFactoryBackupIfNeeded(snapshot) {
            log(.safety, "Saved immutable factory backup (\(factory.label)).")
        }
        log(.info, "Read live state from \(snapshot.sourceTransport.rawValue).")
        return snapshot
    }

    public func computeDiff(
        freshLive: DeviceStateSnapshot,
        staged: DeviceStateSnapshot
    ) throws -> [ByteDiff] {
        let mode = freshLive.sourceTransport
        var diffs: [ByteDiff] = []
        if staged.ledBlock != freshLive.ledBlock {
            diffs += try SafetyValidator.validateLedDiff(freshLive: freshLive.ledBlock, candidate: staged.ledBlock)
        }
        if Array(staged.paletteBlock.prefix(PaletteTable.dataByteCount)) != Array(freshLive.paletteBlock.prefix(PaletteTable.dataByteCount)) {
            let patchedPal = try SafetyValidator.patchPaletteBlock(freshLive: freshLive.paletteBlock, desired: staged.paletteBlock, transport: mode)
            diffs += try SafetyValidator.validatePaletteDiff(freshLive: freshLive.paletteBlock, candidate: patchedPal, transport: mode)
        }
        if staged.perKeyRGB != freshLive.perKeyRGB {
            diffs += try SafetyValidator.diffPerKeyRGB(freshLive: freshLive.perKeyRGB, candidate: staged.perKeyRGB)
        }
        if Array(staged.matrixBase.prefix(KeymapTable.dataLength)) != Array(freshLive.matrixBase.prefix(KeymapTable.dataLength)) {
            let patchedM0 = try SafetyValidator.patchMatrixBlock(freshLive: freshLive.matrixBase, desired: staged.matrixBase, layer: .base, transport: mode)
            diffs += try SafetyValidator.validateMatrixDiff(freshLive: freshLive.matrixBase, candidate: patchedM0, layer: .base, transport: mode)
        }
        if Array(staged.matrixFn.prefix(KeymapTable.dataLength)) != Array(freshLive.matrixFn.prefix(KeymapTable.dataLength)) {
            let patchedM1 = try SafetyValidator.patchMatrixBlock(freshLive: freshLive.matrixFn, desired: staged.matrixFn, layer: .fn, transport: mode)
            diffs += try SafetyValidator.validateMatrixDiff(freshLive: freshLive.matrixFn, candidate: patchedM1, layer: .fn, transport: mode)
        }
        return diffs
    }

    /// Commits staged changes safely:
    /// 1. Block Bluetooth writes immediately.
    /// 2. Re-read fresh live state from hardware.
    /// 3. Validate magic trailers & sizes.
    /// 4. Patch ONLY allowlisted fields onto fresh live bytes.
    /// 5. Validate every changed byte against the safety allowlist & Fn/Esc locks.
    /// 6. Short-circuit if nothing actually changed (0 write packets).
    /// 7. Save pre-write timestamped backup before sending any write.
    /// 8. Write changed blocks in safe order (wired palette write commits LED block unchanged).
    /// 9. Wait settle delay and verify byte-for-byte read-back.
    public func commit(
        staged desired: DeviceStateSnapshot,
        onProgress: (@Sendable (Double, String) -> Void)? = nil
    ) async throws -> (snapshot: DeviceStateSnapshot, diffs: [ByteDiff]) {
        let info = try await transport.detectDevice()
        try SafetyValidator.requireWritableTransport(info.transport)

        onProgress?(0.05, "Reading fresh keyboard state…")
        let fresh = try await transport.readSnapshot()
        let mode = fresh.sourceTransport
        try SafetyValidator.requireWritableTransport(mode)

        // Validate structure of fresh live state before touching anything
        try SafetyValidator.validateLedBlockStructure(fresh.ledBlock)
        try SafetyValidator.validatePaletteStructure(fresh.paletteBlock, transport: mode)
        try SafetyValidator.validatePerKeyRGB(fresh.perKeyRGB)
        try SafetyValidator.validateMatrixStructure(fresh.matrixBase, layer: .base, transport: mode)
        try SafetyValidator.validateMatrixStructure(fresh.matrixFn, layer: .fn, transport: mode)

        // Prepare safely patched candidate blocks (never overwrite transport-specific bytes)
        let patchedLed = try SafetyValidator.patchLedBlock(freshLive: fresh.ledBlock, desired: desired.ledBlock)
        let patchedPalette = try SafetyValidator.patchPaletteBlock(freshLive: fresh.paletteBlock, desired: desired.paletteBlock, transport: mode)
        try SafetyValidator.validatePerKeyRGB(desired.perKeyRGB)
        let patchedRGB = desired.perKeyRGB
        let patchedM0 = try SafetyValidator.patchMatrixBlock(freshLive: fresh.matrixBase, desired: desired.matrixBase, layer: .base, transport: mode)
        let patchedM1 = try SafetyValidator.patchMatrixBlock(freshLive: fresh.matrixFn, desired: desired.matrixFn, layer: .fn, transport: mode)

        // Validate every single diff byte
        let ledDiffs = try SafetyValidator.validateLedDiff(freshLive: fresh.ledBlock, candidate: patchedLed)
        let palDiffs = try SafetyValidator.validatePaletteDiff(freshLive: fresh.paletteBlock, candidate: patchedPalette, transport: mode)
        let rgbDiffs = try SafetyValidator.diffPerKeyRGB(freshLive: fresh.perKeyRGB, candidate: patchedRGB)
        let m0Diffs = try SafetyValidator.validateMatrixDiff(freshLive: fresh.matrixBase, candidate: patchedM0, layer: .base, transport: mode)
        let m1Diffs = try SafetyValidator.validateMatrixDiff(freshLive: fresh.matrixFn, candidate: patchedM1, layer: .fn, transport: mode)

        let allDiffs = ledDiffs + palDiffs + rgbDiffs + m0Diffs + m1Diffs
        guard !allDiffs.isEmpty else {
            onProgress?(1.0, "No changes to write.")
            log(.info, "Commit skipped: no allowlisted bytes changed (0 packets sent).")
            return (fresh, [])
        }

        // Save immutable first-read + pre-write backup before any write leaves the app
        try backupStore.saveFactoryBackupIfNeeded(fresh)
        let preWrite = try backupStore.saveBackup(fresh, label: "Pre-write Backup (\(allDiffs.count) change\(allDiffs.count == 1 ? "" : "s"))")
        log(.safety, "Created pre-write backup \(preWrite.id.uuidString.prefix(8)).")

        var wroteLed = false
        var wrotePal = false
        var wroteRGB = false
        var wroteM0 = false
        var wroteM1 = false

        var step = 0
        let totalStepsInt = [palDiffs.isEmpty, rgbDiffs.isEmpty, m0Diffs.isEmpty, m1Diffs.isEmpty, ledDiffs.isEmpty]
            .filter { !$0 }.count + 1
        let totalSteps = Double(totalStepsInt)
        func tick(_ msg: String) {
            step += 1
            onProgress?(min(0.95, Double(step) / max(1.0, totalSteps)), msg)
        }

        if !palDiffs.isEmpty {
            tick("Writing effect palettes…")
            try await transport.writePaletteBlock(patchedPalette)
            wrotePal = true
            // Wired firmware requires re-sending the LED block after a palette write to latch it.
            if mode == .wired && ledDiffs.isEmpty {
                try await transport.writeLedBlock(fresh.ledBlock)
            }
        }
        if !rgbDiffs.isEmpty {
            tick("Writing per-key RGB colors…")
            try await transport.writePerKeyRGB(patchedRGB)
            wroteRGB = true
        }
        if !m0Diffs.isEmpty {
            tick("Writing base keymap…")
            try await transport.writeMatrixBlock(patchedM0, layer: .base)
            wroteM0 = true
        }
        if !m1Diffs.isEmpty {
            tick("Writing Fn keymap…")
            try await transport.writeMatrixBlock(patchedM1, layer: .fn)
            wroteM1 = true
        }
        if !ledDiffs.isEmpty {
            tick("Writing lighting & device settings…")
            try await transport.writeLedBlock(patchedLed)
            wroteLed = true
        }

        // Wait settle delay before byte-for-byte read-back verification
        if settleDelayNs > 0 {
            let delay = mode == .wired ? settleDelayNs : min(settleDelayNs, 80_000_000)
            try await Task.sleep(nanoseconds: delay)
        }

        onProgress?(0.92, "Verifying read-back…")
        let readBack = try await transport.readSnapshot()

        if wroteLed {
            try assertEqual(block: .ledConfig, expected: patchedLed, actual: readBack.ledBlock)
        }
        if wrotePal {
            try assertEqual(block: .palettes, expected: patchedPalette, actual: readBack.paletteBlock)
        }
        if wroteRGB {
            try assertEqual(block: .perKeyRGB, expected: patchedRGB, actual: readBack.perKeyRGB)
        }
        if wroteM0 {
            try assertEqual(block: .matrixBase, expected: patchedM0, actual: readBack.matrixBase)
        }
        if wroteM1 {
            try assertEqual(block: .matrixFn, expected: patchedM1, actual: readBack.matrixFn)
        }

        onProgress?(1.0, "Verified on keyboard.")
        log(.safety, "Commit verified byte-for-byte (\(allDiffs.count) change\(allDiffs.count == 1 ? "" : "s")) via \(mode.rawValue).")
        return (readBack, allDiffs)
    }

    private func assertEqual(block: BlockKind, expected: [UInt8], actual: [UInt8]) throws {
        guard expected.count == actual.count else {
            log(.error, "Read-back length mismatch for \(block.rawValue): expected \(expected.count), got \(actual.count).")
            throw AulaError.invalidBlockLength(block: block, expected: "\(expected.count)", actual: actual.count)
        }
        for i in 0..<expected.count where expected[i] != actual[i] {
            log(.error, String(format: "Read-back mismatch for %@ at 0x%03X (expected 0x%02X, got 0x%02X).", block.rawValue, i, expected[i], actual[i]))
            throw AulaError.readBackMismatch(block: block, firstDiffOffset: i, expected: expected[i], actual: actual[i])
        }
    }
}
