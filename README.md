<p align="center">
  <img src="docs/assets/brand/icon-192.png" alt="Yahya Drive" width="112" />
</p>

<h1 align="center">Yahya Drive</h1>

<p align="center">
  <strong>Turn your Telegram account into a free, portable cloud drive for Windows.</strong><br/>
  No installer · Direct to Telegram · Works in File Explorer · Free &amp; open source.
</p>

<p align="center">
  <a href="https://binolus.github.io/yahya-drive/">
    <img src="https://img.shields.io/badge/Website-Yahya%20Drive-132238?style=for-the-badge" alt="Yahya Drive Website" />
  </a>
  <a href="https://github.com/binolus/yahya-drive/releases/latest">
    <img src="https://img.shields.io/github/v/release/binolus/yahya-drive?label=Download%20EXE&color=1565C0&style=for-the-badge" alt="Download Latest EXE" />
  </a>
  <img src="https://img.shields.io/badge/Platform-Windows%2010%2F11%20x64-006D77?style=for-the-badge" alt="Windows 10 and 11 64-bit" />
  <a href="LICENSE">
    <img src="https://img.shields.io/github/license/binolus/yahya-drive?color=0F6E3C&style=for-the-badge" alt="GPLv3 License" />
  </a>
</p>

---

**Yahya Drive** is a portable Windows x64 fork of [Telegrive](https://github.com/daveragos/telegrive) (based on `v1.2.2`), maintained by Binolus. Your files stay in a private channel inside your own Telegram account, with no middleman server, no ads, and no extra account to register.

---

## Screenshots

Desktop Windows app (right-click context menus, marquee selection, drag-out to File Explorer, 4 design presets, and Bahasa Indonesia / English):

![Yahya Drive Files on Windows](docs/assets/screenshot-files.png)

![Yahya Drive Settings on Windows](docs/assets/screenshot-settings.png)

## Key Features

- **Single Portable File (`YahyaDrive.exe`)**: drop it into any folder on your PC or external drive. All settings, previews, and downloaded files stay beside the executable instead of spreading across Windows.
- **Drive in File Explorer**: mount your Telegram storage as a drive letter (such as `Y:`) inside **This PC**, with a built-in drive picker and a 1-click helper to raise Windows' default 50 MB WebClient limit to 4 GB.
- **Copy-Paste (`Ctrl+V`) & Large File Uploads**: copy files or folders in File Explorer and press `Ctrl+V` inside Yahya Drive, or drag and drop directly. Files larger than 2 GB are split and reassembled automatically.
- **Quiet System Tray & Startup**: launch silently to the taskbar corner at Windows login (`--hidden`), hover to see transfer progress, or right-click to open, mount, or quit cleanly.
- **1-Click In-App Updates**: check for new releases from **Settings > About** and update `YahyaDrive.exe` in place without losing your login or folders.
- **Cross-Device Compatibility**: uses the exact same Telegram manifest format (`tgdrive2`, `tgfile2`) as official Telegrive apps on Android, iPhone, and Mac.

---

## What's Tailored for Windows

| Area | Details in Yahya Drive |
| :--- | :--- |
| **Portable Launcher** | Self-extracting C++ launcher (`launcher/`) unpacks `runtime/` once per version and keeps `data/`, `cache/`, and `downloads/` next to `YahyaDrive.exe`. |
| **File Explorer Mounting** | Formats WebDAV `D:creationdate` cleanly for Windows `Microsoft-WebDAV-MiniRedir` (`net use`) to prevent `System error 67`, plus Win32 `GetLogicalDrives()` letter picker. |
| **Shell Integration** | Uses Win32 `ShellExecuteW` and `SHOpenFolderAndSelectItems` FFI instead of spawning raw `explorer.exe` processes, avoiding shell-extension hangs (e.g. Nilesoft Shell). |
| **Silent Tray Mode** | Fixes Windows runner first-frame window show so `Open at login` starts cleanly in the system tray without flashing a window, and dismisses the tray popup reliably on outside click. |
| **In-App Updater** | Downloads verified releases from GitHub Releases and replaces `YahyaDrive.exe` cleanly on restart. |

See [CHANGELOG.md](CHANGELOG.md) for the complete version history.

---

## Quick Start (Windows 10 & 11, 64-bit)

1. Download `YahyaDrive.exe` from the [**Latest Release**](https://github.com/binolus/yahya-drive/releases/latest) (or the [Yahya Drive website](https://binolus.github.io/yahya-drive/)) and place it in its own folder (for example `D:\Yahya Drive\`).
2. Open `YahyaDrive.exe` and sign in with your Telegram phone number or QR code. Yahya Drive creates a private Telegram channel visible only to your account.
3. Drag files into the window, press `Ctrl+V`, or enable **Settings > Drive in File Explorer** to access your files from **This PC**.

> **Windows SmartScreen note:** Yahya Drive is a free community build without a paid commercial signing certificate, so Windows may show *"Windows protected your PC"* on new releases. Click **More info**, then **Run anyway**. Checksums are published in `SHA256SUMS.txt` on each release.

---

## Portable Folder & Privacy

Everything Yahya Drive stores on your PC lives beside `YahyaDrive.exe`:

| Path | Contents | Protection on Disk |
| :--- | :--- | :--- |
| `data/tdlib/db/` | Telegram login session and encrypted TDLib database | Encrypted with a 256-bit key stored in `data/flutter_secure_storage.dat` via **Windows DPAPI** (locked to your Windows user account). Copying the folder to another PC will not unlock your Telegram session. |
| `data/` | Folder index (`telegrive.sqlite`) and app preferences (`shared_preferences.json`) | Stored as regular local files. |
| `cache/` | Small image thumbnails for quick browsing | Stored as regular local files. |
| `downloads/` | Files you explicitly save to your PC | Stored as regular local files. |
| `runtime/` | Extracted Flutter & TDLib runtime for the active version | Rebuilt automatically on first run after an update. |

If you carry Yahya Drive on a USB flash drive, lock the drive with **BitLocker**. To uninstall completely, right-click the tray icon, choose **Quit**, and delete the folder. Read more on the [Privacy & Your Data](https://binolus.github.io/yahya-drive/privacy.html) page.

---

## Build from Source (Windows x64)

Prerequisites: **Flutter** (Windows desktop enabled), **Visual Studio C++ Build Tools**, and **TDLib (`tdjson.dll`)**.

1. Copy `lib/core/config/telegram_api.example.dart` to `lib/core/config/telegram_api.dart` and add your Telegram `apiId` and `apiHash` from [my.telegram.org](https://my.telegram.org).
2. Build or place `tdjson.dll` at `windows/tdlib/windows-x64/tdjson.dll` (see [TECHNICAL.md](TECHNICAL.md)).
3. Build the Flutter Windows release:
   ```powershell
   flutter build windows --release
   ```
4. Pack into a single portable `YahyaDrive.exe`:
   ```powershell
   powershell -ExecutionPolicy Bypass -File launcher\pack.ps1
   ```

---

## Feedback & Contributing

- **Report a bug:** open an issue using the [Bug Report template](https://github.com/binolus/yahya-drive/issues/new?template=bug_report.yml) with your Yahya Drive version, Windows version, and steps to reproduce. *(Do not include phone numbers, Telegram login codes, or API keys.)*
- **Suggest a feature:** use the [Feature Request template](https://github.com/binolus/yahya-drive/issues/new?template=feature_request.yml).
- **Contribute code:** fork this repository, create a branch, and open a Pull Request. For issues shared with Android, iPhone, or Mac clients, consider reporting them upstream at [daveragos/telegrive](https://github.com/daveragos/telegrive/issues).

---

## Upstream & License

Yahya Drive is an independent Windows fork of [Telegrive](https://github.com/daveragos/telegrive) by Dawit Beyene (`© 2026 Dawit Beyene`), distributed under the **GNU General Public License v3.0 (GPLv3)** (see [LICENSE](LICENSE)). Not made by or affiliated with Telegram.
