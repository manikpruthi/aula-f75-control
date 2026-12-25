import Foundation
import Testing
@testable import AulaF75Core

private func makeTempBackupStore() throws -> (BackupStore, URL) {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("AulaF75Tests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return (BackupStore(directoryURL: dir), dir)
}

@Suite("Protocol Codec")
struct ProtocolCodecTests {
    @Test("Dongle 20-byte packet checksum and round-trip reassembly")
    func donglePacketRoundTrip() {
        let payload = (0..<128).map { UInt8($0) }
        let packets = DongleProtocol.splitWritePackets(command: .setLedConfig, sub: 0, data: payload)
        #expect(packets.count == 10) // ceil(128 / 14) = 10
        for (idx, pkt) in packets.enumerated() {
            #expect(pkt.count == 20)
            #expect(pkt[0] == 0x13)
            #expect(pkt[1] == DongleCommand.setLedConfig.rawValue)
            #expect(pkt[2] == 10)
            #expect(pkt[3] == UInt8(idx))
            #expect(DongleProtocol.checksum(pkt) == pkt[19])
        }

        // Decode with report ID stripped (as macOS IOKit sometimes delivers)
        var decodedMap: [Int: DongleProtocol.DecodedPacket] = [:]
        for pkt in packets {
            let stripped = Array(pkt.dropFirst())
            let decoded = DongleProtocol.decodePacket(stripped)
            #expect(decoded != nil)
            if let decoded { decodedMap[decoded.index] = decoded }
        }
        let reassembled = DongleProtocol.reassemble(packets: decodedMap, expectedTotal: 10)
        #expect(reassembled == payload)
    }

    @Test("Dongle decoder rejects bad checksum and error bit")
    func dongleRejectsBadChecksumAndError() {
        var bad = DongleProtocol.buildReadRequest(command: .getLedConfig)
        bad[19] ^= 0xFF
        #expect(DongleProtocol.decodePacket(bad) == nil)

        var errPkt = DongleProtocol.buildPacket(command: DongleCommand.getLedConfig.rawValue, total: 1, index: 0, sub: 0, chunk: [1, 2])
        errPkt[2] |= 0x80
        errPkt[19] = DongleProtocol.checksum(errPkt)
        let decoded = DongleProtocol.decodePacket(errPkt)
        #expect(decoded?.hasErrorBit == true)
        if let decoded {
            #expect(DongleProtocol.reassemble(packets: [0: decoded], expectedTotal: 1) == nil)
        }
    }

    @Test("Wired 520-byte framing and model ID detection")
    func wiredFraming() throws {
        let req = WiredProtocol.buildReadRequest(command: .getLedConfig, sub: 0, length: 128)
        #expect(req.count == 520)
        #expect(Array(req[0..<8]) == [0x06, 0x84, 0x00, 0x00, 0x01, 0x00, 0x80, 0x00])

        var modelReply = [UInt8](repeating: 0, count: 520)
        modelReply[0] = 0x06
        modelReply[13] = 0xCD
        #expect(WiredProtocol.parseModelID(from: modelReply) == 0xCD)
        #expect(WiredProtocol.supportedModelIDs[0xCD] == "AULA F75")
        #expect(WiredProtocol.supportedModelIDs[0xC6] == "AULA F75")
        #expect(WiredProtocol.supportedModelIDs[0xFF] == nil)

        let writePayload = [UInt8](repeating: 0xAA, count: 128)
        let writeReport = try WiredProtocol.buildWriteReport(command: .setLedConfig, sub: 0, payload: writePayload)
        #expect(writeReport.count == 520)
        #expect(Array(writeReport[0..<8]) == [0x06, 0x04, 0x00, 0x00, 0x01, 0x00, 0x80, 0x00])
        #expect(WiredProtocol.extractPayload(from: writeReport, command: .setLedConfig, sub: 0, length: 128) == writePayload)
    }

    @Test("Dongle 0x4A battery status parsing validates length, range, and charging bit")
    func dongleBatteryParsing() {
        let full = DongleProtocol.parseBatteryStatus([0x64, 0x01])
        #expect(full?.percent == 100)
        #expect(full?.isCharging == false)
        #expect(full?.rawHex == "64 01")

        let charging = DongleProtocol.parseBatteryStatus([0x4B, 0x11])
        #expect(charging?.percent == 75)
        #expect(charging?.isCharging == true)
        #expect(charging?.rawHex == "4B 11")

        #expect(DongleProtocol.parseBatteryStatus([0x00, 0x01]) == nil) // 0% is invalid
        #expect(DongleProtocol.parseBatteryStatus([0x65, 0x01]) == nil) // >100% is invalid
        #expect(DongleProtocol.parseBatteryStatus([0x50]) == nil)       // requires >= 2 bytes
    }

    @Test("Snapshot encodes compact Base64 and decodes legacy byte arrays")
    func snapshotBase64AndLegacyJSON() throws {
        let original = DeviceStateSnapshot(
            capturedAt: Date(timeIntervalSince1970: 1_700_000_000),
            sourceTransport: .dongle,
            deviceModel: "AULA F75",
            ledBlock: LedConfig.makeDemo(transport: .dongle).raw,
            paletteBlock: PaletteTable.makeDemo(transport: .dongle),
            perKeyRGB: PerKeyRGBTable.makeDemo(),
            matrixBase: F75Layout.makeDemoBaseMatrix(count: 504),
            matrixFn: F75Layout.makeDemoFnMatrix(count: 504)
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let compactData = try encoder.encode(original)
        let compactText = String(decoding: compactData, as: UTF8.self)
        #expect(compactData.count < 5_000) // ~2.7 KB instead of ~19 KB
        #expect(!compactText.contains("\"ledBlock\":["))

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let roundTripped = try decoder.decode(DeviceStateSnapshot.self, from: compactData)
        #expect(roundTripped == original)

        // Legacy [UInt8] JSON array compatibility
        let legacyDict: [String: Any] = [
            "capturedAt": "2026-12-26T00:00:00Z",
            "sourceTransport": "2.4 GHz Dongle",
            "deviceModel": "AULA F75",
            "ledBlock": original.ledBlock.map { Int($0) },
            "paletteBlock": original.paletteBlock.map { Int($0) },
            "perKeyRGB": original.perKeyRGB.map { Int($0) },
            "matrixBase": original.matrixBase.map { Int($0) },
            "matrixFn": original.matrixFn.map { Int($0) },
        ]
        let legacyData = try JSONSerialization.data(withJSONObject: legacyDict)
        let legacyDecoded = try decoder.decode(DeviceStateSnapshot.self, from: legacyData)
        #expect(legacyDecoded.ledBlock == original.ledBlock)
        #expect(legacyDecoded.matrixBase == original.matrixBase)
    }

    @Test("Forbidden opcodes do not exist in command enums")
    func noForbiddenOpcodes() {
        #expect(DongleCommand(rawValue: 0x06) == nil) // Wireless factory reset excluded
        #expect(DongleCommand(rawValue: 0x0B) == nil) // Screen / firmware excluded
        #expect(WiredCommand(rawValue: 0x88) == nil)  // Wired firmware read excluded
        #expect(WiredCommand(rawValue: 0x8B) == nil)  // Wired firmware read excluded
        #expect(WiredCommand(rawValue: 0x8E) == nil)  // Wired firmware read excluded
        #expect(WiredCommand(rawValue: 0x91) == nil)  // Wired firmware read excluded
        #expect(WiredCommand(rawValue: 0x08) == nil)  // Arbitrary memory write excluded
    }
}

@Suite("Safety Guards & KeyboardController")
struct SafetyGuardsTests {
    @Test("Bluetooth LE refuses every write with zero packets sent")
    func bluetoothRefusesAllWrites() async throws {
        let (store, dir) = try makeTempBackupStore()
        defer { try? FileManager.default.removeItem(at: dir) }

        let mock = MockHIDTransport(mode: .bluetooth)
        let controller = KeyboardController(transport: mock, backupStore: store, settleDelayMilliseconds: 0)

        var staged = try await controller.readLiveState()
        staged.ledBlock[LedConfig.osModeOffset] = OSMode.windows.rawValue

        await #expect(throws: AulaError.bluetoothWriteForbidden) {
            try await controller.commit(staged: staged)
        }
        await #expect(throws: AulaError.bluetoothWriteForbidden) {
            try await mock.writeLedBlock(staged.ledBlock)
        }
        await #expect(throws: AulaError.bluetoothWriteForbidden) {
            try await mock.writePaletteBlock(staged.paletteBlock)
        }
        await #expect(throws: AulaError.bluetoothWriteForbidden) {
            try await mock.writePerKeyRGB(staged.perKeyRGB)
        }
        await #expect(throws: AulaError.bluetoothWriteForbidden) {
            try await mock.writeMatrixBlock(staged.matrixBase, layer: .base)
        }
        #expect(await mock.writeHistory.isEmpty)
    }

    @Test("LED validator enforces 5A A5 trailer and rejects byte 14 or unknown offsets")
    func ledAllowlistAndMagic() throws {
        let live = LedConfig.makeDemo(transport: .wired).raw
        var badMagic = live
        badMagic[127] = 0x00
        #expect(throws: AulaError.self) {
            try SafetyValidator.validateLedBlockStructure(badMagic)
        }

        // Byte 14 is transport-specific and blocked
        var badByte14 = live
        badByte14[LedConfig.transportSpecificByte14] = 0x01
        #expect(throws: AulaError.self) {
            try SafetyValidator.validateLedDiff(freshLive: live, candidate: badByte14)
        }

        // Undocumented byte 33 is blocked
        var badUnknown = live
        badUnknown[33] = 0x42
        #expect(throws: AulaError.self) {
            try SafetyValidator.validateLedDiff(freshLive: live, candidate: badUnknown)
        }

        // Invalid sleep value (e.g. 5 = 150s, not in presets) is blocked
        var badSleep = live
        badSleep[LedConfig.sleepOffset] = 5
        #expect(throws: AulaError.self) {
            try SafetyValidator.validateLedDiff(freshLive: live, candidate: badSleep)
        }

        // Invalid effect ID (e.g. 9 is blank) is blocked
        var badEffect = live
        badEffect[LedConfig.effectOffset] = 9
        #expect(throws: AulaError.self) {
            try SafetyValidator.validateLedDiff(freshLive: live, candidate: badEffect)
        }

        // Valid change passes
        var good = live
        good[LedConfig.sleepOffset] = SleepPreset.tenMinutes.rawValue
        good[LedConfig.knobModeOffset] = KnobMode.lighting.rawValue
        let diffs = try SafetyValidator.validateLedDiff(freshLive: live, candidate: good)
        #expect(diffs.count == 2)
    }

    @Test("Dynamic Fn, Esc, and Fn+Esc protection works on both board revisions (53 and 59)")
    func protectedKeysLocked() throws {
        // Revision A: Fn at index 59 (demo default)
        let baseA = F75Layout.makeDemoBaseMatrix(count: 504)
        var modifiedFn59 = baseA
        modifiedFn59 = KeymapTable.settingBinding(KeyBinding(0, 0, 0, 0x04), in: modifiedFn59, matrixIndex: 59)
        #expect(throws: AulaError.self) {
            try SafetyValidator.validateMatrixDiff(freshLive: baseA, candidate: modifiedFn59, layer: .base, transport: .dongle)
        }

        // Revision B: Fn at index 53
        var baseB = F75Layout.makeDemoBaseMatrix(count: 504)
        baseB = KeymapTable.settingBinding(KeyBinding(0x0D, 0, 0, 0), in: baseB, matrixIndex: 53)
        baseB = KeymapTable.settingBinding(KeyBinding(0, 0x40, 0, 0), in: baseB, matrixIndex: 59)
        let modifiedFn53 = KeymapTable.settingBinding(KeyBinding(0, 0, 0, 0x04), in: baseB, matrixIndex: 53)
        #expect(throws: AulaError.self) {
            try SafetyValidator.validateMatrixDiff(freshLive: baseB, candidate: modifiedFn53, layer: .base, transport: .dongle)
        }

        // Esc locked on base layer
        let modifiedEsc = KeymapTable.settingBinding(KeyBinding(0, 0, 0, 0x04), in: baseA, matrixIndex: 0)
        #expect(throws: AulaError.self) {
            try SafetyValidator.validateMatrixDiff(freshLive: baseA, candidate: modifiedEsc, layer: .base, transport: .dongle)
        }

        // Fn+Esc factory reset combo locked on Fn layer
        let fnLayer = F75Layout.makeDemoFnMatrix(count: 504)
        let modifiedReset = KeymapTable.settingBinding(KeyBinding(0, 0, 0, 0x29), in: fnLayer, matrixIndex: 0)
        #expect(throws: AulaError.self) {
            try SafetyValidator.validateMatrixDiff(freshLive: fnLayer, candidate: modifiedReset, layer: .fn, transport: .dongle)
        }

        // Unverified special opcode rejected
        let unsafeSpecial = KeymapTable.settingBinding(KeyBinding(0x07, 0x00, 0x00, 0xEE), in: baseA, matrixIndex: 85)
        #expect(throws: AulaError.self) {
            try SafetyValidator.validateMatrixDiff(freshLive: baseA, candidate: unsafeSpecial, layer: .base, transport: .dongle)
        }

        // Safe remap on Del key (index 85) passes
        let safeRemap = KeymapTable.settingBinding(KeyBinding(0x02, 0x00, 0x00, 0xE2), in: baseA, matrixIndex: 85)
        let diffs = try SafetyValidator.validateMatrixDiff(freshLive: baseA, candidate: safeRemap, layer: .base, transport: .dongle)
        #expect(diffs.count == 1)
    }

    @Test("Wired palette write checks 5A A5 at 506, preserves tail, and commits unchanged LED block")
    func wiredPaletteCommit() async throws {
        let (store, dir) = try makeTempBackupStore()
        defer { try? FileManager.default.removeItem(at: dir) }

        let mock = MockHIDTransport(mode: .wired)
        let controller = KeyboardController(transport: mock, backupStore: store, settleDelayMilliseconds: 0)

        var staged = try await controller.readLiveState()
        staged.paletteBlock = PaletteTable.settingColor(KeyRGB(r: 12, g: 34, b: 56), in: staged.paletteBlock, effect: 1, colorIndex: 0)

        let (result, diffs) = try await controller.commit(staged: staged)
        #expect(diffs.count == 3)
        #expect(PaletteTable.color(in: result.paletteBlock, effect: 1, colorIndex: 0) == KeyRGB(r: 12, g: 34, b: 56))
        // Wired palette write must be followed by an unchanged LED block commit
        let history = await mock.writeHistory
        #expect(history.map(\.block) == [.palettes, .ledConfig])
    }

    @Test("No-op commit sends zero write packets")
    func noOpCommitSendsNothing() async throws {
        let (store, dir) = try makeTempBackupStore()
        defer { try? FileManager.default.removeItem(at: dir) }

        let mock = MockHIDTransport(mode: .dongle)
        let controller = KeyboardController(transport: mock, backupStore: store, settleDelayMilliseconds: 0)
        let live = try await controller.readLiveState()
        let (_, diffs) = try await controller.commit(staged: live)
        #expect(diffs.isEmpty)
        #expect(await mock.writeHistory.isEmpty)
    }

    @Test("Read-back mismatch throws AulaError.readBackMismatch and records audit error")
    func readBackMismatchDetected() async throws {
        let (store, dir) = try makeTempBackupStore()
        defer { try? FileManager.default.removeItem(at: dir) }

        let mock = MockHIDTransport(mode: .dongle)
        let controller = KeyboardController(transport: mock, backupStore: store, settleDelayMilliseconds: 0)
        var staged = try await controller.readLiveState()
        staged.ledBlock[LedConfig.effectOffset] = 12
        await mock.setLedBlockDirectly(staged.ledBlock.enumerated().map { $0.offset == LedConfig.effectOffset ? 6 : $0.element })
        // Inject read-back corruption ONLY on the verification read after writing
        await mock.corruptReadBackAfterWrite(.ledConfig)

        await #expect(throws: AulaError.self) {
            try await controller.commit(staged: staged)
        }
        let logs = await controller.auditLog
        #expect(logs.contains(where: { $0.level == .error }))
    }

    @Test("Cross-transport backup restore preserves live byte 14 and creates auto-backup")
    func crossTransportSafeRestore() async throws {
        let (store, dir) = try makeTempBackupStore()
        defer { try? FileManager.default.removeItem(at: dir) }

        let mock = MockHIDTransport(mode: .dongle)
        let controller = KeyboardController(transport: mock, backupStore: store, settleDelayMilliseconds: 0)

        // First read on dongle (byte 14 == 0x01) creates immutable factory backup
        var dongleSnap = try await controller.readLiveState()
        #expect(store.hasFactoryBackup())
        #expect(dongleSnap.ledBlock[LedConfig.transportSpecificByte14] == 0x01)
        dongleSnap.ledBlock[LedConfig.sideLightOffset] = SideLightMode.breathing.rawValue

        // Switch keyboard to wired mode (byte 14 == 0x00)
        await mock.setTransport(.wired)
        let (committed, _) = try await controller.commit(staged: dongleSnap)
        #expect(committed.ledBlock[LedConfig.transportSpecificByte14] == 0x00) // Preserved wired byte 14!
        #expect(committed.ledBlock[LedConfig.sideLightOffset] == SideLightMode.breathing.rawValue)
        #expect(store.listBackups().count == 2) // Factory + pre-write backup
    }
}

extension MockHIDTransport {
    func corruptReadBackAfterWrite(_ kind: BlockKind?) {
        self.corruptAfterWrite = kind
    }
}
