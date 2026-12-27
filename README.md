# OpenWASD

**Website:** https://www.openwasd.com  
**Organization:** https://github.com/OpenWASD  
**Website Repo:** https://github.com/OpenWASD/website

**OpenWASD** is a free, MIT-licensed, cross-platform universal controller converter built with a **Flutter** desktop UI (`app/`) and a **125 Hz Rust** native engine (`engine/`).

Connect any Bluetooth or wired USB controller — including the **Google Stadia Controller (`18D1:9400`, Bluetooth LE & USB)**, Sony DualSense / DualShock 4, Nintendo Switch Pro, Xbox, 8BitDo, or generic HID/DirectInput pads — and convert it into a **Virtual Xbox 360**, **DualShock**, **Switch**, or **Keyboard & Mouse** layout recognized out of the box by Steam, Xbox PC, Epic Games, and emulators.

---

## Features

- **Automatic Bluetooth & USB Controller Detection**:
  - Dedicated raw HID decoders for **Google Stadia Controller (`18D1:9400`, Bluetooth LE HOGP & USB)**, **Sony DualShock 4**, and **Sony DualSense**.
  - Universal fallback (`gilrs` on Windows/macOS, `evdev` on Linux) for any other wired or Bluetooth gamepad, with automatic hot-plug rescanning.
  - Automatically switches the detected-device box into a selector dropdown whenever **2 or more physical controllers** are connected.
- **One-Click Profile Conversion & Global Stop**:
  - Click any target square (**Xbox 360 Controller**, **DualShock Controller**, **Switch Controller**, or **More Controllers ▾ → Keyboard & Mouse**) to start converting immediately.
  - Target squares stay greyed out and disabled until an input controller is detected.
  - Always-visible global **Stop Converting** button in the top bar.
- **Live Controller Outline & I/O Monitor**:
  - Renders a live controller outline (custom **Google Stadia** outline when Stadia is connected, clean vector outline for other pads) with glowing button presses, real-time thumbstick motion, and L2/R2 analog trigger bars.
  - Side-by-side **Live Input & Output Monitor** plus driver status bar.
  - Built-in **Virtual Test Pad** (under **More Controllers ▾**) to test profiles without hardware.
- **Clean Frameless Desktop Window**:
  - Fixed `884×780`, non-scrolling, seamless draggable header with Minimize and Close controls.
- **Low-Overhead Native Rust Engine**:
  - Runs at 125 Hz over a local WebSocket JSON-RPC bridge (`ws://127.0.0.1:41937`), skipping redundant idle driver and telemetry updates to keep CPU usage near zero.

---

## Repository Structure

```text
openwasd/
├── app/                              # Flutter desktop UI (Windows, Linux, macOS)
│   ├── assets/
│   │   ├── brand/openwasd_icon.png   # App brand icon
│   │   └── controllers/stadia_outline.png
│   └── lib/
│       ├── main.dart                 # App entrypoint
│       ├── models/openwasd_models.dart
│       ├── screens/home_shell.dart   # Seamless header, square conversion row, live I/O monitor
│       ├── services/
│       │   ├── engine_client.dart    # WebSocket client + auto-spawning Rust engine
│       │   └── window_controls.dart  # Native frameless window bridge (minimize/close/drag)
│       ├── theme/app_theme.dart
│       └── widgets/controller_outline.dart
├── engine/                           # Rust native controller engine (`openwasd-engine`)
│   └── src/
│       ├── controllers.rs            # VID/PID database + Stadia / DS4 / DualSense HID decoders
│       ├── curves.rs                 # Stick deadzones, response curves, trigger thresholds
│       ├── ipc.rs                    # Local WebSocket JSON-RPC & telemetry server (127.0.0.1:41937)
│       ├── model.rs                  # Shared input, output, profile, and device models
│       ├── presets.rs                # Built-in profiles (Xbox 360, DualShock, Switch, KB & Mouse)
│       ├── remapper.rs               # Input-to-output mapping engine
│       ├── storage.rs                # Local profile persistence
│       └── platform/
│           ├── windows.rs            # HIDAPI + gilrs + ViGEmBus (Xbox 360) + Win32 SendInput
│           ├── linux.rs              # Native evdev + EVIOCGRAB + kernel /dev/uinput
│           └── macos.rs              # IOKit HIDAPI + CoreGraphics CGEvent KB/Mouse
├── scripts/                          # OS build scripts, Windows Inno Setup installer, Linux udev rules
└── .github/workflows/                # Automated CI builds and releases (Windows, Linux, macOS)
```

---

## Windows Quick Start (Google Stadia & Any Controller)

### 1. Recommended — Windows Executable Installer (`OpenWASD-Setup-x64.exe`)
Download **`OpenWASD-Setup-x64.exe`** from [GitHub Releases](https://github.com/OpenWASD/openwasd/releases) (or [GitHub Actions](https://github.com/OpenWASD/openwasd/actions)) and run it:
- Automatically detects which Windows dependencies are missing on your PC.
- Prompts you to download and install **ViGEmBus (`v1.22.0`)**, optional **HidHide (`v1.5.230`)** (to prevent double input), and **Microsoft Visual C++ x64 Runtime** directly from their official releases before installing **OpenWASD** itself.

### 2. Local Development in VS Code
Prerequisites: [VS Code](https://code.visualstudio.com/), [Rust (`rustup`)](https://rustup.rs/), [Flutter SDK](https://docs.flutter.dev/get-started/install/windows/desktop), and the headless **Microsoft C++ Build Tools** (Desktop development with C++ workload — no Visual Studio IDE required).

```powershell
git clone https://github.com/OpenWASD/openwasd.git
cd openwasd

# Terminal 1 — Start the Rust engine
cd engine
cargo run

# Terminal 2 — Launch the Flutter desktop app
cd app
flutter pub get
flutter run -d windows
```

### 3. Build the Windows Installer Locally
Install [Inno Setup 6](https://jrsoftware.org/isinfo.php) once (`winget install JRSoftware.InnoSetup`), then run:
```powershell
.\scripts\build-windows.ps1
```
This builds the Rust engine + Flutter Windows release and outputs **`OpenWASD-Setup-x64.exe`** in the repository root.

---

## Linux Setup

Linux uses built-in kernel `evdev` (with exclusive `EVIOCGRAB`) and `/dev/uinput` — no third-party virtual controller driver required.

```bash
# Install udev rules for non-root /dev/uinput and HID controller permissions
sudo cp scripts/99-openwasd.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules && sudo udevadm trigger
sudo usermod -aG input "$USER"   # log out and back in once

# Build release bundle
./scripts/build-linux.sh
```

---

## macOS Setup

```bash
./scripts/build-macos.sh
```

Grant **Accessibility** and **Input Monitoring** permissions in **System Settings → Privacy & Security** for Keyboard & Mouse output.

---

## Running Tests

```bash
# Rust engine unit tests
cd engine && cargo test

# Flutter widget tests & static analysis
cd app && flutter test --reporter expanded && flutter analyze --no-fatal-infos
```

---

## Contributing

1. Branch off `main` (`git checkout -b feat/your-change`).
2. Run `cargo test` in `engine/` and `flutter test` in `app/`.
3. Open a Pull Request into `main` for review and **Squash and merge** once CI checks pass.

---

## License

[MIT](LICENSE) — 100% free and open-source forever.
