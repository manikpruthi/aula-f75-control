import Foundation
import IOKit
import IOKit.hid
import os

// MARK: - Transport Protocol

public protocol HIDTransportProtocol: Sendable {
    func detectDevice() async throws -> DeviceInfo
    func readSnapshot() async throws -> DeviceStateSnapshot
    func writeLedBlock(_ block: [UInt8]) async throws
    func writePaletteBlock(_ block: [UInt8]) async throws
    func writePerKeyRGB(_ block: [UInt8]) async throws
    func writeMatrixBlock(_ block: [UInt8], layer: KeyLayer) async throws
}

// MARK: - Mock Transport (Unit Tests & Demo Mode)

public actor MockHIDTransport: HIDTransportProtocol {
    public var mode: TransportMode
    public var isAsleep: Bool
    public var batteryPercent: Int?
    public var isCharging: Bool?
    public var modelID: UInt8
    public var corruptNextReadBack: BlockKind?
    public var corruptAfterWrite: BlockKind?
    public var simulatePermissionDenied = false

    public var ledBlock: [UInt8]
    public var paletteBlock: [UInt8]
    public var perKeyRGB: [UInt8]
    public var matrixBase: [UInt8]
    public var matrixFn: [UInt8]

    public private(set) var writeHistory: [(block: BlockKind, data: [UInt8])] = []
    public private(set) var readCount = 0

    public init(
        mode: TransportMode = .dongle,
        isAsleep: Bool = false,
        batteryPercent: Int? = 87,
        isCharging: Bool? = false,
        modelID: UInt8 = 0xCD
    ) {
        self.mode = mode
        self.isAsleep = isAsleep
        self.batteryPercent = batteryPercent
        self.isCharging = isCharging
        self.modelID = modelID
        let matrixCount = mode == .wired ? WiredProtocol.pageLength : DongleProtocol.matrixLength
        self.ledBlock = LedConfig.makeDemo(transport: mode).raw
        self.paletteBlock = PaletteTable.makeDemo(transport: mode)
        self.perKeyRGB = PerKeyRGBTable.makeDemo()
        self.matrixBase = F75Layout.makeDemoBaseMatrix(count: matrixCount)
        self.matrixFn = F75Layout.makeDemoFnMatrix(count: matrixCount)
    }

    public func setTransport(_ newMode: TransportMode) {
        mode = newMode
        ledBlock[LedConfig.transportSpecificByte14] = newMode == .wired ? 0x00 : 0x01
        paletteBlock = PaletteTable.makeDemo(transport: newMode)
        let matrixCount = newMode == .wired ? WiredProtocol.pageLength : DongleProtocol.matrixLength
        matrixBase = F75Layout.makeDemoBaseMatrix(count: matrixCount)
        matrixFn = F75Layout.makeDemoFnMatrix(count: matrixCount)
    }

    public func setLedBlockDirectly(_ block: [UInt8]) {
        ledBlock = block
    }

    public func setMatrixDirectly(_ block: [UInt8], layer: KeyLayer) {
        if layer == .base { matrixBase = block } else { matrixFn = block }
    }

    public func clearWriteHistory() {
        writeHistory.removeAll()
    }

    public func detectDevice() async throws -> DeviceInfo {
        if simulatePermissionDenied {
            throw AulaError.permissionDenied("Input Monitoring not granted (simulated).")
        }
        let vid: Int
        let pid: Int
        let name: String
        switch mode {
        case .wired:
            vid = WiredProtocol.vendorID
            pid = WiredProtocol.productID
            name = "AULA-F75 USB Keyboard"
        case .dongle:
            vid = DongleProtocol.vendorID
            pid = DongleProtocol.productID
            name = "2.4G Wireless Receiver"
        case .bluetooth:
            vid = BluetoothProtocol.vendorID
            pid = BluetoothProtocol.productID
            name = "AULA-F75 5.0 KB"
        }
        let rawHex: String? = (mode != .wired && batteryPercent != nil)
            ? String(format: "%02X %02X", batteryPercent!, (isCharging == true ? 0x11 : 0x01))
            : nil
        return DeviceInfo(
            vendorID: vid,
            productID: pid,
            productName: name,
            transport: mode,
            firmwareVersion: mode == .wired ? 0x0118 : 0x3001,
            modelID: mode == .wired ? modelID : nil,
            modelName: WiredProtocol.supportedModelIDs[modelID] ?? "AULA F75",
            isOnline: !isAsleep,
            batteryPercent: mode == .wired ? nil : batteryPercent,
            isCharging: mode == .wired ? nil : isCharging,
            rawBatteryHex: rawHex
        )
    }

    public func readSnapshot() async throws -> DeviceStateSnapshot {
        if simulatePermissionDenied {
            throw AulaError.permissionDenied("Input Monitoring not granted (simulated).")
        }
        readCount += 1
        if mode == .wired, WiredProtocol.supportedModelIDs[modelID] == nil {
            throw AulaError.unsupportedModel(modelID)
        }
        if mode == .dongle && isAsleep {
            throw AulaError.deviceAsleep
        }

        var ledOut = ledBlock
        var palOut = paletteBlock
        var rgbOut = perKeyRGB
        var m0Out = matrixBase
        var m1Out = matrixFn

        if let corrupt = corruptNextReadBack {
            corruptNextReadBack = nil
            switch corrupt {
            case .ledConfig: ledOut[LedConfig.effectOffset] ^= 0x01
            case .palettes: palOut[0] ^= 0x01
            case .perKeyRGB: rgbOut[0] ^= 0x01
            case .matrixBase: m0Out[9 * 4 + 3] ^= 0x01
            case .matrixFn: m1Out[9 * 4 + 3] ^= 0x01
            }
        }

        return DeviceStateSnapshot(
            capturedAt: Date(),
            sourceTransport: mode,
            deviceModel: WiredProtocol.supportedModelIDs[modelID] ?? "AULA F75",
            ledBlock: ledOut,
            paletteBlock: palOut,
            perKeyRGB: rgbOut,
            matrixBase: m0Out,
            matrixFn: m1Out
        )
    }

    public func writeLedBlock(_ block: [UInt8]) async throws {
        try SafetyValidator.requireWritableTransport(mode)
        writeHistory.append((.ledConfig, block))
        ledBlock = block
        if let corrupt = corruptAfterWrite {
            corruptNextReadBack = corrupt
            corruptAfterWrite = nil
        }
    }

    public func writePaletteBlock(_ block: [UInt8]) async throws {
        try SafetyValidator.requireWritableTransport(mode)
        writeHistory.append((.palettes, block))
        paletteBlock = block
    }

    public func writePerKeyRGB(_ block: [UInt8]) async throws {
        try SafetyValidator.requireWritableTransport(mode)
        writeHistory.append((.perKeyRGB, block))
        perKeyRGB = block
    }

    public func writeMatrixBlock(_ block: [UInt8], layer: KeyLayer) async throws {
        try SafetyValidator.requireWritableTransport(mode)
        let kind: BlockKind = layer == .base ? .matrixBase : .matrixFn
        writeHistory.append((kind, block))
        if layer == .base { matrixBase = block } else { matrixFn = block }
    }
}

// MARK: - Live macOS IOKit Transport

private final class InputReportInbox: @unchecked Sendable {
    private let lock = OSAllocatedUnfairLock(initialState: [[UInt8]]())
    private let semaphore = DispatchSemaphore(value: 0)
    private let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)

    var rawBuffer: UnsafeMutablePointer<UInt8> { buffer }

    deinit {
        buffer.deallocate()
    }

    func push(_ packet: [UInt8]) {
        lock.withLock { $0.append(packet) }
        semaphore.signal()
    }

    func clear() {
        lock.withLock { $0.removeAll() }
        while semaphore.wait(timeout: .now()) == .success {}
    }

    func pop(timeout: TimeInterval) -> [UInt8]? {
        if semaphore.wait(timeout: .now() + timeout) == .timedOut {
            return nil
        }
        return lock.withLock { queue in
            queue.isEmpty ? nil : queue.removeFirst()
        }
    }
}

private func hidInputCallback(
    context: UnsafeMutableRawPointer?,
    result: IOReturn,
    sender: UnsafeMutableRawPointer?,
    type: IOHIDReportType,
    reportID: UInt32,
    report: UnsafeMutablePointer<UInt8>,
    reportLength: CFIndex
) {
    guard let context, reportID == UInt32(DongleProtocol.reportID), reportLength > 0 else { return }
    let inbox = Unmanaged<InputReportInbox>.fromOpaque(context).takeUnretainedValue()
    var bytes = Array(UnsafeBufferPointer(start: report, count: reportLength))
    if bytes.first != DongleProtocol.reportID {
        bytes.insert(DongleProtocol.reportID, at: 0)
    }
    inbox.push(bytes)
}

public final class IOKitHIDTransport: HIDTransportProtocol, @unchecked Sendable {
    private let stateLock = NSLock()
    private var state = State()
    private let ioQueue = DispatchQueue(label: "com.manikpruthi.aula-f75-control.hid", qos: .userInitiated)
    private let inbox = InputReportInbox()

    // Guarded exclusively by `stateLock`.
    private struct State {
        var manager: IOHIDManager?
        var device: IOHIDDevice?
        var mode: TransportMode?
        var inputActivated = false
        var info: DeviceInfo?
    }

    public init() {}

    deinit {
        closeCurrent()
    }

    private func closeCurrent() {
        stateLock.lock()
        let dev = state.device
        let mgr = state.manager
        state = State()
        stateLock.unlock()

        if let dev {
            IOHIDDeviceClose(dev, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        if let mgr {
            IOHIDManagerClose(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
        }
    }

    private static func intProp(_ device: IOHIDDevice, _ key: String) -> Int {
        IOHIDDeviceGetProperty(device, key as CFString) as? Int ?? 0
    }

    private static func stringProp(_ device: IOHIDDevice, _ key: String) -> String {
        IOHIDDeviceGetProperty(device, key as CFString) as? String ?? ""
    }

    private func openBestDevice() throws -> (IOHIDDevice, TransportMode, DeviceInfo) {
        closeCurrent()
        let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let matching: [[String: Any]] = [
            [kIOHIDVendorIDKey as String: WiredProtocol.vendorID, kIOHIDProductIDKey as String: WiredProtocol.productID],
            [kIOHIDVendorIDKey as String: DongleProtocol.vendorID, kIOHIDProductIDKey as String: DongleProtocol.productID],
            [kIOHIDVendorIDKey as String: BluetoothProtocol.vendorID, kIOHIDProductIDKey as String: BluetoothProtocol.productID],
        ]
        IOHIDManagerSetDeviceMatchingMultiple(mgr, matching as CFArray)
        let openMgrResult = IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
        let devices = (IOHIDManagerCopyDevices(mgr) as? Set<IOHIDDevice>) ?? []

        var permissionDenied = (openMgrResult == kIOReturnNotPermitted)

        // 1. Prefer USB wired (most reliable, supports everything)
        if let usb = devices.first(where: {
            Self.intProp($0, kIOHIDVendorIDKey) == WiredProtocol.vendorID &&
            Self.intProp($0, kIOHIDProductIDKey) == WiredProtocol.productID &&
            Self.intProp($0, kIOHIDMaxFeatureReportSizeKey) >= WiredProtocol.reportLength
        }) {
            let r = IOHIDDeviceOpen(usb, IOOptionBits(kIOHIDOptionsTypeNone))
            if r == kIOReturnSuccess {
                let info = DeviceInfo(
                    vendorID: WiredProtocol.vendorID,
                    productID: WiredProtocol.productID,
                    productName: Self.stringProp(usb, kIOHIDProductKey).isEmpty ? "AULA F75" : Self.stringProp(usb, kIOHIDProductKey),
                    transport: .wired,
                    firmwareVersion: Self.intProp(usb, kIOHIDVersionNumberKey),
                    modelID: nil,
                    modelName: "AULA F75",
                    isOnline: true,
                    batteryPercent: nil
                )
                stateLock.lock()
                state.manager = mgr
                state.device = usb
                state.mode = .wired
                state.inputActivated = false
                state.info = info
                stateLock.unlock()
                return (usb, .wired, info)
            } else if r == kIOReturnNotPermitted {
                permissionDenied = true
            }
        }

        // 2. Next prefer 2.4 GHz dongle (usage page 0xFF02, output report >= 20)
        if let dongle = devices.first(where: {
            Self.intProp($0, kIOHIDVendorIDKey) == DongleProtocol.vendorID &&
            Self.intProp($0, kIOHIDProductIDKey) == DongleProtocol.productID &&
            Self.intProp($0, kIOHIDPrimaryUsagePageKey) == DongleProtocol.usagePage &&
            Self.intProp($0, kIOHIDMaxOutputReportSizeKey) >= DongleProtocol.packetLength
        }) {
            let r = IOHIDDeviceOpen(dongle, IOOptionBits(kIOHIDOptionsTypeNone))
            if r == kIOReturnSuccess {
                activateDongleInput(dongle)
                let info = DeviceInfo(
                    vendorID: DongleProtocol.vendorID,
                    productID: DongleProtocol.productID,
                    productName: Self.stringProp(dongle, kIOHIDProductKey).isEmpty ? "2.4G Wireless Receiver" : Self.stringProp(dongle, kIOHIDProductKey),
                    transport: .dongle,
                    firmwareVersion: Self.intProp(dongle, kIOHIDVersionNumberKey),
                    modelID: nil,
                    modelName: "AULA F75",
                    isOnline: true,
                    batteryPercent: nil
                )
                stateLock.lock()
                state.manager = mgr
                state.device = dongle
                state.mode = .dongle
                state.inputActivated = true
                state.info = info
                stateLock.unlock()
                return (dongle, .dongle, info)
            } else if r == kIOReturnNotPermitted {
                permissionDenied = true
            }
        }

        // 3. Bluetooth LE (strictly read-only — never opens HID writes)
        if let bt = devices.first(where: {
            Self.intProp($0, kIOHIDVendorIDKey) == BluetoothProtocol.vendorID &&
            Self.intProp($0, kIOHIDProductIDKey) == BluetoothProtocol.productID
        }) {
            let battery = Self.readBluetoothBattery()
            let info = DeviceInfo(
                vendorID: BluetoothProtocol.vendorID,
                productID: BluetoothProtocol.productID,
                productName: Self.stringProp(bt, kIOHIDProductKey).isEmpty ? "AULA-F75 5.0 KB" : Self.stringProp(bt, kIOHIDProductKey),
                transport: .bluetooth,
                firmwareVersion: Self.intProp(bt, kIOHIDVersionNumberKey),
                modelID: nil,
                modelName: "AULA F75",
                isOnline: true,
                batteryPercent: battery
            )
            stateLock.lock()
            state.manager = mgr
            state.device = bt
            state.mode = .bluetooth
            state.inputActivated = false
            state.info = info
            stateLock.unlock()
            return (bt, .bluetooth, info)
        }

        IOHIDManagerClose(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
        if permissionDenied {
            throw AulaError.permissionDenied("Grant Input Monitoring to Aula F75 Control in System Settings → Privacy & Security → Input Monitoring.")
        }
        throw AulaError.notConnected
    }

    private func activateDongleInput(_ device: IOHIDDevice) {
        inbox.clear()
        IOHIDDeviceSetDispatchQueue(device, ioQueue)
        let ctx = Unmanaged.passUnretained(inbox).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(
            device,
            inbox.rawBuffer,
            64,
            hidInputCallback,
            ctx
        )
        IOHIDDeviceActivate(device)
    }

    private static func readBluetoothBattery() -> Int? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        proc.arguments = ["SPBluetoothDataType", "-json"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let entries = root["SPBluetoothDataType"] as? [[String: Any]] else { return nil }
            for entry in entries {
                if let connected = entry["device_connected"] as? [[String: Any]] {
                    for dev in connected {
                        for (name, val) in dev where name.localizedCaseInsensitiveContains("AULA") || name.localizedCaseInsensitiveContains("F75") {
                            if let props = val as? [String: Any],
                               let battStr = props["device_batteryLevelMain"] as? String {
                                let digits = battStr.filter(\.isNumber)
                                return Int(digits)
                            }
                        }
                    }
                }
            }
        } catch {
            return nil
        }
        return nil
    }

    // MARK: - HIDTransportProtocol

    public func detectDevice() async throws -> DeviceInfo {
        let (device, mode, baseInfo) = try openBestDevice()
        defer { closeCurrent() }
        switch mode {
        case .wired:
            let modelID = try? queryWiredModelID(device)
            let modelName = modelID.flatMap { WiredProtocol.supportedModelIDs[$0] } ?? "AULA F75"
            return DeviceInfo(
                vendorID: baseInfo.vendorID,
                productID: baseInfo.productID,
                productName: baseInfo.productName,
                transport: .wired,
                firmwareVersion: baseInfo.firmwareVersion,
                modelID: modelID,
                modelName: modelName,
                isOnline: true,
                batteryPercent: nil
            )
        case .dongle:
            let online = (try? queryDongleOnline(device)) ?? false
            var battery: DongleProtocol.BatteryStatus?
            if online {
                // Allow a brief pause after 0x07 so a dozing keyboard answers 0x4A reliably.
                usleep(150_000)
                battery = try? queryDongleBattery(device)
            }
            return DeviceInfo(
                vendorID: baseInfo.vendorID,
                productID: baseInfo.productID,
                productName: baseInfo.productName,
                transport: .dongle,
                firmwareVersion: baseInfo.firmwareVersion,
                modelID: nil,
                modelName: "AULA F75",
                isOnline: online,
                batteryPercent: battery?.percent,
                isCharging: battery?.isCharging,
                rawBatteryHex: battery?.rawHex
            )
        case .bluetooth:
            return baseInfo
        }
    }

    public func readSnapshot() async throws -> DeviceStateSnapshot {
        let (device, mode, _) = try openBestDevice()
        defer { closeCurrent() }
        switch mode {
        case .bluetooth:
            throw AulaError.bluetoothWriteForbidden
        case .wired:
            if let modelID = try? queryWiredModelID(device), WiredProtocol.supportedModelIDs[modelID] == nil {
                throw AulaError.unsupportedModel(modelID)
            }
            let led = try readWired(device, command: .getLedConfig, sub: 0, length: WiredProtocol.ledLength)
            let palettes = try readWired(device, command: .getPalettes, sub: 0, length: WiredProtocol.pageLength)
            let rgb = try readWired(device, command: .getCustomRGB, sub: 0, length: WiredProtocol.customRGBLength)
            let m0 = try readWired(device, command: .getMatrix, sub: 0, length: WiredProtocol.pageLength)
            let m1 = try readWired(device, command: .getMatrix, sub: 1, length: WiredProtocol.pageLength)
            return DeviceStateSnapshot(
                capturedAt: Date(),
                sourceTransport: .wired,
                deviceModel: "AULA F75",
                ledBlock: led,
                paletteBlock: palettes,
                perKeyRGB: rgb,
                matrixBase: m0,
                matrixFn: m1
            )
        case .dongle:
            let online = try queryDongleOnline(device)
            guard online else { throw AulaError.deviceAsleep }
            let led = try readDongle(device, command: .getLedConfig, sub: 0, minLength: DongleProtocol.ledLength)
            let palettes = try readDongle(device, command: .getPalettes, sub: 0, minLength: DongleProtocol.paletteLength)
            let rgb = try readDongle(device, command: .getCustomRGB, sub: 0, minLength: DongleProtocol.customRGBLength)
            let m0 = try readDongle(device, command: .getMatrix, sub: 0, minLength: DongleProtocol.matrixLength)
            let m1 = try readDongle(device, command: .getMatrix, sub: 1, minLength: DongleProtocol.matrixLength)
            return DeviceStateSnapshot(
                capturedAt: Date(),
                sourceTransport: .dongle,
                deviceModel: "AULA F75",
                ledBlock: Array(led.prefix(DongleProtocol.ledLength)),
                paletteBlock: Array(palettes.prefix(DongleProtocol.paletteLength)),
                perKeyRGB: Array(rgb.prefix(DongleProtocol.customRGBLength)),
                matrixBase: Array(m0.prefix(DongleProtocol.matrixLength)),
                matrixFn: Array(m1.prefix(DongleProtocol.matrixLength))
            )
        }
    }

    public func writeLedBlock(_ block: [UInt8]) async throws {
        let (device, mode) = try currentWritableDevice()
        defer { closeCurrent() }
        switch mode {
        case .wired:
            let report = try WiredProtocol.buildWriteReport(command: .setLedConfig, sub: 0, payload: block)
            try sendWiredFeature(device, report: report)
        case .dongle:
            try writeDongle(device, command: .setLedConfig, sub: 0, data: block)
        case .bluetooth:
            throw AulaError.bluetoothWriteForbidden
        }
    }

    public func writePaletteBlock(_ block: [UInt8]) async throws {
        let (device, mode) = try currentWritableDevice()
        defer { closeCurrent() }
        switch mode {
        case .wired:
            let report = try WiredProtocol.buildWriteReport(command: .setPalettes, sub: 0, payload: block)
            try sendWiredFeature(device, report: report)
        case .dongle:
            try writeDongle(device, command: .setPalettes, sub: 0, data: block)
        case .bluetooth:
            throw AulaError.bluetoothWriteForbidden
        }
    }

    public func writePerKeyRGB(_ block: [UInt8]) async throws {
        let (device, mode) = try currentWritableDevice()
        defer { closeCurrent() }
        switch mode {
        case .wired:
            let report = try WiredProtocol.buildWriteReport(command: .setCustomRGB, sub: 0, payload: block)
            try sendWiredFeature(device, report: report)
        case .dongle:
            try writeDongle(device, command: .setCustomRGB, sub: 0, data: block)
        case .bluetooth:
            throw AulaError.bluetoothWriteForbidden
        }
    }

    public func writeMatrixBlock(_ block: [UInt8], layer: KeyLayer) async throws {
        let (device, mode) = try currentWritableDevice()
        defer { closeCurrent() }
        let sub = UInt8(layer.rawValue)
        switch mode {
        case .wired:
            let report = try WiredProtocol.buildWriteReport(command: .setMatrix, sub: sub, payload: block)
            try sendWiredFeature(device, report: report)
        case .dongle:
            try writeDongle(device, command: .setMatrix, sub: sub, data: block)
        case .bluetooth:
            throw AulaError.bluetoothWriteForbidden
        }
    }

    /// Performs a strictly read-only hardware probe with zero writes to device memory.
    public func probeReadOnly() async -> String {
        do {
            let info = try await detectDevice()
            var lines: [String] = [
                "Device: \(info.productName) (\(info.vidPidHex))",
                "Transport: \(info.transport.rawValue)",
                "Firmware: \(String(format: "0x%04X", info.firmwareVersion))",
                "Online: \(info.isOnline ? "Yes (awake)" : "No (asleep)")",
            ]
            if let batt = info.batteryPercent {
                let chargeLabel = info.isCharging == true ? "charging" : "on battery"
                let rawPart = info.rawBatteryHex.map { ", raw 0x4A: \($0)" } ?? ""
                lines.append("Battery: \(batt)% (\(chargeLabel)\(rawPart)) [firmware estimate; check Fn+B]")
            }
            if info.transport == .bluetooth {
                lines.append("Mode: Read-only (Bluetooth LE writes are disabled for safety)")
                return lines.joined(separator: "\n")
            }
            if !info.isOnline {
                lines.append("Note: Keyboard is asleep. Press any key to wake it and re-run --probe-readonly.")
                return lines.joined(separator: "\n")
            }
            let snap = try await readSnapshot()
            let led = try LedConfig(raw: snap.ledBlock)
            let eff = LightingEffect.effect(for: led.effectID)?.name ?? "Unknown #\(led.effectID)"
            let protectedBase = KeymapTable.protectedIndices(in: snap.matrixBase, layer: .base)
            let protectedFn = KeymapTable.protectedIndices(in: snap.matrixFn, layer: .fn)
            lines.append("LED block: \(snap.ledBlock.count) bytes, trailer=\(String(format: "%02X %02X", snap.ledBlock[126], snap.ledBlock[127]))")
            lines.append("Byte 14 (transport flag): \(String(format: "0x%02X", snap.ledBlock[14]))")
            lines.append("Active effect: \(eff) (#\(led.effectID)), customFlag=\(led.customFlag)")
            lines.append("OS mode: \(led.osMode.title), Knob: \(led.knobMode.title), WinLock: \(led.winLock)")
            lines.append("Side light: \(led.sideLightMode.title), Sleep: \(led.sleepPreset?.title ?? "\(Int(led.sleepUnits) * 30)s")")
            lines.append("Palette block: \(snap.paletteBlock.count) bytes")
            lines.append("Per-key RGB block: \(snap.perKeyRGB.count) bytes")
            lines.append("Matrix base: \(snap.matrixBase.count) bytes (protected indices: \(protectedBase.keys.sorted()))")
            lines.append("Matrix Fn: \(snap.matrixFn.count) bytes (protected indices: \(protectedFn.keys.sorted()))")
            lines.append("Result: READ-ONLY PROBE SUCCEEDED (0 write packets sent)")
            return lines.joined(separator: "\n")
        } catch {
            return "Read-only probe stopped: \(error.localizedDescription)"
        }
    }

    // MARK: - Private IOKit Helpers

    private func currentWritableDevice() throws -> (IOHIDDevice, TransportMode) {
        stateLock.lock()
        let existingDev = state.device
        let existingMode = state.mode
        stateLock.unlock()
        if let dev = existingDev, let mode = existingMode {
            try SafetyValidator.requireWritableTransport(mode)
            return (dev, mode)
        }
        let (dev, mode, _) = try openBestDevice()
        try SafetyValidator.requireWritableTransport(mode)
        return (dev, mode)
    }

    private func queryWiredModelID(_ device: IOHIDDevice) throws -> UInt8? {
        let req = WiredProtocol.buildModelInfoRequest()
        try sendWiredFeature(device, report: req)
        usleep(25_000)
        try sendWiredFeature(device, report: req)
        usleep(25_000)
        let resp = try getWiredFeature(device)
        return WiredProtocol.parseModelID(from: resp)
    }

    private func sendWiredFeature(_ device: IOHIDDevice, report: [UInt8]) throws {
        let r = report.withUnsafeBufferPointer { ptr in
            IOHIDDeviceSetReport(device, kIOHIDReportTypeFeature, CFIndex(WiredProtocol.reportID), ptr.baseAddress!, report.count)
        }
        guard r == kIOReturnSuccess else {
            throw AulaError.communicationFailed(String(format: "IOHIDDeviceSetReport(Feature) failed: 0x%08X", UInt32(bitPattern: r)))
        }
    }

    private func getWiredFeature(_ device: IOHIDDevice) throws -> [UInt8] {
        var buf = [UInt8](repeating: 0, count: WiredProtocol.reportLength)
        buf[0] = WiredProtocol.reportID
        var len = CFIndex(buf.count)
        let r = buf.withUnsafeMutableBufferPointer { ptr in
            IOHIDDeviceGetReport(device, kIOHIDReportTypeFeature, CFIndex(WiredProtocol.reportID), ptr.baseAddress!, &len)
        }
        guard r == kIOReturnSuccess else {
            throw AulaError.communicationFailed(String(format: "IOHIDDeviceGetReport(Feature) failed: 0x%08X", UInt32(bitPattern: r)))
        }
        return Array(buf.prefix(Int(len)))
    }

    private func readWired(_ device: IOHIDDevice, command: WiredCommand, sub: UInt8, length: Int) throws -> [UInt8] {
        let req = WiredProtocol.buildReadRequest(command: command, sub: sub, length: length)
        try sendWiredFeature(device, report: req)
        usleep(25_000)
        let resp = try getWiredFeature(device)
        guard let payload = WiredProtocol.extractPayload(from: resp, command: command, sub: sub, length: length) else {
            throw AulaError.communicationFailed(String(format: "Unexpected wired reply for command 0x%02X", command.rawValue))
        }
        return payload
    }

    private func sendDonglePacket(_ device: IOHIDDevice, packet: [UInt8]) throws {
        let r = packet.withUnsafeBufferPointer { ptr in
            IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, CFIndex(DongleProtocol.reportID), ptr.baseAddress!, packet.count)
        }
        guard r == kIOReturnSuccess else {
            throw AulaError.communicationFailed(String(format: "IOHIDDeviceSetReport(Output 0x13) failed: 0x%08X", UInt32(bitPattern: r)))
        }
    }

    private func queryDongleOnline(_ device: IOHIDDevice) throws -> Bool {
        let data = try readDongle(device, command: .getOnline, sub: 0, minLength: 1, maxAttempts: 2, timeout: 0.45)
        return data.first == 1
    }

    private func queryDongleBattery(_ device: IOHIDDevice) throws -> DongleProtocol.BatteryStatus? {
        guard let data = try? readDongle(device, command: .getStatus, sub: 0, minLength: 2, maxAttempts: 3, timeout: 0.7) else {
            return nil
        }
        return DongleProtocol.parseBatteryStatus(data)
    }

    private func readDongle(
        _ device: IOHIDDevice,
        command: DongleCommand,
        sub: UInt8,
        minLength: Int,
        maxAttempts: Int = 4,
        timeout: TimeInterval = 0.65
    ) throws -> [UInt8] {
        let req = DongleProtocol.buildReadRequest(command: command, sub: sub)
        for attempt in 0..<maxAttempts {
            inbox.clear()
            try sendDonglePacket(device, packet: req)
            var parts: [Int: DongleProtocol.DecodedPacket] = [:]
            var expectedTotal = 0
            let deadline = Date().addingTimeInterval(timeout)

            while Date() < deadline {
                let remaining = max(0.05, deadline.timeIntervalSinceNow)
                guard let raw = inbox.pop(timeout: remaining) else { break }
                guard let pkt = DongleProtocol.decodePacket(raw) else { continue }
                if pkt.command == DongleCommand.eventReportID { continue }
                guard (pkt.command & 0x7F) == (command.rawValue & 0x7F) else { continue }
                if pkt.hasErrorBit { break }
                expectedTotal = pkt.totalPackets
                parts[pkt.index] = pkt
                if expectedTotal > 0, parts.count == expectedTotal {
                    if let assembled = DongleProtocol.reassemble(packets: parts, expectedTotal: expectedTotal),
                       assembled.count >= minLength {
                        return assembled
                    }
                    break
                }
            }
            if attempt + 1 < maxAttempts {
                usleep(80_000)
            }
        }
        throw AulaError.communicationFailed(String(format: "Timed out waiting for dongle reply to command 0x%02X", command.rawValue))
    }

    private func writeDongle(_ device: IOHIDDevice, command: DongleCommand, sub: UInt8, data: [UInt8]) throws {
        let packets = DongleProtocol.splitWritePackets(command: command, sub: sub, data: data)
        inbox.clear()
        for packet in packets {
            let expectedIndex = Int(packet[3])
            var acknowledged = false
            for _ in 0..<5 {
                try sendDonglePacket(device, packet: packet)
                let deadline = Date().addingTimeInterval(0.6)
                while Date() < deadline {
                    let remaining = max(0.05, deadline.timeIntervalSinceNow)
                    guard let raw = inbox.pop(timeout: remaining) else { break }
                    guard let reply = DongleProtocol.decodePacket(raw) else { continue }
                    if reply.command == DongleCommand.eventReportID { continue }
                    if (reply.command & 0x7F) == command.rawValue && !reply.hasErrorBit && reply.index == expectedIndex {
                        acknowledged = true
                        break
                    }
                }
                if acknowledged { break }
                usleep(80_000)
            }
            guard acknowledged else {
                throw AulaError.communicationFailed(String(format: "Dongle did not acknowledge packet %d for command 0x%02X", expectedIndex, command.rawValue))
            }
            usleep(15_000)
        }
    }
}
