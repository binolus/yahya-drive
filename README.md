# Yahya Drive

**Yahya Drive** (`v1.1.0`) is a portable Windows x64 fork of [Telegrive](https://github.com/daveragos/telegrive) (based on `v1.2.2`).

Use your Telegram account as a drive with no storage limit. Files stay in a private channel in your own Telegram account, and the manifest format (`tgdrive2`, `tgfile2`, etc.) remains 100% compatible with official Telegrive apps across devices (including Android).

## Download

Grab the latest portable `YahyaDrive.exe` from the [Yahya Drive website](https://binolus.github.io/yahya-drive/) or [GitHub Releases](https://github.com/binolus/yahya-drive/releases) — no installer required. Put it in its own folder and run it.

## What's different in Yahya Drive

- **Single portable Windows executable (`YahyaDrive.exe`)**: self-extracting C++ launcher (`launcher/`) that unpacks its runtime once per version and keeps all app data (`data/`, `cache/`, `downloads/`, `runtime/`) beside the executable instead of `%APPDATA%`.
- **Silent startup to system tray**: fixes Windows runner first-frame window show so `Open at login` (`--hidden`) launches cleanly in the system tray without flashing a window.
- **Windows WebDAV mount fix**: formats `D:creationdate` without fractional seconds so Windows `Microsoft-WebDAV-MiniRedir` (`net use`) mounts reliably without `System error 67`.
- **Smooth File Explorer integration**: uses Win32 `ShellExecuteW` and `SHOpenFolderAndSelectItems` FFI instead of spawning new `explorer.exe` processes, preventing shell-extension hangs/crashes (e.g. Nilesoft Shell).
- **Yahya Drive branding**: custom icons, tray icon, window title, and Settings About section (`Fork of Telegrive by Binolus`).

See [CHANGELOG.md](CHANGELOG.md) for the full list of changes from upstream Telegrive.

## Portable data & security

Yahya Drive stores all local files beside `YahyaDrive.exe` (`data/`, `cache/`, `downloads/`, `runtime/`):

- **TDLib session & database (`data/tdlib/db/`)**: encrypted with a 256-bit key stored in `data/flutter_secure_storage.dat` protected by **Windows DPAPI** (bound to the current Windows user account). If copied to another PC or USB flash drive, the Telegram session cannot be decrypted on a different machine — you will need to sign in again there.
- **Local index, preferences & files (`data/telegrive.sqlite`, `shared_preferences.json`, `cache/`, `downloads/`)**: stored unencrypted on disk. Keep the folder on an encrypted drive (such as BitLocker) if you carry it on removable media.

## Building from source (Windows x64)

1. Copy `lib/core/config/telegram_api.example.dart` to `lib/core/config/telegram_api.dart` and fill in your Telegram `apiId` and `apiHash` from [my.telegram.org](https://my.telegram.org).
2. Build or place TDLib (`tdjson.dll`) at `windows/tdlib/windows-x64/tdjson.dll` (see [TECHNICAL.md](TECHNICAL.md)).
3. Build the Flutter Windows release:
   ```powershell
   flutter build windows --release
   ```
4. Pack into a single portable `YahyaDrive.exe` (requires Visual Studio C++ Build Tools):
   ```powershell
   powershell -ExecutionPolicy Bypass -File launcher\pack.ps1
   ```

## Feedback, bugs & contributing

Found a bug, a Windows edge case, or have an idea for a feature?

- **Report a bug:** open an issue using the [Bug Report template](https://github.com/binolus/yahya-drive/issues/new?template=bug_report.yml) with your Yahya Drive version, Windows version, and steps to reproduce. *(Please do not include phone numbers, Telegram codes, or API keys.)*
- **Request a feature:** suggest it via the [Feature Request template](https://github.com/binolus/yahya-drive/issues/new?template=feature_request.yml).
- **Contribute code:** fork this repository, create a branch for your change, and open a Pull Request. For issues shared with upstream Android/iOS/macOS clients, consider reporting them to [daveragos/telegrive](https://github.com/daveragos/telegrive/issues) as well.

## Upstream & License

Yahya Drive is a fork of [Telegrive](https://github.com/daveragos/telegrive) by Dawit Beyene (`© 2026 Dawit Beyene`), distributed under the [GNU General Public License, version 3](LICENSE). It is an independent project, not affiliated with Telegram.
