import Foundation

// MARK: - Command Enums (Strictly Separated by Transport)

/// Verified 2.4 GHz dongle commands (VID 0x3554, PID 0xFA09, Report ID 0x13).
/// Intentionally omits factory reset (0x06), firmware/screen commands (0x0B),
/// and arbitrary memory/unverified opcodes.
public enum DongleCommand: UInt8, Sendable {
    case setMatrix = 0x01
    case setCustomRGB = 0x02
    case setLedConfig = 0x04
    case setPalettes = 0x09

    case getOnline = 0x07
    case getMatrix = 0x41
    case getCustomRGB = 0x42
    case getLedConfig = 0x44
    case getPalettes = 0x49
    case getStatus = 0x4A

    public static let eventReportID: UInt8 = 0x0A
}

/// Verified USB wired commands (VID 0x258A, PID 0x010C, Report ID 0x06, 520B Feature Report).
/// Intentionally omits firmware reads (0x88, 0x8B, 0x8E, 0x91) and arbitrary 0x08 writes.
public enum WiredCommand: UInt8, Sendable {
    case getModelInfo = 0x82
    case getMatrix = 0x83
    case getLedConfig = 0x84
    case getCustomRGB = 0x86
    case getPalettes = 0x8A

    case setMatrix = 0x03
    case setLedConfig = 0x04
    case setCustomRGB = 0x06
    case setPalettes = 0x0A
}

// MARK: - 2.4 GHz Dongle Codec (Report 0x13, 20 bytes)

public enum DongleProtocol {
    public static let vendorID = 0x3554
    public static let productID = 0xFA09
    public static let usagePage = 0xFF02
    public static let usage = 0x02
    public static let reportID: UInt8 = 0x13
    public static let packetLength = 20
    public static let chunkSize = 14
    public static let ledLength = 128
    public static let paletteLength = 490
    public static let paletteDataLength = 483 // 23 * 21
    public static let customRGBLength = 378
    public static let matrixLength = 504 // 126 * 4

    public struct DecodedPacket: Sendable, Equatable {
        public let command: UInt8
        public let totalPackets: Int
        public let index: Int
        public let sub: UInt8
        public let hasErrorBit: Bool
        public let payload: [UInt8]
    }

    public static func checksum(_ bytes: [UInt8]) -> UInt8 {
        precondition(bytes.count >= 19)
        var sum = 0
        for i in 0..<19 { sum += Int(bytes[i]) }
        return UInt8(sum & 0xFF)
    }

    public static func buildPacket(command: UInt8, total: Int, index: Int, sub: UInt8, chunk: [UInt8]) -> [UInt8] {
        precondition(chunk.count <= chunkSize, "Dongle packet payload cannot exceed 14 bytes")
        var packet = [UInt8](repeating: 0, count: packetLength)
        packet[0] = reportID
        packet[1] = command
        packet[2] = UInt8(total & 0x7F)
        packet[3] = UInt8(index & 0xFF)
        packet[4] = ((sub & 0x0F) << 4) | UInt8(chunk.count & 0x0F)
        for (i, byte) in chunk.enumerated() {
            packet[5 + i] = byte
        }
        packet[19] = checksum(packet)
        return packet
    }

    public static func buildReadRequest(command: DongleCommand, sub: UInt8 = 0) -> [UInt8] {
        buildPacket(command: command.rawValue, total: 1, index: 0, sub: sub, chunk: [])
    }

    public static func splitWritePackets(command: DongleCommand, sub: UInt8 = 0, data: [UInt8]) -> [[UInt8]] {
        guard !data.isEmpty else {
            return [buildPacket(command: command.rawValue, total: 1, index: 0, sub: sub, chunk: [])]
        }
        let total = (data.count + chunkSize - 1) / chunkSize
        var packets: [[UInt8]] = []
        packets.reserveCapacity(total)
        for idx in 0..<total {
            let start = idx * chunkSize
            let end = min(start + chunkSize, data.count)
            packets.append(buildPacket(command: command.rawValue, total: total, index: idx, sub: sub, chunk: Array(data[start..<end])))
        }
        return packets
    }

    public static func decodePacket(_ raw: [UInt8]) -> DecodedPacket? {
        var bytes = raw
        if bytes.count == packetLength - 1, bytes.first != reportID {
            bytes.insert(reportID, at: 0)
        }
        guard bytes.count >= packetLength, bytes[0] == reportID else { return nil }
        guard checksum(bytes) == bytes[19] else { return nil }
        let len = min(Int(bytes[4] & 0x0F), chunkSize)
        return DecodedPacket(
            command: bytes[1],
            totalPackets: Int(bytes[2] & 0x7F),
            index: Int(bytes[3]),
            sub: (bytes[4] >> 4) & 0x0F,
            hasErrorBit: (bytes[2] & 0x80) != 0,
            payload: Array(bytes[5..<(5 + len)])
        )
    }

    public struct BatteryStatus: Sendable, Equatable {
        public let percent: Int
        public let isCharging: Bool
        public let rawHex: String
    }

    /// Parses the 0x4A battery query reply (at least 2 payload bytes).
    /// Byte 0 is 1...100 (0 is invalid / not ready); byte 1 bit 0x10 indicates charging cable connected.
    public static func parseBatteryStatus(_ data: [UInt8]) -> BatteryStatus? {
        guard data.count >= 2 else { return nil }
        let level = Int(data[0])
        guard level >= 1 && level <= 100 else { return nil }
        let isCharging = (data[1] & 0x10) != 0
        let rawHex = data.prefix(2).map { String(format: "%02X", $0) }.joined(separator: " ")
        return BatteryStatus(percent: level, isCharging: isCharging, rawHex: rawHex)
    }

    public static func reassemble(packets: [Int: DecodedPacket], expectedTotal: Int) -> [UInt8]? {
        guard expectedTotal > 0 else { return nil }
        var output: [UInt8] = []
        for idx in 0..<expectedTotal {
            guard let pkt = packets[idx], !pkt.hasErrorBit else { return nil }
            output.append(contentsOf: pkt.payload)
        }
        return output
    }
}

// MARK: - USB Wired Codec (Report 0x06, 520 bytes)

public enum WiredProtocol {
    public static let vendorID = 0x258A
    public static let productID = 0x010C
    public static let reportID: UInt8 = 0x06
    public static let reportLength = 520
    public static let headerLength = 8
    public static let pageLength = 512
    public static let ledLength = 128
    public static let customRGBLength = 378
    public static let matrixDataLength = 504
    public static let paletteDataLength = 483
    public static let paletteMagicOffset = 506
    public static let matrixMagicOffset = 510
    public static let modelIDReplyOffset = 13

    public static let supportedModelIDs: [UInt8: String] = [
        0xCD: "AULA F75",
        0xC6: "AULA F75",
    ]

    public static func buildModelInfoRequest() -> [UInt8] {
        var req = [UInt8](repeating: 0, count: reportLength)
        req[0] = reportID
        req[1] = WiredCommand.getModelInfo.rawValue
        req[2] = 0x01
        req[3] = 0x00
        req[4] = 0x01
        req[5] = 0x00
        req[6] = 0x06
        req[7] = 0x00
        return req
    }

    public static func parseModelID(from response: [UInt8]) -> UInt8? {
        guard response.count > modelIDReplyOffset, response[0] == reportID else { return nil }
        return response[modelIDReplyOffset]
    }

    public static func buildReadRequest(command: WiredCommand, sub: UInt8 = 0, length: Int) -> [UInt8] {
        var req = [UInt8](repeating: 0, count: reportLength)
        req[0] = reportID
        req[1] = command.rawValue
        req[2] = sub
        req[3] = 0x00
        req[4] = 0x01
        req[5] = 0x00
        req[6] = UInt8(length & 0xFF)
        req[7] = UInt8((length >> 8) & 0xFF)
        return req
    }

    public static func buildWriteReport(command: WiredCommand, sub: UInt8 = 0, payload: [UInt8]) throws -> [UInt8] {
        guard payload.count <= reportLength - headerLength else {
            throw AulaError.invalidBlockLength(block: .ledConfig, expected: "≤ \(reportLength - headerLength)", actual: payload.count)
        }
        var req = buildReadRequest(command: command, sub: sub, length: payload.count)
        req.replaceSubrange(headerLength..<(headerLength + payload.count), with: payload)
        return req
    }

    public static func extractPayload(from response: [UInt8], command: WiredCommand, sub: UInt8 = 0, length: Int) -> [UInt8]? {
        guard response.count >= headerLength + length else { return nil }
        guard response[0] == reportID, response[1] == command.rawValue, response[2] == sub else { return nil }
        return Array(response[headerLength..<(headerLength + length)])
    }
}

// MARK: - Bluetooth Identifiers (Strictly Read-Only)

public enum BluetoothProtocol {
    public static let vendorID = 0x3554
    public static let productID = 0xFA07
}

// MARK: - Table Helpers (LED Config, Palette, Per-Key RGB, Keymap)

public struct LedConfig: Sendable, Equatable {
    public static let length = 128
    public static let magic: [UInt8] = [0x5A, 0xA5]

    public static let customFlagOffset = 9
    public static let effectOffset = 10
    public static let transportSpecificByte14 = 14
    public static let winLockOffset = 15
    public static let sideLightOffset = 18
    public static let sleepOffset = 24
    public static let knobModeOffset = 26
    public static let osModeOffset = 27
    public static let slotsStartOffset = 58
    public static let slotsEndOffset = 126 // exclusive (34 slots * 2 bytes)

    public var raw: [UInt8]

    public init(raw: [UInt8]) throws {
        guard raw.count == Self.length else {
            throw AulaError.invalidBlockLength(block: .ledConfig, expected: "\(Self.length)", actual: raw.count)
        }
        guard raw[126] == Self.magic[0], raw[127] == Self.magic[1] else {
            throw AulaError.invalidMagicTrailer(block: .ledConfig, details: String(format: "Expected 5A A5 at bytes 126–127, found %02X %02X", raw[126], raw[127]))
        }
        self.raw = raw
    }

    public var customFlag: Bool {
        get { raw[Self.customFlagOffset] != 0 }
        set { raw[Self.customFlagOffset] = newValue ? 1 : 0 }
    }

    public var effectID: UInt8 {
        get { raw[Self.effectOffset] }
        set {
            raw[Self.effectOffset] = newValue
            raw[Self.customFlagOffset] = (newValue == 32 || newValue == 21) ? 1 : 0
        }
    }

    public var winLock: Bool {
        get { raw[Self.winLockOffset] != 0 }
        set { raw[Self.winLockOffset] = newValue ? 1 : 0 }
    }

    public var sideLightMode: SideLightMode {
        get { SideLightMode(rawValue: raw[Self.sideLightOffset]) ?? .off }
        set { raw[Self.sideLightOffset] = newValue.rawValue }
    }

    public var sleepUnits: UInt8 {
        get { raw[Self.sleepOffset] }
        set { raw[Self.sleepOffset] = newValue }
    }

    public var sleepPreset: SleepPreset? {
        get { SleepPreset(rawValue: raw[Self.sleepOffset]) }
        set { if let preset = newValue { raw[Self.sleepOffset] = preset.rawValue } }
    }

    public var knobMode: KnobMode {
        get { KnobMode(rawValue: raw[Self.knobModeOffset]) ?? .media }
        set { raw[Self.knobModeOffset] = newValue.rawValue }
    }

    public var osMode: OSMode {
        get { OSMode(rawValue: raw[Self.osModeOffset]) ?? .windows }
        set { raw[Self.osModeOffset] = newValue.rawValue }
    }

    public func slot(forEffect hwID: UInt8) -> EffectSlot {
        guard hwID >= 1 && hwID <= 34 else {
            return EffectSlot(brightness: 4, speed: 2, colorIndex: 7)
        }
        let offset = Self.slotsStartOffset + 2 * Int(hwID - 1)
        return EffectSlot(brightness: raw[offset], speedAndColorByte: raw[offset + 1])
    }

    public mutating func setSlot(_ slot: EffectSlot, forEffect hwID: UInt8) {
        guard hwID >= 1 && hwID <= 34 else { return }
        let offset = Self.slotsStartOffset + 2 * Int(hwID - 1)
        raw[offset] = min(slot.brightness, 9)
        raw[offset + 1] = slot.speedAndColorByte
    }

    public static func makeDemo(transport: TransportMode = .dongle) -> LedConfig {
        var bytes = [UInt8](repeating: 0, count: length)
        bytes[customFlagOffset] = 0
        bytes[effectOffset] = 6 // Wave
        bytes[11] = 0x20
        bytes[transportSpecificByte14] = transport == .wired ? 0x00 : 0x01
        bytes[winLockOffset] = 0
        bytes[sideLightOffset] = SideLightMode.staticOn.rawValue
        bytes[sleepOffset] = SleepPreset.fiveMinutes.rawValue
        bytes[knobModeOffset] = KnobMode.media.rawValue
        bytes[osModeOffset] = OSMode.macOS.rawValue
        bytes[56] = 0x81
        bytes[57] = 0xF0
        for hw in 1...34 {
            let offset = slotsStartOffset + 2 * (hw - 1)
            bytes[offset] = 7 // brightness 7/9
            bytes[offset + 1] = (2 << 4) | 7 // speed 2, multicolor
        }
        bytes[slotsStartOffset + 2 * (1 - 1) + 1] = (0 << 4) | 5 // static: cyan
        bytes[slotsStartOffset + 2 * (6 - 1) + 1] = (2 << 4) | 7 // wave: multicolor
        bytes[126] = 0x5A
        bytes[127] = 0xA5
        return try! LedConfig(raw: bytes)
    }
}

public enum PaletteTable {
    public static let paletteCount = 23
    public static let colorsPerPalette = 7
    public static let dataByteCount = paletteCount * colorsPerPalette * 3 // 483
    public static let dongleLength = 490
    public static let wiredLength = 512

    public static let factoryColors: [KeyRGB] = [
        KeyRGB(r: 255, g: 0, b: 0),     // 0 red
        KeyRGB(r: 0, g: 255, b: 0),     // 1 green
        KeyRGB(r: 0, g: 0, b: 255),     // 2 blue
        KeyRGB(r: 255, g: 255, b: 0),   // 3 yellow
        KeyRGB(r: 255, g: 0, b: 255),   // 4 purple
        KeyRGB(r: 0, g: 255, b: 255),   // 5 cyan
        KeyRGB(r: 255, g: 255, b: 255), // 6 white
    ]

    public static func offset(effect hwID: UInt8, colorIndex: Int) -> Int? {
        guard Int(hwID) < paletteCount, colorIndex >= 0, colorIndex < colorsPerPalette else { return nil }
        return Int(hwID) * colorsPerPalette * 3 + colorIndex * 3
    }

    public static func color(in block: [UInt8], effect hwID: UInt8, colorIndex: Int) -> KeyRGB {
        guard let off = offset(effect: hwID, colorIndex: colorIndex), off + 2 < block.count else {
            return .white
        }
        return KeyRGB(r: block[off], g: block[off + 1], b: block[off + 2])
    }

    public static func settingColor(_ color: KeyRGB, in block: [UInt8], effect hwID: UInt8, colorIndex: Int) -> [UInt8] {
        guard let off = offset(effect: hwID, colorIndex: colorIndex), off + 2 < block.count else {
            return block
        }
        var copy = block
        copy[off] = color.r
        copy[off + 1] = color.g
        copy[off + 2] = color.b
        return copy
    }

    public static func makeDemo(transport: TransportMode = .dongle) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: transport == .wired ? wiredLength : dongleLength)
        for hw in 0..<paletteCount {
            for idx in 0..<colorsPerPalette {
                let off = hw * colorsPerPalette * 3 + idx * 3
                let c = factoryColors[idx]
                bytes[off] = c.r
                bytes[off + 1] = c.g
                bytes[off + 2] = c.b
            }
        }
        if transport == .wired {
            bytes[506] = 0x5A
            bytes[507] = 0xA5
            bytes[509] = 0x10
        } else {
            let tail: [UInt8] = [0x03, 0x00, 0x00, 0x00, 0x00, 0xCD, 0x01]
            bytes.replaceSubrange(483..<490, with: tail)
        }
        return bytes
    }
}

public enum PerKeyRGBTable {
    public static let keyCount = 126
    public static let byteCount = keyCount * 3 // 378 planar: R[126], G[126], B[126]

    public static func color(in block: [UInt8], matrixIndex: Int) -> KeyRGB {
        guard block.count == byteCount, matrixIndex >= 0, matrixIndex < keyCount else { return .black }
        return KeyRGB(r: block[matrixIndex], g: block[keyCount + matrixIndex], b: block[2 * keyCount + matrixIndex])
    }

    public static func settingColor(_ color: KeyRGB, in block: [UInt8], matrixIndex: Int) -> [UInt8] {
        guard block.count == byteCount, matrixIndex >= 0, matrixIndex < keyCount else { return block }
        var copy = block
        copy[matrixIndex] = color.r
        copy[keyCount + matrixIndex] = color.g
        copy[2 * keyCount + matrixIndex] = color.b
        return copy
    }

    public static func makeDemo() -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: byteCount)
        let span = F75Layout.totalWidth
        for key in F75Layout.keys {
            let t = max(0, min(1, (key.x + key.width / 2 - F75Layout.minX) / span))
            let color = hsvToRGB(h: t * 0.78, s: 0.85, v: 1.0)
            bytes[key.matrixIndex] = color.r
            bytes[keyCount + key.matrixIndex] = color.g
            bytes[2 * keyCount + key.matrixIndex] = color.b
        }
        return bytes
    }

    public static func hsvToRGB(h: Double, s: Double, v: Double) -> KeyRGB {
        let hue = (h.truncatingRemainder(dividingBy: 1.0) + 1.0).truncatingRemainder(dividingBy: 1.0) * 6.0
        let i = Int(floor(hue))
        let f = hue - Double(i)
        let p = v * (1.0 - s)
        let q = v * (1.0 - f * s)
        let t = v * (1.0 - (1.0 - f) * s)
        let (r, g, b): (Double, Double, Double) = switch i % 6 {
        case 0: (v, t, p)
        case 1: (q, v, p)
        case 2: (p, v, t)
        case 3: (p, q, v)
        case 4: (t, p, v)
        default: (v, p, q)
        }
        return KeyRGB(
            r: UInt8(max(0, min(255, (r * 255).rounded()))),
            g: UInt8(max(0, min(255, (g * 255).rounded()))),
            b: UInt8(max(0, min(255, (b * 255).rounded())))
        )
    }
}

public enum KeymapTable {
    public static let keyCount = 126
    public static let dataLength = 504 // 126 * 4
    public static let wiredPageLength = 512

    public static func binding(in block: [UInt8], matrixIndex: Int) -> KeyBinding {
        let offset = matrixIndex * 4
        guard matrixIndex >= 0, matrixIndex < keyCount, offset + 3 < block.count else {
            return .disabled
        }
        return KeyBinding(block[offset], block[offset + 1], block[offset + 2], block[offset + 3])
    }

    public static func settingBinding(_ binding: KeyBinding, in block: [UInt8], matrixIndex: Int) -> [UInt8] {
        let offset = matrixIndex * 4
        guard matrixIndex >= 0, matrixIndex < keyCount, offset + 3 < block.count else {
            return block
        }
        var copy = block
        copy[offset] = binding.b0
        copy[offset + 1] = binding.b1
        copy[offset + 2] = binding.b2
        copy[offset + 3] = binding.b3
        return copy
    }

    /// Scans the live matrix dynamically so both board revisions (Fn at 53 or 59) are protected.
    public static func protectedIndices(in liveBlock: [UInt8], layer: KeyLayer) -> [Int: String] {
        var protected: [Int: String] = [:]
        for idx in 0..<keyCount {
            let b = binding(in: liveBlock, matrixIndex: idx)
            if b.isFnKey {
                protected[idx] = "Fn layer key cannot be overwritten."
            } else if layer == .base && idx == 0 && b.isEscKey {
                protected[idx] = "Esc key on Base Layer is locked for safety."
            } else if layer == .fn && b.isFactoryResetCombo {
                protected[idx] = "Hardware factory-reset shortcut (Fn+Esc) is locked so you can always recover."
            }
        }
        return protected
    }
}
