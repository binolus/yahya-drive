# Changelog

All notable changes in **Yahya Drive** are documented here.

## v1.1.0

*Based on upstream [daveragos/telegrive](https://github.com/daveragos/telegrive) `v1.2.2` (`afa0d0ab`).*

### Added
- **1-click GitHub Releases auto-update** (`lib/features/update/`, `launcher/launcher.cpp`): checks `binolus/yahya-drive` releases in Settings › About, downloads to `YahyaDrive.exe.new` with progress, verifies the PE header, `YDPAYLD1` payload trailer, and `SHA256SUMS.txt` digest, swaps atomically with `.old` rollback backup, and restarts cleanly via `--wait-pid <pid>`.
- **Paste files with `Ctrl+V` from File Explorer** (`windows/runner/flutter_window.cpp`, `lib/features/files/data/clipboard_files.dart`, `lib/features/files/presentation/drop_to_upload.dart`): implements the `telegrive/clipboard` MethodChannel on Windows via Win32 `CF_HDROP` / `DragQueryFileW` so files and folders copied in File Explorer upload on `Ctrl+V`.
- **Fixed Windows WebDAV drive letter & This PC label** (`lib/features/mount/`, `lib/infrastructure/storage/preferences.dart`): lets users pick Automatic or a fixed letter (`D:`–`Z:`) in Settings › Drive in File Explorer, auto-remounts when changed, and sets `MountPoints2\_LabelFromReg` to `Yahya Drive`.
- **System Tray quick drive actions & live transfer tooltip** (`lib/app/desktop_tray.dart`): adds **Open Drive (X:)** and **Mount / Unmount Drive** menu items to the tray icon and updates the tray tooltip with active upload/download counts, progress percentage, paused transfers, or mounted drive letter.
- **Unit tests**: `test/app_updater_test.dart`, `test/desktop_tray_test.dart`, plus expanded Windows coverage in `test/clipboard_paste_test.dart` and `test/drive_mount_test.dart`.

## v1.0.0

*Based on upstream [daveragos/telegrive](https://github.com/daveragos/telegrive) `v1.2.2` (`afa0d0ab`).*

### Added
- **Portable Windows single-EXE launcher** (`launcher/launcher.cpp`, `launcher/launcher.rc`, `launcher/launcher.manifest`, `launcher/pack.ps1`): self-extracting launcher with `YDPAYLD1` trailer (SHA-256 payload version + payload size + magic), unpacking once per version into `runtime\<version>\YahyaDriveApp.exe`, cleaning up old versions, forwarding CLI arguments (`--hidden`), and setting `YAHYA_DRIVE_HOME` / `YAHYA_DRIVE_LAUNCHER`.
- **Portable storage overrides** (`lib/core/platform/portable_paths.dart`): routes `path_provider`, `SharedPreferencesWindows`, `SharedPreferencesAsyncWindows`, Drift database (`lib/infrastructure/database/app_database.dart`), and default desktop downloads (`lib/infrastructure/storage/device_storage.dart`) into `data\`, `cache\`, and `downloads\` beside the executable.
- **Branding assets & generator scripts** (`branding/`, `assets/brand/`, `windows/runner/resources/app_icon.ico`).
- **Unit tests**: `test/dav_xml_test.dart` and `test/portable_paths_test.dart`.

### Fixed
- **Start hidden to system tray on Windows** (`windows/runner/flutter_window.cpp`, `launcher/launcher.cpp`): removed Flutter runner's unconditional `SetNextFrameCallback` `Show()` so `--hidden` (`Open at login`) starts silently in the system tray without flashing a window, and suppressed the launcher unpacking popup when `--hidden` is passed.
- **Windows WebDAV mount (`System error 67`)** (`lib/features/mount/data/dav_xml.dart`): formatted `D:creationdate` via `_isoUtc()` without fractional seconds for `Microsoft-WebDAV-MiniRedir` compatibility.
- **Windows File Explorer open/reveal hangs & shell crashes** (`lib/core/platform/file_manager.dart`): replaced spawning `explorer.exe` with Win32 FFI `ShellExecuteW` (`open`) and `SHParseDisplayName` + `SHOpenFolderAndSelectItems` (`reveal`), avoiding crashes with third-party shell extensions (such as Nilesoft Shell).

### Changed
- **Rebranding to Yahya Drive**: updated app name, window titles, executable metadata (`YahyaDriveApp.exe`), Windows toast notification identity (`Yahya.YahyaDrive`), WebDAV volume name (`YahyaDrive`), and UI copy across desktop/mobile views while preserving cross-device Telegram manifest compatibility (`tgdrive2`, `tgfile2`, etc.).
- **Settings › About** (`lib/core/config/app_config.dart`, `lib/features/settings/presentation/settings_screen.dart`): shows `Fork of Telegrive by Binolus`, preserves GPL-3.0 attribution (`© 2026 Dawit Beyene`), and removes upstream's Jami donation link.
- **Open at login on Windows** (`lib/core/platform/open_at_login.dart`): writes `HKCU\...\Run` under `Yahya Drive` pointing to `PortablePaths.executable` (`YahyaDrive.exe --hidden`).
- **Dependencies** (`pubspec.yaml`, `pubspec.lock`): added direct dependencies on `path_provider_platform_interface`, `path_provider_windows`, `shared_preferences_platform_interface`, and `shared_preferences_windows` for portable path overrides.
