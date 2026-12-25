import Foundation

public enum F75Layout {
    public static let matrixKeyCount = 126

    /// Physical 80-key AULA F75 ANSI geometry & matrix indices.
    /// Coordinates originate from the official KB.ini layout verified against hardware.
    public static let keys: [KeyDefinition] = [
        // Row 0: Function row
        KeyDefinition(matrixIndex: 0, name: "Esc", x: 30, y: 30, width: 25, height: 27),
        KeyDefinition(matrixIndex: 12, name: "F1", x: 107, y: 30, width: 25, height: 27),
        KeyDefinition(matrixIndex: 18, name: "F2", x: 144, y: 30, width: 25, height: 27),
        KeyDefinition(matrixIndex: 24, name: "F3", x: 183, y: 30, width: 25, height: 27),
        KeyDefinition(matrixIndex: 30, name: "F4", x: 222, y: 30, width: 25, height: 27),
        KeyDefinition(matrixIndex: 36, name: "F5", x: 269, y: 30, width: 25, height: 27),
        KeyDefinition(matrixIndex: 42, name: "F6", x: 305, y: 30, width: 25, height: 27),
        KeyDefinition(matrixIndex: 48, name: "F7", x: 343, y: 30, width: 25, height: 27),
        KeyDefinition(matrixIndex: 54, name: "F8", x: 388, y: 30, width: 25, height: 27),
        KeyDefinition(matrixIndex: 60, name: "F9", x: 439, y: 30, width: 25, height: 27),
        KeyDefinition(matrixIndex: 66, name: "F10", x: 477, y: 30, width: 25, height: 27),
        KeyDefinition(matrixIndex: 72, name: "F11", x: 516, y: 30, width: 25, height: 27),
        KeyDefinition(matrixIndex: 78, name: "F12", x: 555, y: 30, width: 25, height: 27),

        // Row 1: Number row
        KeyDefinition(matrixIndex: 1, name: "`", x: 31, y: 81, width: 25, height: 27),
        KeyDefinition(matrixIndex: 7, name: "1", x: 70, y: 81, width: 25, height: 27),
        KeyDefinition(matrixIndex: 13, name: "2", x: 108, y: 81, width: 25, height: 27),
        KeyDefinition(matrixIndex: 19, name: "3", x: 147, y: 81, width: 25, height: 27),
        KeyDefinition(matrixIndex: 25, name: "4", x: 184, y: 81, width: 25, height: 27),
        KeyDefinition(matrixIndex: 31, name: "5", x: 223, y: 81, width: 25, height: 27),
        KeyDefinition(matrixIndex: 37, name: "6", x: 262, y: 81, width: 25, height: 27),
        KeyDefinition(matrixIndex: 43, name: "7", x: 300, y: 81, width: 25, height: 27),
        KeyDefinition(matrixIndex: 49, name: "8", x: 338, y: 81, width: 25, height: 27),
        KeyDefinition(matrixIndex: 55, name: "9", x: 377, y: 81, width: 25, height: 27),
        KeyDefinition(matrixIndex: 61, name: "0", x: 416, y: 81, width: 25, height: 27),
        KeyDefinition(matrixIndex: 67, name: "-", x: 453, y: 81, width: 25, height: 27),
        KeyDefinition(matrixIndex: 73, name: "=", x: 491, y: 81, width: 25, height: 27),
        KeyDefinition(matrixIndex: 79, name: "Bksp", x: 531, y: 81, width: 60, height: 27),
        KeyDefinition(matrixIndex: 85, name: "Del", x: 604, y: 81, width: 25, height: 27),

        // Row 2: QWERTY
        KeyDefinition(matrixIndex: 2, name: "Tab", x: 34, y: 120, width: 44, height: 27),
        KeyDefinition(matrixIndex: 8, name: "Q", x: 89, y: 119, width: 25, height: 27),
        KeyDefinition(matrixIndex: 14, name: "W", x: 127, y: 119, width: 25, height: 27),
        KeyDefinition(matrixIndex: 20, name: "E", x: 165, y: 119, width: 25, height: 27),
        KeyDefinition(matrixIndex: 26, name: "R", x: 204, y: 119, width: 25, height: 27),
        KeyDefinition(matrixIndex: 32, name: "T", x: 242, y: 119, width: 25, height: 27),
        KeyDefinition(matrixIndex: 38, name: "Y", x: 280, y: 119, width: 25, height: 27),
        KeyDefinition(matrixIndex: 44, name: "U", x: 318, y: 119, width: 25, height: 27),
        KeyDefinition(matrixIndex: 50, name: "I", x: 356, y: 119, width: 25, height: 27),
        KeyDefinition(matrixIndex: 56, name: "O", x: 395, y: 119, width: 25, height: 27),
        KeyDefinition(matrixIndex: 62, name: "P", x: 433, y: 119, width: 25, height: 27),
        KeyDefinition(matrixIndex: 68, name: "[", x: 471, y: 119, width: 25, height: 27),
        KeyDefinition(matrixIndex: 74, name: "]", x: 509, y: 119, width: 25, height: 27),
        KeyDefinition(matrixIndex: 80, name: "\\", x: 549, y: 119, width: 44, height: 27),
        KeyDefinition(matrixIndex: 86, name: "PgUp", x: 605, y: 120, width: 25, height: 27),

        // Row 3: Home row
        KeyDefinition(matrixIndex: 3, name: "Caps", x: 33, y: 158, width: 52, height: 27),
        KeyDefinition(matrixIndex: 9, name: "A", x: 98, y: 158, width: 25, height: 27),
        KeyDefinition(matrixIndex: 15, name: "S", x: 136, y: 158, width: 25, height: 27),
        KeyDefinition(matrixIndex: 21, name: "D", x: 174, y: 158, width: 25, height: 27),
        KeyDefinition(matrixIndex: 27, name: "F", x: 213, y: 158, width: 25, height: 27),
        KeyDefinition(matrixIndex: 33, name: "G", x: 252, y: 158, width: 25, height: 27),
        KeyDefinition(matrixIndex: 39, name: "H", x: 290, y: 158, width: 25, height: 27),
        KeyDefinition(matrixIndex: 45, name: "J", x: 327, y: 158, width: 25, height: 27),
        KeyDefinition(matrixIndex: 51, name: "K", x: 366, y: 158, width: 25, height: 27),
        KeyDefinition(matrixIndex: 57, name: "L", x: 405, y: 158, width: 25, height: 27),
        KeyDefinition(matrixIndex: 63, name: ";", x: 443, y: 158, width: 25, height: 27),
        KeyDefinition(matrixIndex: 69, name: "'", x: 481, y: 158, width: 25, height: 27),
        KeyDefinition(matrixIndex: 81, name: "Enter", x: 521, y: 158, width: 70, height: 27),
        KeyDefinition(matrixIndex: 87, name: "PgDn", x: 604, y: 159, width: 25, height: 27),

        // Row 4: Shift row
        KeyDefinition(matrixIndex: 4, name: "Shift", x: 33, y: 195, width: 72, height: 27),
        KeyDefinition(matrixIndex: 10, name: "Z", x: 116, y: 195, width: 25, height: 27),
        KeyDefinition(matrixIndex: 16, name: "X", x: 155, y: 195, width: 25, height: 27),
        KeyDefinition(matrixIndex: 22, name: "C", x: 193, y: 195, width: 25, height: 27),
        KeyDefinition(matrixIndex: 28, name: "V", x: 232, y: 195, width: 25, height: 27),
        KeyDefinition(matrixIndex: 34, name: "B", x: 270, y: 195, width: 25, height: 27),
        KeyDefinition(matrixIndex: 40, name: "N", x: 309, y: 195, width: 25, height: 27),
        KeyDefinition(matrixIndex: 46, name: "M", x: 347, y: 195, width: 25, height: 27),
        KeyDefinition(matrixIndex: 52, name: ",", x: 384, y: 195, width: 25, height: 27),
        KeyDefinition(matrixIndex: 58, name: ".", x: 424, y: 195, width: 25, height: 27),
        KeyDefinition(matrixIndex: 64, name: "/", x: 463, y: 195, width: 25, height: 27),
        KeyDefinition(matrixIndex: 70, name: "Shift", x: 502, y: 195, width: 56, height: 27),
        KeyDefinition(matrixIndex: 82, name: "↑", x: 567, y: 195, width: 25, height: 27),
        KeyDefinition(matrixIndex: 88, name: "End", x: 605, y: 195, width: 25, height: 27),

        // Row 5: Bottom row
        KeyDefinition(matrixIndex: 5, name: "Ctrl", x: 34, y: 234, width: 35, height: 27),
        KeyDefinition(matrixIndex: 11, name: "Win", x: 79, y: 234, width: 35, height: 27),
        KeyDefinition(matrixIndex: 17, name: "Alt", x: 122, y: 234, width: 35, height: 27),
        KeyDefinition(matrixIndex: 35, name: "Space", x: 174, y: 234, width: 226, height: 27),
        KeyDefinition(matrixIndex: 53, name: "RAlt", x: 414, y: 234, width: 35, height: 27),
        KeyDefinition(matrixIndex: 59, name: "Fn", x: 463, y: 234, width: 34, height: 27),
        KeyDefinition(matrixIndex: 77, name: "←", x: 529, y: 234, width: 25, height: 27),
        KeyDefinition(matrixIndex: 83, name: "↓", x: 568, y: 234, width: 25, height: 27),
        KeyDefinition(matrixIndex: 89, name: "→", x: 605, y: 234, width: 25, height: 27),
    ]

    public static let byMatrixIndex: [Int: KeyDefinition] = Dictionary(uniqueKeysWithValues: keys.map { ($0.matrixIndex, $0) })

    public static let minX: Double = 30
    public static let minY: Double = 30
    public static let totalWidth: Double = 600 // 630 - 30
    public static let totalHeight: Double = 231 // 261 - 30

    public struct ModifierOption: Sendable, Identifiable, Equatable {
        public let bit: UInt8
        public let label: String
        public let shortLabel: String
        public var id: UInt8 { bit }
    }

    public static let modifiers: [ModifierOption] = [
        ModifierOption(bit: 0x01, label: "Left Ctrl", shortLabel: "LCtrl"),
        ModifierOption(bit: 0x02, label: "Left Shift", shortLabel: "LShift"),
        ModifierOption(bit: 0x04, label: "Left Alt / Opt", shortLabel: "LAlt"),
        ModifierOption(bit: 0x08, label: "Left Win / Cmd", shortLabel: "LWin"),
        ModifierOption(bit: 0x10, label: "Right Ctrl", shortLabel: "RCtrl"),
        ModifierOption(bit: 0x20, label: "Right Shift", shortLabel: "RShift"),
        ModifierOption(bit: 0x40, label: "Right Alt / Opt", shortLabel: "RAlt"),
        ModifierOption(bit: 0x80, label: "Right Win / Cmd", shortLabel: "RWin"),
    ]

    public static let hidKeyNames: [UInt8: String] = [
        0x04: "A", 0x05: "B", 0x06: "C", 0x07: "D", 0x08: "E", 0x09: "F",
        0x0A: "G", 0x0B: "H", 0x0C: "I", 0x0D: "J", 0x0E: "K", 0x0F: "L",
        0x10: "M", 0x11: "N", 0x12: "O", 0x13: "P", 0x14: "Q", 0x15: "R",
        0x16: "S", 0x17: "T", 0x18: "U", 0x19: "V", 0x1A: "W", 0x1B: "X",
        0x1C: "Y", 0x1D: "Z",
        0x1E: "1", 0x1F: "2", 0x20: "3", 0x21: "4", 0x22: "5",
        0x23: "6", 0x24: "7", 0x25: "8", 0x26: "9", 0x27: "0",
        0x28: "Enter", 0x29: "Esc", 0x2A: "Backspace", 0x2B: "Tab", 0x2C: "Space",
        0x2D: "-", 0x2E: "=", 0x2F: "[", 0x30: "]", 0x31: "\\",
        0x32: "# (ISO)", 0x33: ";", 0x34: "'", 0x35: "`", 0x36: ",", 0x37: ".", 0x38: "/",
        0x39: "CapsLock",
        0x3A: "F1", 0x3B: "F2", 0x3C: "F3", 0x3D: "F4", 0x3E: "F5", 0x3F: "F6",
        0x40: "F7", 0x41: "F8", 0x42: "F9", 0x43: "F10", 0x44: "F11", 0x45: "F12",
        0x46: "PrtSc", 0x47: "ScrollLock", 0x48: "Pause", 0x49: "Insert",
        0x4A: "Home", 0x4B: "PgUp", 0x4C: "Delete", 0x4D: "End", 0x4E: "PgDn",
        0x4F: "→", 0x50: "←", 0x51: "↓", 0x52: "↑",
        0x53: "NumLock", 0x54: "Num /", 0x55: "Num *", 0x56: "Num -", 0x57: "Num +",
        0x58: "Num Enter", 0x59: "Num 1", 0x5A: "Num 2", 0x5B: "Num 3", 0x5C: "Num 4",
        0x5D: "Num 5", 0x5E: "Num 6", 0x5F: "Num 7", 0x60: "Num 8", 0x61: "Num 9",
        0x62: "Num 0", 0x63: "Num .", 0x64: "\\ (ISO)", 0x65: "Menu",
        0x68: "F13", 0x69: "F14", 0x6A: "F15", 0x6B: "F16", 0x6C: "F17", 0x6D: "F18",
        0x6E: "F19", 0x6F: "F20", 0x70: "F21", 0x71: "F22", 0x72: "F23", 0x73: "F24",
    ]

    public struct PresetBinding: Sendable, Identifiable, Equatable {
        public let label: String
        public let shortLabel: String
        public let binding: KeyBinding
        public var id: String { binding.hexString }
    }

    public static let mediaPresets: [PresetBinding] = [
        PresetBinding(label: "Play / Pause", shortLabel: "⏯", binding: KeyBinding(0x02, 0x00, 0x00, 0xCD)),
        PresetBinding(label: "Stop", shortLabel: "⏹", binding: KeyBinding(0x02, 0x00, 0x00, 0xB7)),
        PresetBinding(label: "Previous Track", shortLabel: "⏮", binding: KeyBinding(0x02, 0x00, 0x00, 0xB6)),
        PresetBinding(label: "Next Track", shortLabel: "⏭", binding: KeyBinding(0x02, 0x00, 0x00, 0xB5)),
        PresetBinding(label: "Volume Up", shortLabel: "Vol+", binding: KeyBinding(0x02, 0x00, 0x00, 0xE9)),
        PresetBinding(label: "Volume Down", shortLabel: "Vol−", binding: KeyBinding(0x02, 0x00, 0x00, 0xEA)),
        PresetBinding(label: "Mute", shortLabel: "Mute", binding: KeyBinding(0x02, 0x00, 0x00, 0xE2)),
        PresetBinding(label: "Screen Brightness +", shortLabel: "☀+", binding: KeyBinding(0x02, 0x00, 0x00, 0x6F)),
        PresetBinding(label: "Screen Brightness −", shortLabel: "☀−", binding: KeyBinding(0x02, 0x00, 0x00, 0x70)),
        PresetBinding(label: "Media Player", shortLabel: "Player", binding: KeyBinding(0x02, 0x00, 0x01, 0x83)),
        PresetBinding(label: "Email", shortLabel: "Mail", binding: KeyBinding(0x02, 0x00, 0x01, 0x8A)),
        PresetBinding(label: "Calculator", shortLabel: "Calc", binding: KeyBinding(0x02, 0x00, 0x01, 0x92)),
        PresetBinding(label: "Search", shortLabel: "Find", binding: KeyBinding(0x02, 0x00, 0x02, 0x21)),
        PresetBinding(label: "Browser Home", shortLabel: "Home", binding: KeyBinding(0x02, 0x00, 0x02, 0x23)),
        PresetBinding(label: "Browser Back", shortLabel: "Back", binding: KeyBinding(0x02, 0x00, 0x02, 0x24)),
        PresetBinding(label: "Browser Forward", shortLabel: "Fwd", binding: KeyBinding(0x02, 0x00, 0x02, 0x25)),
        PresetBinding(label: "Browser Stop", shortLabel: "Stop", binding: KeyBinding(0x02, 0x00, 0x02, 0x26)),
        PresetBinding(label: "Browser Refresh", shortLabel: "Reload", binding: KeyBinding(0x02, 0x00, 0x02, 0x27)),
        PresetBinding(label: "Favorites", shortLabel: "★", binding: KeyBinding(0x02, 0x00, 0x02, 0x2A)),
    ]

    public static let mousePresets: [PresetBinding] = [
        PresetBinding(label: "Left Click", shortLabel: "LClick", binding: KeyBinding(0x01, 0x01, 0x01, 0x00)),
        PresetBinding(label: "Right Click", shortLabel: "RClick", binding: KeyBinding(0x01, 0x02, 0x01, 0x00)),
        PresetBinding(label: "Middle Click", shortLabel: "MClick", binding: KeyBinding(0x01, 0x03, 0x01, 0x00)),
        PresetBinding(label: "Mouse Forward", shortLabel: "MFwd", binding: KeyBinding(0x01, 0x04, 0x01, 0x00)),
        PresetBinding(label: "Mouse Back", shortLabel: "MBack", binding: KeyBinding(0x01, 0x05, 0x01, 0x00)),
        PresetBinding(label: "Double Click", shortLabel: "2xClick", binding: KeyBinding(0x01, 0x01, 0x02, 0x00)),
        PresetBinding(label: "Scroll Up", shortLabel: "Scr↑", binding: KeyBinding(0x01, 0x08, 0x00, 0x00)),
        PresetBinding(label: "Scroll Down", shortLabel: "Scr↓", binding: KeyBinding(0x01, 0x09, 0x00, 0x00)),
    ]

    public static let specialPresets: [PresetBinding] = [
        PresetBinding(label: "Lock Win Key", shortLabel: "LockWin", binding: KeyBinding(0x07, 0x00, 0x00, 0x01)),
        PresetBinding(label: "Lock Keyboard", shortLabel: "LockKB", binding: KeyBinding(0x07, 0x00, 0x00, 0x02)),
        PresetBinding(label: "Bluetooth Slot 1", shortLabel: "BT1", binding: KeyBinding(0x07, 0x00, 0x00, 0x05)),
        PresetBinding(label: "Bluetooth Slot 2", shortLabel: "BT2", binding: KeyBinding(0x07, 0x00, 0x00, 0x06)),
        PresetBinding(label: "Bluetooth Slot 3", shortLabel: "BT3", binding: KeyBinding(0x07, 0x00, 0x00, 0x07)),
        PresetBinding(label: "2.4 GHz Mode", shortLabel: "2.4G", binding: KeyBinding(0x07, 0x00, 0x00, 0x08)),
        PresetBinding(label: "Battery Gauge", shortLabel: "Batt", binding: KeyBinding(0x07, 0x00, 0x00, 0x11)),
        PresetBinding(label: "Windows Mode", shortLabel: "WinM", binding: KeyBinding(0x07, 0x00, 0x00, 0x18)),
        PresetBinding(label: "Android Mode", shortLabel: "AndM", binding: KeyBinding(0x07, 0x00, 0x00, 0x19)),
        PresetBinding(label: "macOS Mode", shortLabel: "MacM", binding: KeyBinding(0x07, 0x00, 0x00, 0x1A)),
        PresetBinding(label: "Next Light Effect", shortLabel: "FX⟳", binding: KeyBinding(0x08, 0x00, 0x00, 0x00)),
        PresetBinding(label: "Side Light Mode", shortLabel: "Side", binding: KeyBinding(0x08, 0x00, 0x00, 0x01)),
        PresetBinding(label: "Cycle Effect Color", shortLabel: "Color", binding: KeyBinding(0x08, 0x02, 0x00, 0x00)),
        PresetBinding(label: "LED Brightness +", shortLabel: "LED+", binding: KeyBinding(0x08, 0x03, 0x01, 0x00)),
        PresetBinding(label: "LED Brightness −", shortLabel: "LED−", binding: KeyBinding(0x08, 0x03, 0x02, 0x00)),
        PresetBinding(label: "Effect Speed +", shortLabel: "SPD+", binding: KeyBinding(0x08, 0x04, 0x01, 0x00)),
        PresetBinding(label: "Effect Speed −", shortLabel: "SPD−", binding: KeyBinding(0x08, 0x04, 0x02, 0x00)),
    ]

    public static let knownSafeSpecialBindings: Set<KeyBinding> = {
        var set = Set(specialPresets.map(\.binding))
        set.insert(KeyBinding(0x07, 0x00, 0x00, 0x04)) // Factory reset (read-only allowed; protected from removal)
        set.insert(KeyBinding(0x07, 0x00, 0x00, 0x0A)) // OEM stock Fn+G
        return set
    }()

    public static func describe(_ binding: KeyBinding) -> (short: String, long: String) {
        if binding.isDisabled { return ("—", "Disabled") }
        if binding.isFnKey { return ("Fn", "Fn (Layer Toggle)") }
        if binding.isFactoryResetCombo { return ("Reset", "Factory Reset (hold)") }

        for preset in mediaPresets + mousePresets + specialPresets where preset.binding == binding {
            return (preset.shortLabel, preset.label)
        }

        if binding.b0 == 0x00 {
            var parts: [String] = []
            for mod in modifiers where (binding.b1 & mod.bit) != 0 {
                parts.append(mod.shortLabel)
            }
            if binding.b2 != 0, let name = hidKeyNames[binding.b2] {
                parts.append(name)
            }
            if binding.b3 != 0 {
                parts.append(hidKeyNames[binding.b3] ?? String(format: "0x%02X", binding.b3))
            }
            if !parts.isEmpty {
                let text = parts.joined(separator: "+")
                return (text, text)
            }
        }

        if binding.b0 == 0x03 {
            return ("M\(binding.b3)", "Macro #\(binding.b3)")
        }

        return (String(format: "%02X", binding.b0), "Raw [\(binding.hexString)]")
    }

    /// Stock ANSI baseline matrices for Demo Mode and MockHIDTransport.
    public static func makeDemoBaseMatrix(count: Int = 504) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: count)
        let stock: [(Int, KeyBinding)] = [
            (0, KeyBinding(0, 0, 0, 0x29)), (12, KeyBinding(0, 0, 0, 0x3A)), (18, KeyBinding(0, 0, 0, 0x3B)),
            (24, KeyBinding(0, 0, 0, 0x3C)), (30, KeyBinding(0, 0, 0, 0x3D)), (36, KeyBinding(0, 0, 0, 0x3E)),
            (42, KeyBinding(0, 0, 0, 0x3F)), (48, KeyBinding(0, 0, 0, 0x40)), (54, KeyBinding(0, 0, 0, 0x41)),
            (60, KeyBinding(0, 0, 0, 0x42)), (66, KeyBinding(0, 0, 0, 0x43)), (72, KeyBinding(0, 0, 0, 0x44)),
            (78, KeyBinding(0, 0, 0, 0x45)),
            (1, KeyBinding(0, 0, 0, 0x35)), (7, KeyBinding(0, 0, 0, 0x1E)), (13, KeyBinding(0, 0, 0, 0x1F)),
            (19, KeyBinding(0, 0, 0, 0x20)), (25, KeyBinding(0, 0, 0, 0x21)), (31, KeyBinding(0, 0, 0, 0x22)),
            (37, KeyBinding(0, 0, 0, 0x23)), (43, KeyBinding(0, 0, 0, 0x24)), (49, KeyBinding(0, 0, 0, 0x25)),
            (55, KeyBinding(0, 0, 0, 0x26)), (61, KeyBinding(0, 0, 0, 0x27)), (67, KeyBinding(0, 0, 0, 0x2D)),
            (73, KeyBinding(0, 0, 0, 0x2E)), (79, KeyBinding(0, 0, 0, 0x2A)), (85, KeyBinding(0, 0, 0, 0x4C)),
            (2, KeyBinding(0, 0, 0, 0x2B)), (8, KeyBinding(0, 0, 0, 0x14)), (14, KeyBinding(0, 0, 0, 0x1A)),
            (20, KeyBinding(0, 0, 0, 0x08)), (26, KeyBinding(0, 0, 0, 0x15)), (32, KeyBinding(0, 0, 0, 0x17)),
            (38, KeyBinding(0, 0, 0, 0x1C)), (44, KeyBinding(0, 0, 0, 0x18)), (50, KeyBinding(0, 0, 0, 0x0C)),
            (56, KeyBinding(0, 0, 0, 0x12)), (62, KeyBinding(0, 0, 0, 0x13)), (68, KeyBinding(0, 0, 0, 0x2F)),
            (74, KeyBinding(0, 0, 0, 0x30)), (80, KeyBinding(0, 0, 0, 0x31)), (86, KeyBinding(0, 0, 0, 0x4B)),
            (3, KeyBinding(0, 0, 0, 0x39)), (9, KeyBinding(0, 0, 0, 0x04)), (15, KeyBinding(0, 0, 0, 0x16)),
            (21, KeyBinding(0, 0, 0, 0x07)), (27, KeyBinding(0, 0, 0, 0x09)), (33, KeyBinding(0, 0, 0, 0x0A)),
            (39, KeyBinding(0, 0, 0, 0x0B)), (45, KeyBinding(0, 0, 0, 0x0D)), (51, KeyBinding(0, 0, 0, 0x0E)),
            (57, KeyBinding(0, 0, 0, 0x0F)), (63, KeyBinding(0, 0, 0, 0x33)), (69, KeyBinding(0, 0, 0, 0x34)),
            (81, KeyBinding(0, 0, 0, 0x28)), (87, KeyBinding(0, 0, 0, 0x4E)),
            (4, KeyBinding(0, 0x02, 0, 0)), (10, KeyBinding(0, 0, 0, 0x1D)), (16, KeyBinding(0, 0, 0, 0x1B)),
            (22, KeyBinding(0, 0, 0, 0x06)), (28, KeyBinding(0, 0, 0, 0x19)), (34, KeyBinding(0, 0, 0, 0x05)),
            (40, KeyBinding(0, 0, 0, 0x11)), (46, KeyBinding(0, 0, 0, 0x10)), (52, KeyBinding(0, 0, 0, 0x36)),
            (58, KeyBinding(0, 0, 0, 0x37)), (64, KeyBinding(0, 0, 0, 0x38)), (70, KeyBinding(0, 0x20, 0, 0)),
            (82, KeyBinding(0, 0, 0, 0x52)), (88, KeyBinding(0, 0, 0, 0x4D)),
            (5, KeyBinding(0, 0x01, 0, 0)), (11, KeyBinding(0, 0x08, 0, 0)), (17, KeyBinding(0, 0x04, 0, 0)),
            (35, KeyBinding(0, 0, 0, 0x2C)), (53, KeyBinding(0, 0x40, 0, 0)), (59, KeyBinding(0x0D, 0, 0, 0)),
            (77, KeyBinding(0, 0, 0, 0x50)), (83, KeyBinding(0, 0, 0, 0x51)), (89, KeyBinding(0, 0, 0, 0x4F)),
        ]
        for (idx, binding) in stock where idx * 4 + 3 < count {
            bytes[idx * 4] = binding.b0
            bytes[idx * 4 + 1] = binding.b1
            bytes[idx * 4 + 2] = binding.b2
            bytes[idx * 4 + 3] = binding.b3
        }
        if count == 512 {
            bytes[510] = 0x5A
            bytes[511] = 0xA5
        }
        return bytes
    }

    public static func makeDemoFnMatrix(count: Int = 504) -> [UInt8] {
        var bytes = makeDemoBaseMatrix(count: count)
        let overrides: [(Int, KeyBinding)] = [
            (0, KeyBinding(0x07, 0x00, 0x00, 0x04)),   // Esc -> Factory Reset
            (1, KeyBinding(0x07, 0x00, 0x00, 0x08)),   // ` -> 2.4G
            (7, KeyBinding(0x07, 0x00, 0x00, 0x05)),   // 1 -> BT1
            (13, KeyBinding(0x07, 0x00, 0x00, 0x06)),  // 2 -> BT2
            (19, KeyBinding(0x07, 0x00, 0x00, 0x07)),  // 3 -> BT3
            (8, KeyBinding(0x07, 0x00, 0x00, 0x19)),   // Q -> Android
            (14, KeyBinding(0x07, 0x00, 0x00, 0x18)),  // W -> Windows
            (20, KeyBinding(0x07, 0x00, 0x00, 0x1A)),  // E -> macOS
            (34, KeyBinding(0x07, 0x00, 0x00, 0x11)),  // B -> Battery Gauge
            (11, KeyBinding(0x07, 0x00, 0x00, 0x01)),  // Win -> Lock Win
            (80, KeyBinding(0x08, 0x00, 0x00, 0x00)),  // \ -> Cycle Effect
            (4, KeyBinding(0x08, 0x00, 0x00, 0x01)),   // LShift -> Side Light
            (2, KeyBinding(0x08, 0x02, 0x00, 0x00)),   // Tab -> Cycle Color
            (82, KeyBinding(0x08, 0x03, 0x01, 0x00)),  // Up -> Bright+
            (83, KeyBinding(0x08, 0x03, 0x02, 0x00)),  // Down -> Bright-
            (89, KeyBinding(0x08, 0x04, 0x01, 0x00)),  // Right -> Speed+
            (77, KeyBinding(0x08, 0x04, 0x02, 0x00)),  // Left -> Speed-
            (48, KeyBinding(0x02, 0x00, 0x00, 0xB6)),  // F7 -> Prev
            (54, KeyBinding(0x02, 0x00, 0x00, 0xCD)),  // F8 -> Play/Pause
            (60, KeyBinding(0x02, 0x00, 0x00, 0xB5)),  // F9 -> Next
            (66, KeyBinding(0x02, 0x00, 0x00, 0xE2)),  // F10 -> Mute
            (72, KeyBinding(0x02, 0x00, 0x00, 0xEA)),  // F11 -> Vol-
            (78, KeyBinding(0x02, 0x00, 0x00, 0xE9)),  // F12 -> Vol+
        ]
        for (idx, binding) in overrides where idx * 4 + 3 < count {
            bytes[idx * 4] = binding.b0
            bytes[idx * 4 + 1] = binding.b1
            bytes[idx * 4 + 2] = binding.b2
            bytes[idx * 4 + 3] = binding.b3
        }
        if count == 512 {
            bytes[510] = 0x5A
            bytes[511] = 0xA5
        }
        return bytes
    }
}
