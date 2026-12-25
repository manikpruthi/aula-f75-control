# Aula F75 Control

A lightweight, native macOS **pure AppKit** + IOKit utility for safely configuring the AULA F75 mechanical keyboard without Windows software or Chrome WebHID.

![Aula F75 Control Overview (Dark)](docs/screenshots/overview-dark.png)

<p align="center">
  <img src="docs/screenshots/lighting-dark.png" width="49%" alt="Lighting effects" />
  <img src="docs/screenshots/perkey-dark.png" width="49%" alt="Per-Key RGB painter" />
</p>

![Key Remap Editor](docs/screenshots/keymap-dark.png)

## Features

- **Overview & Device Settings:** Connection transport badge (`USB Wired`, `2.4 GHz Dongle`, or read-only `Bluetooth LE`), battery readout with charging bit and raw `0x4A` hex bytes, OS mode (`macOS` / `Windows` / `Android`), rotary knob mode (`Media` / `Lighting`), Win/Cmd key lock, white side light bar mode, and backlight sleep timeout (with confirmation before disabling sleep).
- **Lighting Effects & Palettes:** All 16 verified hardware firmware effects plus `Off` and `Custom Per-Key`, per-effect brightness (`0–9`), speed (`0–4`), multicolor toggle, and editable 7-swatch RGB palettes.
- **Per-Key RGB Painter:** Interactive 80-key visual F75 layout drawn in a single CoreGraphics pass (0 child subviews) with click/drag selection, quick color swatches, `Paint Selected`, `Paint All`, `Rainbow`, and two-color `Gradient` presets.
- **Key Remapping (Base & Fn Layers):** Inspect and remap keys on both layers to standard keys/modifier combos, media controls, mouse actions, safe lighting/special functions, or disabled.
- **Backups & Audit Log:** Immutable first-read factory backup, automatic pre-write backups stored as compact Base64 JSON (~2.7 KB each; still decodes legacy byte-array JSON), lazy disk loading, JSON export/import, safe cross-transport restore staging, and a live safety audit log.
- **Built-in Demo Mode:** Launch with `AULA_F75_DEMO=1` to preview every screen against an isolated simulated keyboard without touching real hardware or preferences.

## Safety guarantees

This utility is designed so it cannot brick your keyboard:

1. **Zero firmware-flash or factory-reset opcodes:** Wireless factory reset (`0x06`), wired firmware reads (`0x88`, `0x8B`, `0x8E`, `0x91`), and arbitrary `0x08` writes do not exist in the command enums.
2. **Bluetooth LE is strictly read-only:** Every write call fails with `bluetoothWriteForbidden` before touching IOKit, because macOS drops multi-packet BLE replies from the F75.
3. **Read-Modify-Write + strict byte allowlist:** Every commit reads fresh state from hardware, verifies magic trailers (`5A A5`), patches only allowlisted offsets (preserving transport-specific bytes like byte `14` and palette/matrix tails), and rejects any unexpected diff.
4. **Automatic backups before every write:** An immutable first-read backup and a timestamped pre-write backup are written atomically before any bytes leave the app.
5. **Byte-for-byte read-back verification:** After writing (plus the required settle delay and wired palette LED latch commit), every modified block is re-read and verified byte-for-byte.
6. **Protected recovery keys:** Dynamically scans the live matrix so `Fn` (index `53` or `59` depending on board revision), Base `Esc`, and Fn+`Esc` (`07 00 00 04`) cannot be overwritten.

> **Hardware recovery:** If your keyboard ever feels stuck, hold **Fn + Esc** for 3–5 seconds to trigger the keyboard's built-in factory reset.

## Performance

Rewritten from SwiftUI to **pure AppKit** (no `-framework SwiftUI` linked, single CoreGraphics `KeyboardCanvasView`, lazy tab views that release inactive tabs on switch, `IOHIDManager` closed immediately when idle, lazy Base64 backups, `-Osize` + `strip -x`, and `malloc_zone_pressure_relief(nil, 0)` on idle/resign-active/memory-pressure). Quits completely when you close the window (0 MB background usage).

Measured in foreground Demo Mode (`open -n --env AULA_F75_DEMO=1 "/Applications/Aula F75 Control.app"`, settled 3s, Apple Silicon macOS 27.3):

| Metric | SwiftUI v1 | Pure AppKit v2 | Change |
| --- | --- | --- | --- |
| Physical footprint (`footprint`) | 47.0 MB | **38.8 MB** | **−17%** |
| Heap allocated (`heap -s`) | 39.0 MB (201,462 nodes) | **28.9 MB (153,402 nodes)** | **−26% (−24% nodes)** |
| Swift Metadata (`heap -s`) | 4.0 MB | **1.5 MB** | **−62%** |
| DMG size | 1.6 MB | **1.0 MB** | **−37%** |
| Idle CPU (`ps`) | 0.0% | **0.0%** | — |

The remaining ~39 MB is macOS 27.3 AppKit's own baseline (AppKit internally loads `SwiftUICore` and `CoreSVG` for Liquid Glass controls and SF Symbols; the app's own live state is a few kilobytes).

## Requirements

- macOS 14.0 (Sonoma) or later (universal binary: Apple Silicon `arm64` + Intel `x86_64`)
- AULA F75 keyboard connected via:
  - **USB-C cable** (`258A:010C`) — full read/write support
  - **2.4 GHz USB dongle** (`3554:FA09`) — full read/write support when awake
  - **Bluetooth LE** (`3554:FA07`) — strictly read-only (battery readout only)

## Install

### Prebuilt DMG

1. Download `AulaF75Control-1.0.0.dmg` from Releases (or build it below).
2. Open the DMG and drag **Aula F75 Control** to **Applications**.
3. If macOS blocks an ad-hoc build on first open, go to **System Settings → Privacy & Security** and click **Open Anyway**.

### CI / Self-signed build

Run the **Verify and Package** GitHub Actions workflow (`workflow_dispatch`, with `self_sign=true` by default on `main`) to build, test, package, and self-sign the `arm64` DMG using the `local-signing` environment (`MAC_SIGN_P12` and `MAC_SIGN_PASSWORD`), producing `aula-f75-control-macos-arm64-self-signed`.

### Build from source

```bash
swift test        # Run protocol & safety unit tests
./build.sh        # Build universal debug app into ~/Library/Caches/AulaF75ControlBuild/
./package.sh      # Build universal -Osize stripped release DMG into release/AulaF75Control-1.0.0.dmg
```

## Permissions

| Permission | Why it is needed |
| --- | --- |
| **Input Monitoring** | Required by macOS TCC so `IOKit` can open the AULA F75's composite vendor HID interface (`258A:010C` / `3554:FA09`). Enable it in **System Settings → Privacy & Security → Input Monitoring**, then refresh or reopen the app. |

You can also run a strictly read-only hardware check from Terminal without launching the GUI:

```bash
"/Applications/Aula F75 Control.app/Contents/MacOS/AulaF75Control" --probe-readonly
```

## Usage

| Action | Shortcut / Control |
| --- | --- |
| Refresh live state from keyboard | `⌘R` or toolbar **Refresh** |
| Stage changes | Edit settings, lighting, per-key RGB, or keymap |
| Inspect exact allowlisted byte diff | **Preview Diff** in bottom bar |
| Write & verify byte-for-byte | `⌘S` / `Return` or **Apply to Keyboard** |
| Discard staged edits | `⌘⌫` or **Discard** |
| Save / export / import backups | **Backups & Safety** tab |
| Check hardware battery gauge | Hold **Fn + B** on the keyboard (`1–0` green LEDs) |

## Battery reporting (`0x4A`)

Over the 2.4 GHz dongle, the app waits 150 ms after the `0x07` awake check and reads at least 2 bytes from command `0x4A`:

- `data[0]`: firmware battery percentage (`1–100`; `0` is ignored as invalid).
- `data[1] & 0x10`: charging cable connected flag.

The Overview card and Safety Audit Log display the exact raw `0x4A` hex bytes (e.g. `64 01`). Because the AULA F75 uses a coarse firmware voltage curve for its 4000 mAh battery, it commonly stays at **100%** for days across both 2.4 GHz and Bluetooth before dropping. Press **Fn + B** on the keyboard to inspect the onboard LED bar (`1–0` lit ≈ 100%, `1–5` ≈ 50%, `1–3` ≈ 30%).

## How it works

The project splits pure protocol/safety logic (`AulaF75Core`) from the pure AppKit interface (`AulaF75Control`):

- **`ProtocolCodec.swift`** encodes and decodes both transports (`DongleCommand` over 20-byte Report `0x13` with checksums and echo ACKs; `WiredCommand` over 520-byte Feature Report `0x06` with model ID verification).
- **`SafetyValidator.swift`** enforces trailer validation (`5A A5`), allowlisted byte diffs, valid effect/sleep/key-binding ranges, dynamic `Fn`/`Esc`/`Fn+Esc` locking, and safe cross-transport patching.
- **`KeyboardController.swift`** orchestrates `read fresh → validate → backup → patch → write → settle → read-back verify` and logs every step (capped at 100 entries).
- **`BackupStore.swift`** stores atomic Base64 JSON backups in `~/Library/Application Support/AulaF75Control/Backups` (isolated to `AulaF75ControlDemo/Backups` in demo mode) and loads only lightweight metadata until restore/export.

## Project layout

```text
aula-f75-control/
├── Package.swift
├── build.sh                     # Universal arm64 + x86_64 Swift 6 app builder (-Osize + strip)
├── package.sh                   # Versioned release DMG packager
├── .github/
│   ├── scripts/
│   │   └── sign-pack-app.sh
│   └── workflows/
│       └── verify-and-package.yml
├── Resources/
│   ├── Info.plist
│   └── AppIcon.icns
├── scripts/
│   └── make_icon.py
├── Sources/
│   ├── AulaF75Core/             # Pure protocol, safety guards, backups, IOKit transport
│   │   ├── Models.swift
│   │   ├── F75Layout.swift
│   │   ├── ProtocolCodec.swift
│   │   ├── SafetyValidator.swift
│   │   ├── BackupStore.swift
│   │   ├── HIDTransport.swift
│   │   └── KeyboardController.swift
│   └── AulaF75Control/          # Pure AppKit macOS app (no SwiftUI linked)
│       ├── main.swift
│       ├── AppController.swift
│       ├── MainWindowController.swift
│       ├── KeyboardCanvasView.swift
│       ├── OverviewTabView.swift
│       ├── LightingTabView.swift
│       ├── PerKeyRGBTabView.swift
│       ├── KeyRemapTabView.swift
│       ├── BackupsSafetyTabView.swift
│       ├── UIHelpers.swift
│       └── Snapshot.swift
├── Tests/
│   └── AulaF75CoreTests/
│       └── ProtocolAndSafetyTests.swift
└── docs/
    └── screenshots/
```

## Known limitations

- **Coarse firmware battery gauge:** The AULA F75's own firmware often reports `100%` for days on both 2.4 GHz (`0x4A`) and Bluetooth before dropping. Use **Fn + B** for an on-board check.
- **Bluetooth LE is read-only:** Battery level is read from `system_profiler SPBluetoothDataType -json`; configuration reads/writes require the USB-C cable or 2.4 GHz dongle.
- **No live audio visualizer / software macros:** Intentionally focused on safe, persistent onboard keyboard settings.
- **Self-signing in CI:** Local builds use an identifier-pinned ad-hoc signature (`=designated => identifier "com.manikpruthi.aula-f75-control"`). Dispatch `.github/workflows/verify-and-package.yml` with `-f self_sign=true` on `main` (requires `MAC_SIGN_P12` and `MAC_SIGN_PASSWORD` in the `local-signing` environment) so macOS Input Monitoring grants persist across updates.

## License

[MIT](LICENSE)
