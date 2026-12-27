# OpenWASD

**Website & Live Gamepad Tester:** https://www.openwasd.com

**Free, open-source, cross-platform universal controller remapper** (a reWASD alternative) built with **Flutter** (cross-platform desktop UI) and **Rust** (low-latency native input/virtual-controller engine).

Use **any Bluetooth or wired controller** — including **Google Stadia Controller (USB & Bluetooth LE)**, Sony DualSense / DualShock 4, Nintendo Switch Pro / Joy-Con, Valve Steam Controller, Xbox, 8BitDo, and generic HID/DirectInput gamepads — in **any video game on Windows, Linux, or macOS** as a Virtual Xbox 360 controller, Virtual DualShock 4, or Keyboard & Mouse.

---

## Features

- **Universal Controller Input**:
  - Dedicated raw HID decoders for **Google Stadia Controller (`18D1:9400`, USB & Bluetooth LE)** (including **Assistant**, **Capture**, **Stadia Guide**, analog triggers, and dual-motor rumble), **Sony DualShock 4**, and **Sony DualSense**.
  - Universal fallback (`gilrs` on Windows/macOS, `evdev` on Linux) for any other wired or Bluetooth gamepad.
- **Virtual Controller & Hybrid Output**:
  - **Virtual Xbox 360 (XInput)** — works out of the box with Steam, Xbox Game Pass, Epic Games, GOG, and emulators.
  - **Virtual PlayStation DualShock 4** — for PlayStation button prompts and Remote Play.
  - **Keyboard & Mouse** — turn any controller into a Steam Controller-style WASD + Mouse aim setup.
  - **Hybrid Xbox 360 + KB/Mouse** — play natively as an Xbox 360 controller while mapping extra buttons (e.g., Stadia **Capture** → `F12` screenshot, Stadia **Assistant** → Hold for Desktop Mouse & Media controls!).
- **reWASD-Style Power Features**:
  - **4 Shift Layers** per profile (Hold or Toggle modifier to switch all buttons, sticks, and triggers on the fly).
  - **Analog Stick Curves & Deadzones**: Inner radial deadzone, outer saturation, 5 curve presets (`Linear`, `Smooth`, `Aggressive`, `Delayed`, `Precision`), sensitivity, axis inversion, and live deflection plotter.
  - **Hair-Triggers**: Instant digital snap or custom full-pull threshold for FPS games.
  - **Turbo (Rapid Fire)** with configurable Hz/ms interval, **Toggle** latching, and timed **Macro / Combo** sequences.
  - **Shareable JSON Profiles**: Import/export profiles cleanly across Windows, Linux, and macOS.
  - **Built-in Virtual Test Pad**: Test every button, shift layer, curve, and macro directly inside the UI without even plugging in a controller.

---

## Architecture

```
openwasd/
├── app/                     # Flutter cross-platform desktop UI (Windows, macOS, Linux)
│   └── lib/
│       ├── models/          # Strongly-typed JSON IPC models
│       ├── services/        # WebSocket IPC client + auto-spawning engine manager
│       ├── widgets/         # Interactive Controller Canvas, Binding Inspector, Curve Chart, Test Pad
│       └── screens/         # Mapper, Sticks & Triggers, Profiles, Devices & Driver Setup
├── engine/                  # Rust 125 Hz remapping daemon (`openwasd-engine`)
│   └── src/
│       ├── controllers.rs   # VID/PID database + Google Stadia / DS4 / DualSense HID decoders
│       ├── curves.rs        # Deadzone, response curves, hair-trigger math
│       ├── remapper.rs      # Stateful Shift Layers, Turbo, Toggle, Macros, Hybrid outputs
│       ├── presets.rs       # Built-in presets (Stadia->Xbox360, DS4, Steam KB+Mouse, FPS Pro)
│       ├── storage.rs       # OS config directory JSON persistence
│       ├── ipc.rs           # Local WebSocket JSON-RPC & telemetry server (127.0.0.1:41937)
│       └── platform/
│           ├── windows.rs   # HIDAPI + gilrs + ViGEmBus (Xbox 360/DS4) + Win32 SendInput
│           ├── linux.rs     # Native evdev + EVIOCGRAB hiding + kernel /dev/uinput
│           └── macos.rs     # IOKit HIDAPI + CoreGraphics CGEvent KB/Mouse
├── scripts/                 # One-command OS build scripts & Linux udev rules
└── .github/workflows/       # Automated CI builds for Windows, macOS, and Linux
```

---

## Windows Quick Start (Primary Target — Google Stadia & Any Controller)

### 1. One-Time Free Virtual Driver Setup on Windows
To let Windows games see a real Virtual Xbox 360 / DualShock 4 controller (just like reWASD does internally):

1. **Install ViGEmBus** (free, open-source signed virtual controller driver):
   - Download & run the latest installer from [nefarius/ViGEmBus Releases](https://github.com/nefarius/ViGEmBus/releases/latest).
2. **Install HidHide** (free, open-source — prevents "double input" in games that read both DirectInput and XInput):
   - Download & run from [nefarius/HidHide Releases](https://github.com/nefarius/HidHide/releases/latest).
   - Open **HidHide Configuration Client**:
     - Under **Applications**, add `openwasd-engine.exe`.
     - Under **Devices**, check your physical controller (e.g., *Google LLC Stadia Controller* or *HID-compliant game controller*) and enable **Enable device hiding**.

### 2. Build & Run on Windows
Prerequisites: [Rust](https://rustup.rs/), [Flutter SDK](https://docs.flutter.dev/get-started/install/windows/desktop), and Visual Studio 2022 with **Desktop development with C++**.

```powershell
# Build both Rust engine + Flutter Windows app into a portable Release folder:
.\scripts\build-windows.ps1

# Launch the app:
.\app\build\windows\x64\runner\Release\openwasd_app.exe
```

Or during development (in two terminals):
```powershell
# Terminal 1: Start the Rust engine
cd engine
cargo run

# Terminal 2: Launch the Flutter desktop app
cd app
flutter run -d windows
```

### Using a Google Stadia Controller as an Xbox 360 Controller
1. Pair your Bluetooth-unlocked Stadia Controller in Windows Bluetooth Settings (or plug it in via USB-C).
2. Launch **OpenWASD** → select **Google Stadia Controller** under **Devices**.
3. Keep the default **Google Stadia → Xbox 360 (Universal)** preset selected and click **APPLY REMAP**.
4. Play any game (Steam, Xbox Game Pass, Epic, emulators):
   - All buttons, sticks, and analog triggers work natively as an **Xbox 360** controller.
   - Press **Capture** for an instant **F12** screenshot.
   - Hold **Assistant** to switch to **Shift Layer 1 (Desktop & Media)** — Right Stick moves the mouse, A/B are Left/Right Click, D-pad controls Volume & Play/Pause, RB is Alt+Tab!

---

## Linux Setup (Native Kernel Drivers — Zero Third-Party Installers)

Linux includes both `evdev` (with exclusive `EVIOCGRAB` double-input prevention) and `uinput` (Virtual Xbox 360 / DS4 / Keyboard & Mouse) built directly into the kernel.

```bash
# 1. Install udev rules for non-root /dev/uinput and Stadia/PS/Switch HID permissions:
sudo cp scripts/99-openwasd.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules && sudo udevadm trigger
sudo usermod -aG input "$USER"   # log out & back in once

# 2. Build and bundle:
./scripts/build-linux.sh
```

---

## macOS Setup

```bash
./scripts/build-macos.sh
```
Grant **Accessibility** and **Input Monitoring** permissions to OpenWASD in **System Settings → Privacy & Security** for Keyboard & Mouse remapping. *(Note: Virtual Xbox/DS4 gamepads on macOS additionally require an Apple-signed DriverKit virtual HID extension.)*

---

## Running Tests

```bash
# Rust engine unit tests (Stadia/DS4/DualSense HID decoding, curves, shift layers, turbo, toggle, macros, storage)
cd engine && cargo test

# Flutter widget & state tests
cd app && flutter test
```

## License

MIT — 100% free and open-source forever.
