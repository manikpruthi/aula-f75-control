import Foundation

// MARK: - Transport & Device Info

public enum TransportMode: String, Codable, Sendable, CaseIterable {
    case wired = "USB Wired"
    case dongle = "2.4 GHz Dongle"
    case bluetooth = "Bluetooth LE"

    public var allowsWrites: Bool {
        switch self {
        case .wired, .dongle: return true
        case .bluetooth: return false
        }
    }

    public var shortLabel: String {
        switch self {
        case .wired: return "USB"
        case .dongle: return "2.4 GHz"
        case .bluetooth: return "Bluetooth"
        }
    }

    public var symbolName: String {
        switch self {
        case .wired: return "cable.connector"
        case .dongle: return "dot.radiowaves.left.and.right"
        case .bluetooth: return "wave.3.right"
        }
    }
}

public struct DeviceInfo: Codable, Sendable, Equatable {
    public let vendorID: Int
    public let productID: Int
    public let productName: String
    public let transport: TransportMode
    public let firmwareVersion: Int
    public let modelID: UInt8?
    public let modelName: String
    public let isOnline: Bool
    public let batteryPercent: Int?
    public let isCharging: Bool?
    public let rawBatteryHex: String?

    public init(
        vendorID: Int,
        productID: Int,
        productName: String,
        transport: TransportMode,
        firmwareVersion: Int = 0,
        modelID: UInt8? = nil,
        modelName: String = "AULA F75",
        isOnline: Bool = true,
        batteryPercent: Int? = nil,
        isCharging: Bool? = nil,
        rawBatteryHex: String? = nil
    ) {
        self.vendorID = vendorID
        self.productID = productID
        self.productName = productName
        self.transport = transport
        self.firmwareVersion = firmwareVersion
        self.modelID = modelID
        self.modelName = modelName
        self.isOnline = isOnline
        self.batteryPercent = batteryPercent
        self.isCharging = isCharging
        self.rawBatteryHex = rawBatteryHex
    }

    public var vidPidHex: String {
        String(format: "%04X:%04X", vendorID, productID)
    }
}

// MARK: - Lighting & Hardware Settings

public struct KeyRGB: Codable, Sendable, Equatable, Hashable {
    public var r: UInt8
    public var g: UInt8
    public var b: UInt8

    public init(r: UInt8, g: UInt8, b: UInt8) {
        self.r = r
        self.g = g
        self.b = b
    }

    public static let black = KeyRGB(r: 0, g: 0, b: 0)
    public static let white = KeyRGB(r: 255, g: 255, b: 255)

    public var hexString: String {
        String(format: "#%02X%02X%02X", r, g, b)
    }

    public init?(hex: String) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else { return nil }
        self.r = UInt8((value >> 16) & 0xFF)
        self.g = UInt8((value >> 8) & 0xFF)
        self.b = UInt8(value & 0xFF)
    }

    public var isDark: Bool {
        r < 3 && g < 3 && b < 3
    }

    public var relativeLuminance: Double {
        0.299 * Double(r) + 0.587 * Double(g) + 0.114 * Double(b)
    }
}

public struct LightingEffect: Sendable, Equatable, Identifiable {
    public let hwID: UInt8
    public let name: String
    public let summary: String
    public let supportsSpeed: Bool
    public let supportsColor: Bool
    public let supportsMulticolor: Bool
    public let isCustomPerKey: Bool
    public let isOff: Bool
    public let symbolName: String

    public var id: UInt8 { hwID }

    public init(
        hwID: UInt8,
        name: String,
        summary: String,
        supportsSpeed: Bool,
        supportsColor: Bool,
        supportsMulticolor: Bool,
        isCustomPerKey: Bool = false,
        isOff: Bool = false,
        symbolName: String = "lightbulb.fill"
    ) {
        self.hwID = hwID
        self.name = name
        self.summary = summary
        self.supportsSpeed = supportsSpeed
        self.supportsColor = supportsColor
        self.supportsMulticolor = supportsMulticolor
        self.isCustomPerKey = isCustomPerKey
        self.isOff = isOff
        self.symbolName = symbolName
    }

    public static let allEffects: [LightingEffect] = [
        LightingEffect(hwID: 0, name: "Off", summary: "Turn off key backlight", supportsSpeed: false, supportsColor: false, supportsMulticolor: false, isOff: true, symbolName: "lightbulb.slash"),
        LightingEffect(hwID: 1, name: "Static", summary: "Solid single color across all keys", supportsSpeed: false, supportsColor: true, supportsMulticolor: true, symbolName: "sun.max.fill"),
        LightingEffect(hwID: 2, name: "Breathing", summary: "Smoothly fades in and out", supportsSpeed: true, supportsColor: true, supportsMulticolor: true, symbolName: "wind"),
        LightingEffect(hwID: 3, name: "Spectrum", summary: "Multicolor cycling breath", supportsSpeed: true, supportsColor: false, supportsMulticolor: false, symbolName: "rainbow"),
        LightingEffect(hwID: 4, name: "Ripple Row", summary: "Spreads along the pressed row", supportsSpeed: true, supportsColor: true, supportsMulticolor: true, symbolName: "arrow.left.and.right"),
        LightingEffect(hwID: 5, name: "Raindrops", summary: "Random soft droplets of light", supportsSpeed: true, supportsColor: true, supportsMulticolor: true, symbolName: "drop.fill"),
        LightingEffect(hwID: 6, name: "Wave", summary: "Slow horizontal color wave", supportsSpeed: true, supportsColor: true, supportsMulticolor: true, symbolName: "water.waves"),
        LightingEffect(hwID: 7, name: "Ripple", summary: "Expands across the whole board", supportsSpeed: true, supportsColor: true, supportsMulticolor: true, symbolName: "dot.radiowaves.left.and.right"),
        LightingEffect(hwID: 8, name: "Twinkle", summary: "Random keys sparkle on and off", supportsSpeed: true, supportsColor: true, supportsMulticolor: true, symbolName: "sparkles"),
        LightingEffect(hwID: 10, name: "Snake", summary: "Light trail snakes across rows", supportsSpeed: true, supportsColor: true, supportsMulticolor: true, symbolName: "scribble.variable"),
        LightingEffect(hwID: 11, name: "Neon Stream", summary: "Flowing left-to-right stream", supportsSpeed: true, supportsColor: true, supportsMulticolor: true, symbolName: "waveform"),
        LightingEffect(hwID: 12, name: "Reactive", summary: "Lights up each key as you type", supportsSpeed: true, supportsColor: true, supportsMulticolor: true, symbolName: "keyboard.badge.ellipsis"),
        LightingEffect(hwID: 13, name: "Center Wave", summary: "Radiates from the center outward", supportsSpeed: true, supportsColor: true, supportsMulticolor: true, symbolName: "arrow.up.left.and.arrow.down.right"),
        LightingEffect(hwID: 15, name: "Rainbow Wheel", summary: "Rotating full-spectrum wheel", supportsSpeed: true, supportsColor: false, supportsMulticolor: false, symbolName: "circle.hexagongrid.fill"),
        LightingEffect(hwID: 16, name: "Waterfall", summary: "Cascading multicolor curtain", supportsSpeed: true, supportsColor: false, supportsMulticolor: false, symbolName: "arrow.down.to.line"),
        LightingEffect(hwID: 17, name: "Center Flash", summary: "Fast burst from the center", supportsSpeed: true, supportsColor: true, supportsMulticolor: true, symbolName: "bolt.fill"),
        LightingEffect(hwID: 32, name: "Custom Per-Key", summary: "Shows your custom per-key RGB map", supportsSpeed: false, supportsColor: false, supportsMulticolor: false, isCustomPerKey: true, symbolName: "paintpalette.fill"),
    ]

    public static let validEffectIDs: Set<UInt8> = {
        var ids = Set(allEffects.map(\.hwID))
        ids.insert(21) // Alternate firmware custom-effect ID (read-compatible)
        return ids
    }()

    public static func effect(for hwID: UInt8) -> LightingEffect? {
        if hwID == 21 {
            return allEffects.first(where: { $0.hwID == 32 })
        }
        return allEffects.first(where: { $0.hwID == hwID })
    }
}

public struct EffectSlot: Codable, Sendable, Equatable {
    public var brightness: UInt8 // 0...9
    public var speed: UInt8      // 0...4
    public var colorIndex: UInt8 // 0...6 palette, 7 multicolor

    public init(brightness: UInt8, speed: UInt8, colorIndex: UInt8) {
        self.brightness = min(brightness, 9)
        self.speed = min(speed, 4)
        self.colorIndex = min(colorIndex, 7)
    }

    public var speedAndColorByte: UInt8 {
        ((speed & 0x0F) << 4) | (colorIndex & 0x0F)
    }

    public init(brightness: UInt8, speedAndColorByte: UInt8) {
        self.brightness = brightness
        self.speed = (speedAndColorByte >> 4) & 0x0F
        self.colorIndex = speedAndColorByte & 0x0F
    }
}

public enum SideLightMode: UInt8, Codable, Sendable, CaseIterable, Identifiable {
    case off = 0
    case fill = 1
    case breathing = 2
    case staticOn = 3

    public var id: UInt8 { rawValue }
    public var title: String {
        switch self {
        case .off: return "Off"
        case .fill: return "Fill"
        case .breathing: return "Breathing"
        case .staticOn: return "Static"
        }
    }
}

public enum KnobMode: UInt8, Codable, Sendable, CaseIterable, Identifiable {
    case media = 0
    case lighting = 1

    public var id: UInt8 { rawValue }
    public var title: String {
        switch self {
        case .media: return "Media (Volume / Mute)"
        case .lighting: return "Lighting (Brightness / Effect)"
        }
    }
}

public enum OSMode: UInt8, Codable, Sendable, CaseIterable, Identifiable {
    case windows = 0
    case android = 1
    case macOS = 2

    public var id: UInt8 { rawValue }
    public var title: String {
        switch self {
        case .windows: return "Windows"
        case .android: return "Android"
        case .macOS: return "macOS"
        }
    }
}

public enum SleepPreset: UInt8, Codable, Sendable, CaseIterable, Identifiable {
    case oneMinute = 2
    case ninetySeconds = 3
    case twoMinutes = 4
    case threeMinutes = 6
    case fourMinutes = 8
    case fiveMinutes = 10
    case tenMinutes = 20
    case fifteenMinutes = 30
    case twentyMinutes = 40
    case never = 0

    public var id: UInt8 { rawValue }

    public var seconds: Int { Int(rawValue) * 30 }

    public var title: String {
        switch self {
        case .never: return "Never (stays awake)"
        case .oneMinute: return "1 minute"
        case .ninetySeconds: return "1.5 minutes"
        case .twoMinutes: return "2 minutes"
        case .threeMinutes: return "3 minutes"
        case .fourMinutes: return "4 minutes"
        case .fiveMinutes: return "5 minutes"
        case .tenMinutes: return "10 minutes"
        case .fifteenMinutes: return "15 minutes"
        case .twentyMinutes: return "20 minutes"
        }
    }

    public static let allowedUnits: Set<UInt8> = Set(allCases.map(\.rawValue))
}

// MARK: - Keymap Types

public enum KeyLayer: Int, Codable, Sendable, CaseIterable, Identifiable {
    case base = 0
    case fn = 1

    public var id: Int { rawValue }
    public var title: String {
        switch self {
        case .base: return "Base Layer"
        case .fn: return "Fn Layer"
        }
    }
}

public struct KeyBinding: Codable, Sendable, Equatable, Hashable {
    public let b0: UInt8
    public let b1: UInt8
    public let b2: UInt8
    public let b3: UInt8

    public init(_ b0: UInt8, _ b1: UInt8, _ b2: UInt8, _ b3: UInt8) {
        self.b0 = b0
        self.b1 = b1
        self.b2 = b2
        self.b3 = b3
    }

    public init(bytes: [UInt8]) {
        precondition(bytes.count == 4, "KeyBinding must be exactly 4 bytes")
        self.b0 = bytes[0]
        self.b1 = bytes[1]
        self.b2 = bytes[2]
        self.b3 = bytes[3]
    }

    public var bytes: [UInt8] { [b0, b1, b2, b3] }

    public var hexString: String {
        String(format: "%02X %02X %02X %02X", b0, b1, b2, b3)
    }

    public var isDisabled: Bool { b0 == 0 && b1 == 0 && b2 == 0 && b3 == 0 }
    public var isFnKey: Bool { b0 == 0x0D }
    public var isEscKey: Bool { b0 == 0x00 && b1 == 0x00 && b2 == 0x00 && b3 == 0x29 }
    public var isFactoryResetCombo: Bool { b0 == 0x07 && b1 == 0x00 && b2 == 0x00 && b3 == 0x04 }

    public static let disabled = KeyBinding(0, 0, 0, 0)
}

public struct KeyDefinition: Sendable, Equatable, Identifiable {
    public let matrixIndex: Int
    public let name: String
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public var id: Int { matrixIndex }

    public init(matrixIndex: Int, name: String, x: Double, y: Double, width: Double, height: Double) {
        self.matrixIndex = matrixIndex
        self.name = name
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

// MARK: - Snapshots, Diffs, Backups & Audit

public enum BlockKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case ledConfig = "LED & Settings"
    case palettes = "Effect Palettes"
    case perKeyRGB = "Per-Key RGB"
    case matrixBase = "Base Keymap"
    case matrixFn = "Fn Keymap"

    public var id: String { rawValue }
}

public struct ByteDiff: Codable, Sendable, Equatable, Identifiable {
    public let block: BlockKind
    public let offset: Int
    public let oldValue: UInt8
    public let newValue: UInt8
    public let description: String

    public var id: String { "\(block.rawValue):\(offset)" }

    public init(block: BlockKind, offset: Int, oldValue: UInt8, newValue: UInt8, description: String) {
        self.block = block
        self.offset = offset
        self.oldValue = oldValue
        self.newValue = newValue
        self.description = description
    }

    public var offsetHex: String {
        String(format: "0x%03X", offset)
    }
}

public struct DeviceStateSnapshot: Codable, Sendable, Equatable {
    public var capturedAt: Date
    public var sourceTransport: TransportMode
    public var deviceModel: String
    public var ledBlock: [UInt8]       // 128 bytes
    public var paletteBlock: [UInt8]   // 490 (dongle) or 512 (wired) bytes
    public var perKeyRGB: [UInt8]      // 378 bytes planar (R[126], G[126], B[126])
    public var matrixBase: [UInt8]     // 504 (dongle) or 512 (wired) bytes
    public var matrixFn: [UInt8]       // 504 (dongle) or 512 (wired) bytes

    private enum CodingKeys: String, CodingKey {
        case capturedAt, sourceTransport, deviceModel
        case ledBlock, paletteBlock, perKeyRGB, matrixBase, matrixFn
    }

    public init(
        capturedAt: Date = Date(),
        sourceTransport: TransportMode,
        deviceModel: String,
        ledBlock: [UInt8],
        paletteBlock: [UInt8],
        perKeyRGB: [UInt8],
        matrixBase: [UInt8],
        matrixFn: [UInt8]
    ) {
        self.capturedAt = capturedAt
        self.sourceTransport = sourceTransport
        self.deviceModel = deviceModel
        self.ledBlock = ledBlock
        self.paletteBlock = paletteBlock
        self.perKeyRGB = perKeyRGB
        self.matrixBase = matrixBase
        self.matrixFn = matrixFn
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.capturedAt = try c.decode(Date.self, forKey: .capturedAt)
        self.sourceTransport = try c.decode(TransportMode.self, forKey: .sourceTransport)
        self.deviceModel = try c.decode(String.self, forKey: .deviceModel)
        self.ledBlock = try Self.decodeBytes(c, forKey: .ledBlock)
        self.paletteBlock = try Self.decodeBytes(c, forKey: .paletteBlock)
        self.perKeyRGB = try Self.decodeBytes(c, forKey: .perKeyRGB)
        self.matrixBase = try Self.decodeBytes(c, forKey: .matrixBase)
        self.matrixFn = try Self.decodeBytes(c, forKey: .matrixFn)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(capturedAt, forKey: .capturedAt)
        try c.encode(sourceTransport, forKey: .sourceTransport)
        try c.encode(deviceModel, forKey: .deviceModel)
        // Encode compact Base64 strings (~2.7 KB per backup vs ~19.2 KB for JSON integer arrays).
        try c.encode(Data(ledBlock).base64EncodedString(), forKey: .ledBlock)
        try c.encode(Data(paletteBlock).base64EncodedString(), forKey: .paletteBlock)
        try c.encode(Data(perKeyRGB).base64EncodedString(), forKey: .perKeyRGB)
        try c.encode(Data(matrixBase).base64EncodedString(), forKey: .matrixBase)
        try c.encode(Data(matrixFn).base64EncodedString(), forKey: .matrixFn)
    }

    /// Supports both compact Base64 strings and legacy `[UInt8]` JSON arrays.
    private static func decodeBytes(_ container: KeyedDecodingContainer<CodingKeys>, forKey key: CodingKeys) throws -> [UInt8] {
        if let base64 = try? container.decode(String.self, forKey: key),
           let data = Data(base64Encoded: base64) {
            return [UInt8](data)
        }
        return try container.decode([UInt8].self, forKey: key)
    }

    public func dirtyBlocks(comparedTo other: DeviceStateSnapshot) -> [BlockKind] {
        var result: [BlockKind] = []
        if ledBlock != other.ledBlock { result.append(.ledConfig) }
        if Array(paletteBlock.prefix(483)) != Array(other.paletteBlock.prefix(483)) { result.append(.palettes) }
        if perKeyRGB != other.perKeyRGB { result.append(.perKeyRGB) }
        if Array(matrixBase.prefix(504)) != Array(other.matrixBase.prefix(504)) { result.append(.matrixBase) }
        if Array(matrixFn.prefix(504)) != Array(other.matrixFn.prefix(504)) { result.append(.matrixFn) }
        return result
    }
}

public struct BackupMetadata: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let createdAt: Date
    public let label: String
    public let isFactoryFirstRead: Bool
    public let sourceTransport: TransportMode
    public let fileURL: URL

    public init(
        id: UUID,
        createdAt: Date,
        label: String,
        isFactoryFirstRead: Bool,
        sourceTransport: TransportMode,
        fileURL: URL
    ) {
        self.id = id
        self.createdAt = createdAt
        self.label = label
        self.isFactoryFirstRead = isFactoryFirstRead
        self.sourceTransport = sourceTransport
        self.fileURL = fileURL
    }
}

public struct BackupRecord: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public let createdAt: Date
    public let label: String
    public let isFactoryFirstRead: Bool
    public let snapshot: DeviceStateSnapshot

    public init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        label: String,
        isFactoryFirstRead: Bool,
        snapshot: DeviceStateSnapshot
    ) {
        self.id = id
        self.createdAt = createdAt
        self.label = label
        self.isFactoryFirstRead = isFactoryFirstRead
        self.snapshot = snapshot
    }
}

public struct AuditLogEntry: Codable, Sendable, Equatable, Identifiable {
    public enum Level: String, Codable, Sendable {
        case info
        case safety
        case warning
        case error
    }

    public let id: UUID
    public let timestamp: Date
    public let level: Level
    public let message: String

    public init(id: UUID = UUID(), timestamp: Date = Date(), level: Level, message: String) {
        self.id = id
        self.timestamp = timestamp
        self.level = level
        self.message = message
    }
}

// MARK: - Errors

public enum AulaError: Error, LocalizedError, Sendable, Equatable {
    case notConnected
    case deviceAsleep
    case permissionDenied(String)
    case unsupportedModel(UInt8)
    case bluetoothWriteForbidden
    case invalidMagicTrailer(block: BlockKind, details: String)
    case invalidBlockLength(block: BlockKind, expected: String, actual: Int)
    case disallowedOffsetModified(block: BlockKind, offset: Int, reason: String)
    case invalidValue(block: BlockKind, offset: Int, value: UInt8, reason: String)
    case protectedKeyLocked(layer: KeyLayer, matrixIndex: Int, reason: String)
    case invalidKeyBinding(KeyBinding, reason: String)
    case communicationFailed(String)
    case readBackMismatch(block: BlockKind, firstDiffOffset: Int, expected: UInt8, actual: UInt8)
    case backupFailed(String)

    public var errorDescription: String? {
        switch self {
        case .notConnected:
            return "No AULA F75 keyboard detected. Connect via USB cable or the 2.4 GHz dongle."
        case .deviceAsleep:
            return "The keyboard is asleep. Press any key to wake it, then try again."
        case .permissionDenied(let detail):
            return "Permission denied by macOS: \(detail)"
        case .unsupportedModel(let modelID):
            return String(format: "Connected device reported unsupported model ID 0x%02X. Refusing to write.", modelID)
        case .bluetoothWriteForbidden:
            return "Writes over Bluetooth LE are blocked for safety because macOS drops multi-packet replies. Connect the USB cable or 2.4 GHz dongle to apply changes."
        case .invalidMagicTrailer(let block, let details):
            return "Safety check failed for \(block.rawValue): \(details)."
        case .invalidBlockLength(let block, let expected, let actual):
            return "Invalid \(block.rawValue) size: expected \(expected), got \(actual) bytes."
        case .disallowedOffsetModified(let block, let offset, let reason):
            return String(format: "Blocked unsafe write to %@ at offset 0x%03X: %@", block.rawValue, offset, reason)
        case .invalidValue(let block, let offset, let value, let reason):
            return String(format: "Blocked invalid value 0x%02X in %@ at offset 0x%03X: %@", value, block.rawValue, offset, reason)
        case .protectedKeyLocked(let layer, let index, let reason):
            return "Protected key locked (\(layer.title), matrix #\(index)): \(reason)"
        case .invalidKeyBinding(let binding, let reason):
            return "Unsafe key binding [\(binding.hexString)] rejected: \(reason)"
        case .communicationFailed(let detail):
            return "Communication error: \(detail)"
        case .readBackMismatch(let block, let offset, let expected, let actual):
            return String(format: "Read-back verification failed for %@ at offset 0x%03X (expected 0x%02X, got 0x%02X). Re-read the keyboard before retrying.", block.rawValue, offset, expected, actual)
        case .backupFailed(let detail):
            return "Backup failed before write (write aborted for safety): \(detail)"
        }
    }
}
