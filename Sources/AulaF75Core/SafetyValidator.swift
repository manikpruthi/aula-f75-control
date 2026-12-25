import Foundation

public enum SafetyValidator {
    // MARK: - Transport Guard

    public static func requireWritableTransport(_ mode: TransportMode) throws {
        guard mode.allowsWrites else {
            throw AulaError.bluetoothWriteForbidden
        }
    }

    // MARK: - LED Config Block Validation & Safe Patching

    public static func validateLedBlockStructure(_ block: [UInt8]) throws {
        guard block.count == LedConfig.length else {
            throw AulaError.invalidBlockLength(block: .ledConfig, expected: "\(LedConfig.length)", actual: block.count)
        }
        guard block[126] == 0x5A, block[127] == 0xA5 else {
            throw AulaError.invalidMagicTrailer(
                block: .ledConfig,
                details: String(format: "Expected 5A A5 trailer at bytes 126–127, found %02X %02X", block[126], block[127])
            )
        }
    }

    public static func isAllowlistedLedOffset(_ offset: Int) -> Bool {
        switch offset {
        case LedConfig.customFlagOffset,
             LedConfig.effectOffset,
             LedConfig.winLockOffset,
             LedConfig.sideLightOffset,
             LedConfig.sleepOffset,
             LedConfig.knobModeOffset,
             LedConfig.osModeOffset:
            return true
        case LedConfig.slotsStartOffset..<LedConfig.slotsEndOffset:
            return true
        default:
            return false
        }
    }

    public static func validateLedDiff(freshLive: [UInt8], candidate: [UInt8]) throws -> [ByteDiff] {
        try validateLedBlockStructure(freshLive)
        try validateLedBlockStructure(candidate)

        var diffs: [ByteDiff] = []
        for offset in 0..<LedConfig.length {
            let oldVal = freshLive[offset]
            let newVal = candidate[offset]
            if oldVal == newVal { continue }

            guard isAllowlistedLedOffset(offset) else {
                let reason = offset == LedConfig.transportSpecificByte14
                    ? "Byte 14 differs between USB wired (0x00) and 2.4 GHz dongle (0x01) and may not be changed"
                    : "Undocumented byte outside verified allowlist"
                throw AulaError.disallowedOffsetModified(block: .ledConfig, offset: offset, reason: reason)
            }

            let desc = try validateLedValue(offset: offset, value: newVal)
            diffs.append(ByteDiff(block: .ledConfig, offset: offset, oldValue: oldVal, newValue: newVal, description: desc))
        }
        return diffs
    }

    private static func validateLedValue(offset: Int, value: UInt8) throws -> String {
        switch offset {
        case LedConfig.customFlagOffset:
            guard value == 0 || value == 1 else {
                throw AulaError.invalidValue(block: .ledConfig, offset: offset, value: value, reason: "Custom mode flag must be 0 or 1")
            }
            return value == 1 ? "Custom mode flag: On" : "Custom mode flag: Off"
        case LedConfig.effectOffset:
            guard LightingEffect.validEffectIDs.contains(value) else {
                throw AulaError.invalidValue(block: .ledConfig, offset: offset, value: value, reason: "Unknown or blank firmware effect ID")
            }
            let name = LightingEffect.effect(for: value)?.name ?? "Effect \(value)"
            return "Active effect → \(name) (#\(value))"
        case LedConfig.winLockOffset:
            guard value == 0 || value == 1 else {
                throw AulaError.invalidValue(block: .ledConfig, offset: offset, value: value, reason: "Win lock must be 0 or 1")
            }
            return value == 1 ? "Win key lock → Locked" : "Win key lock → Unlocked"
        case LedConfig.sideLightOffset:
            guard let mode = SideLightMode(rawValue: value) else {
                throw AulaError.invalidValue(block: .ledConfig, offset: offset, value: value, reason: "Side light mode must be 0–3")
            }
            return "Side light bar → \(mode.title)"
        case LedConfig.sleepOffset:
            guard SleepPreset.allowedUnits.contains(value) else {
                throw AulaError.invalidValue(block: .ledConfig, offset: offset, value: value, reason: "Sleep value not in verified preset list")
            }
            let title = SleepPreset(rawValue: value)?.title ?? "\(Int(value) * 30)s"
            return "Sleep timeout → \(title)"
        case LedConfig.knobModeOffset:
            guard let mode = KnobMode(rawValue: value) else {
                throw AulaError.invalidValue(block: .ledConfig, offset: offset, value: value, reason: "Knob mode must be 0 or 1")
            }
            return "Knob mode → \(mode.title)"
        case LedConfig.osModeOffset:
            guard let mode = OSMode(rawValue: value) else {
                throw AulaError.invalidValue(block: .ledConfig, offset: offset, value: value, reason: "OS mode must be 0–2")
            }
            return "OS mode → \(mode.title)"
        case LedConfig.slotsStartOffset..<LedConfig.slotsEndOffset:
            let rel = offset - LedConfig.slotsStartOffset
            let effectHW = (rel / 2) + 1
            let effName = LightingEffect.effect(for: UInt8(effectHW))?.name ?? "Effect #\(effectHW)"
            if rel % 2 == 0 {
                guard value <= 9 else {
                    throw AulaError.invalidValue(block: .ledConfig, offset: offset, value: value, reason: "Brightness must be 0–9")
                }
                return "\(effName) brightness → \(value)/9"
            } else {
                let speed = (value >> 4) & 0x0F
                let color = value & 0x0F
                guard speed <= 4 else {
                    throw AulaError.invalidValue(block: .ledConfig, offset: offset, value: value, reason: "Speed nibble must be 0–4")
                }
                guard color <= 7 else {
                    throw AulaError.invalidValue(block: .ledConfig, offset: offset, value: value, reason: "Color index must be 0–7")
                }
                let colorLabel = color == 7 ? "Multicolor" : "Swatch \(color + 1)"
                return "\(effName) speed/color → spd \(speed), \(colorLabel)"
            }
        default:
            throw AulaError.disallowedOffsetModified(block: .ledConfig, offset: offset, reason: "Outside allowlist")
        }
    }

    /// Patches only allowlisted LED fields from `desired` onto `freshLive`, preserving
    /// transport-specific bytes (such as byte 14) and all undocumented bytes intact.
    public static func patchLedBlock(freshLive: [UInt8], desired: [UInt8]) throws -> [UInt8] {
        try validateLedBlockStructure(freshLive)
        try validateLedBlockStructure(desired)
        var patched = freshLive
        for offset in 0..<LedConfig.length where isAllowlistedLedOffset(offset) {
            patched[offset] = desired[offset]
        }
        _ = try validateLedDiff(freshLive: freshLive, candidate: patched)
        return patched
    }

    // MARK: - Palette Block Validation & Safe Patching

    public static func validatePaletteStructure(_ block: [UInt8], transport: TransportMode) throws {
        if transport == .wired {
            guard block.count == WiredProtocol.pageLength else {
                throw AulaError.invalidBlockLength(block: .palettes, expected: "\(WiredProtocol.pageLength)", actual: block.count)
            }
            guard block[WiredProtocol.paletteMagicOffset] == 0x5A, block[WiredProtocol.paletteMagicOffset + 1] == 0xA5 else {
                throw AulaError.invalidMagicTrailer(
                    block: .palettes,
                    details: String(
                        format: "Expected 5A A5 at wired palette bytes 506–507, found %02X %02X",
                        block[WiredProtocol.paletteMagicOffset],
                        block[WiredProtocol.paletteMagicOffset + 1]
                    )
                )
            }
        } else {
            guard block.count == DongleProtocol.paletteLength else {
                throw AulaError.invalidBlockLength(block: .palettes, expected: "\(DongleProtocol.paletteLength)", actual: block.count)
            }
        }
    }

    public static func validatePaletteDiff(freshLive: [UInt8], candidate: [UInt8], transport: TransportMode) throws -> [ByteDiff] {
        try validatePaletteStructure(freshLive, transport: transport)
        try validatePaletteStructure(candidate, transport: transport)

        var diffs: [ByteDiff] = []
        for offset in 0..<freshLive.count {
            let oldVal = freshLive[offset]
            let newVal = candidate[offset]
            if oldVal == newVal { continue }
            guard offset < PaletteTable.dataByteCount else {
                throw AulaError.disallowedOffsetModified(block: .palettes, offset: offset, reason: "Palette tail bytes are reserved and must remain unchanged")
            }
            let effectHW = offset / 21
            let colorIdx = (offset % 21) / 3
            let ch = ["R", "G", "B"][offset % 3]
            diffs.append(ByteDiff(block: .palettes, offset: offset, oldValue: oldVal, newValue: newVal, description: "Effect #\(effectHW) swatch \(colorIdx + 1) \(ch)"))
        }
        return diffs
    }

    public static func patchPaletteBlock(freshLive: [UInt8], desired: [UInt8], transport: TransportMode) throws -> [UInt8] {
        try validatePaletteStructure(freshLive, transport: transport)
        guard desired.count >= PaletteTable.dataByteCount else {
            throw AulaError.invalidBlockLength(block: .palettes, expected: "≥ \(PaletteTable.dataByteCount)", actual: desired.count)
        }
        var patched = freshLive
        patched.replaceSubrange(0..<PaletteTable.dataByteCount, with: desired[0..<PaletteTable.dataByteCount])
        _ = try validatePaletteDiff(freshLive: freshLive, candidate: patched, transport: transport)
        return patched
    }

    // MARK: - Per-Key RGB Validation

    public static func validatePerKeyRGB(_ block: [UInt8]) throws {
        guard block.count == PerKeyRGBTable.byteCount else {
            throw AulaError.invalidBlockLength(block: .perKeyRGB, expected: "\(PerKeyRGBTable.byteCount)", actual: block.count)
        }
    }

    public static func diffPerKeyRGB(freshLive: [UInt8], candidate: [UInt8]) throws -> [ByteDiff] {
        try validatePerKeyRGB(freshLive)
        try validatePerKeyRGB(candidate)
        var diffs: [ByteDiff] = []
        for idx in 0..<PerKeyRGBTable.keyCount {
            let oldColor = PerKeyRGBTable.color(in: freshLive, matrixIndex: idx)
            let newColor = PerKeyRGBTable.color(in: candidate, matrixIndex: idx)
            if oldColor != newColor {
                let keyName = F75Layout.byMatrixIndex[idx]?.name ?? "Matrix #\(idx)"
                diffs.append(ByteDiff(
                    block: .perKeyRGB,
                    offset: idx,
                    oldValue: oldColor.r,
                    newValue: newColor.r,
                    description: "\(keyName) RGB \(oldColor.hexString) → \(newColor.hexString)"
                ))
            }
        }
        return diffs
    }

    // MARK: - Keymap Matrix Validation & Safe Patching

    public static func validateMatrixStructure(_ block: [UInt8], layer: KeyLayer, transport: TransportMode) throws {
        let blockKind: BlockKind = layer == .base ? .matrixBase : .matrixFn
        if transport == .wired {
            guard block.count == WiredProtocol.pageLength else {
                throw AulaError.invalidBlockLength(block: blockKind, expected: "\(WiredProtocol.pageLength)", actual: block.count)
            }
            guard block[WiredProtocol.matrixMagicOffset] == 0x5A, block[WiredProtocol.matrixMagicOffset + 1] == 0xA5 else {
                throw AulaError.invalidMagicTrailer(
                    block: blockKind,
                    details: String(
                        format: "Expected 5A A5 at wired matrix bytes 510–511, found %02X %02X",
                        block[WiredProtocol.matrixMagicOffset],
                        block[WiredProtocol.matrixMagicOffset + 1]
                    )
                )
            }
        } else {
            guard block.count == DongleProtocol.matrixLength else {
                throw AulaError.invalidBlockLength(block: blockKind, expected: "\(DongleProtocol.matrixLength)", actual: block.count)
            }
        }
    }

    public static func validateKeyBinding(_ binding: KeyBinding) throws {
        if binding.isDisabled { return }
        switch binding.b0 {
        case 0x00:
            return // Standard key / modifier / two-key combo
        case 0x01:
            guard [0x01, 0x02, 0x03, 0x04, 0x05, 0x08, 0x09].contains(binding.b1) else {
                throw AulaError.invalidKeyBinding(binding, reason: "Unknown mouse button code")
            }
        case 0x02:
            guard binding.b1 == 0x00 else {
                throw AulaError.invalidKeyBinding(binding, reason: "Unexpected consumer/media flags byte")
            }
        case 0x07, 0x08:
            guard F75Layout.knownSafeSpecialBindings.contains(binding) else {
                throw AulaError.invalidKeyBinding(binding, reason: "Unverified special/firmware key code")
            }
        case 0x0D:
            return // Fn key preserved in place
        default:
            throw AulaError.invalidKeyBinding(binding, reason: String(format: "Unsupported binding type 0x%02X", binding.b0))
        }
    }

    public static func validateMatrixDiff(
        freshLive: [UInt8],
        candidate: [UInt8],
        layer: KeyLayer,
        transport: TransportMode
    ) throws -> [ByteDiff] {
        try validateMatrixStructure(freshLive, layer: layer, transport: transport)
        try validateMatrixStructure(candidate, layer: layer, transport: transport)

        let blockKind: BlockKind = layer == .base ? .matrixBase : .matrixFn
        let protected = KeymapTable.protectedIndices(in: freshLive, layer: layer)
        var diffs: [ByteDiff] = []

        for idx in 0..<KeymapTable.keyCount {
            let oldB = KeymapTable.binding(in: freshLive, matrixIndex: idx)
            let newB = KeymapTable.binding(in: candidate, matrixIndex: idx)
            if oldB == newB { continue }

            if let lockReason = protected[idx] {
                throw AulaError.protectedKeyLocked(layer: layer, matrixIndex: idx, reason: lockReason)
            }
            try validateKeyBinding(newB)

            let keyName = F75Layout.byMatrixIndex[idx]?.name ?? "Matrix #\(idx)"
            let oldDesc = F75Layout.describe(oldB).long
            let newDesc = F75Layout.describe(newB).long
            diffs.append(ByteDiff(
                block: blockKind,
                offset: idx * 4,
                oldValue: oldB.b3,
                newValue: newB.b3,
                description: "\(keyName) [\(layer.title)]: \(oldDesc) → \(newDesc)"
            ))
        }

        // Verify tail bytes on wired matrix pages are untouched
        if transport == .wired {
            for offset in KeymapTable.dataLength..<WiredProtocol.pageLength {
                if freshLive[offset] != candidate[offset] {
                    throw AulaError.disallowedOffsetModified(block: blockKind, offset: offset, reason: "Wired matrix trailer bytes may not be modified")
                }
            }
        }
        return diffs
    }

    public static func patchMatrixBlock(
        freshLive: [UInt8],
        desired: [UInt8],
        layer: KeyLayer,
        transport: TransportMode
    ) throws -> [UInt8] {
        try validateMatrixStructure(freshLive, layer: layer, transport: transport)
        guard desired.count >= KeymapTable.dataLength else {
            let blockKind: BlockKind = layer == .base ? .matrixBase : .matrixFn
            throw AulaError.invalidBlockLength(block: blockKind, expected: "≥ \(KeymapTable.dataLength)", actual: desired.count)
        }
        var patched = freshLive
        let protected = KeymapTable.protectedIndices(in: freshLive, layer: layer)
        for idx in 0..<KeymapTable.keyCount {
            let newB = KeymapTable.binding(in: desired, matrixIndex: idx)
            let oldB = KeymapTable.binding(in: freshLive, matrixIndex: idx)
            if newB == oldB { continue }
            if let lockReason = protected[idx] {
                throw AulaError.protectedKeyLocked(layer: layer, matrixIndex: idx, reason: lockReason)
            }
            try validateKeyBinding(newB)
            let off = idx * 4
            patched[off] = newB.b0
            patched[off + 1] = newB.b1
            patched[off + 2] = newB.b2
            patched[off + 3] = newB.b3
        }
        _ = try validateMatrixDiff(freshLive: freshLive, candidate: patched, layer: layer, transport: transport)
        return patched
    }
}
