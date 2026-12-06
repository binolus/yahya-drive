# Changelog

All notable changes in **Yahya Drive** are documented here.

## v1.4.0

### Added
- **4 Design presets** (`lib/app/theme/tokens.dart`, `app_theme.dart`, `settings_screen.dart`): pilih **Default**, **IBM Carbon**, **Linear**, atau **Cal.com** di Settings › Appearance, masing-masing lengkap dengan palet Light, Dark, dan True Black/OLED serta penyesuaian radius sudut.
- **Shortcut keyboard desktop lanjutan** (`lib/app/desktop_menu_bar.dart`, `files_screen.dart`, `settings_screen.dart`): tambah shortcut global Windows/Linux (`Ctrl+1/2/3`, `Ctrl+,`, `Ctrl+O`, `Ctrl+Shift+O`, `Ctrl+Shift+G`, `Ctrl+F`, `Ctrl+R`, `Alt+Left` / `Ctrl+[`), shortcut `Backspace` & `Ctrl+D` di Files, serta dialog **Pintasan papan ketik** di Settings.
- **Screenshot desktop asli** di `README.md` (`docs/assets/screenshot-files.png`, `docs/assets/screenshot-settings.png`).

### Fixed & Improved
- **Perbaikan terjemahan dinamis Bahasa Indonesia (cakupan v1.3.2)** (`lib/core/l10n/app_strings.dart`): hapus 66 entri mati dengan literal `\$` yang tidak cocok di runtime, ganti dengan 60+ pencocokan pola dinamis sehingga pesan bervariabel (versi, progres, error, nama berkas/folder) kini ikut diterjemahkan sesuai EYD.
- **Hilangkan 4 warning `portable_paths.dart`** (`lib/core/platform/portable_paths.dart`): ganti override `@visibleForTesting` `pathProvider` pada `shared_preferences_windows` dengan `PortableSharedPreferencesStore` (`SharedPreferencesStorePlatform` langsung ke `data/shared_preferences.json`).
- **Perbaikan rangkaian tes Windows** (`test/`): perbarui ekspektasi merek ke Yahya Drive, perbaiki pembersihan timer Drift pada widget test, tambah `portable_paths_test.dart`, dan tandai tes path khusus POSIX/iOS agar dilewati di Windows (`0 gagal`).

## v1.3.1

### Improved
- **Bahasa Indonesia UI yang lebih menyeluruh**: hampir seluruh teks pada layar, sheet, dan dialog kini diterjemahkan memakai bahasa Indonesia baku sesuai panduan EYD.
- Istilah produk dan teknis (Yahya Drive, Telegram, File Explorer, Send to, WebDAV, SHA-256) sengaja dipertahankan apa adanya.
## v1.3.0

### Added
- **Instant wake from tray / Send to**: the portable launcher wakes the running instance over loopback IPC in native C++ before loading the Flutter engine, so reopening Yahya Drive is near-instant.
- **Appearance settings**: accent color picker, **True black in dark theme** (OLED), and **Compact density** toggle for desktop file lists.
- **Bahasa Indonesia UI**: choose System, English, or Bahasa Indonesia in Settings; navigation, settings, and the window title follow the chosen language.
- **Open app folder**: a new Settings › About row opens the folder holding data/, cache/, downloads/ and runtime/.
- **Screenshots** section in README.md.

### Improved
- **Faster cold start**: mpv (VideoPlayerMediaKit) is initialized only when a video or audio is played or probed, and the login / Send to registry and shortcut checks now run only when the launcher path changes.
- **Empty-space click clears selection**: a plain left-click on empty space in Files, Starred, Recent and Category views ends selection (Ctrl/Shift-drag still extends it).
- Upstream sync: cherry-picked 32d7a93 so an upload held for Wi-Fi stays held while its run saves progress.
## v1.2.1

### Added
- **In-app Changelog viewer** (`lib/features/settings/presentation/settings_screen.dart`, `lib/features/update/presentation/release_notes_view.dart`): added a **Changelog** row directly below **Check for updates** in Settings › About to browse formatted release history.

### Improved
- **Formatted Update dialog** (`lib/features/update/presentation/update_tile.dart`, `release_notes_view.dart`): replaced raw Markdown text in the update dialog with styled headings, bullet lists, inline code chips, version/size/SHA-256 badges, and cleaner spacing.
- **Modern launcher unpacking popup** (`launcher/launcher.cpp`): switched the portable launcher's first-start unpacking notice from the legacy Win32 bitmap `SYSTEM_FONT` to DPI-aware `Segoe UI`.

## v1.2.0

*Based on upstream [daveragos/telegrive](https://github.com/daveragos/telegrive) `v1.2.2` (`afa0d0ab`).*

### Added
- **Files right-click context menu** (`lib/features/files/presentation/file_selection_bar.dart`, `file_tiles.dart`, `files_screen.dart`, `file_list_screen.dart`): right-clicking selected items opens a multi-selection context menu with every bottom-bar action (Download, Send, Move, Add/Remove Starred, Show/Hide in Photos, Private, Select/Deselect all, Trash); right-clicking empty folder space opens New folder, Upload files, Upload folder, Paste, Select all, and Refresh.
- **Click-and-drag marquee box selection** (`lib/features/files/presentation/marquee_selection.dart`): drag across empty space, grid gaps, or blank row columns in Files, Starred, Recent, and Category views (both list and grid) to select multiple items with auto-scroll and `Ctrl` union support.
- **Drag-and-drop out to Windows File Explorer** (`windows/runner/drag_out.h`, `drag_out.cpp`, `flutter_window.cpp`, `main.cpp`, `lib/features/files/data/drag_out.dart`): native Win32 OLE `DoDragDrop` (`CFSTR_FILEDESCRIPTORW` + `CFSTR_FILECONTENTS` + `IDataObjectAsyncCapability`) streams remote files on demand from `StreamServer` or directly from offline cache with Explorer's native copy dialog and self-drop suppression.
- **Windows *Send to* -> Yahya Drive** (`lib/core/platform/windows_send_to.dart`, `lib/features/files/data/desktop_upload_intake.dart`, `lib/infrastructure/telegram/instance_lock.dart`, `launcher/launcher.cpp`): optional toggle in Settings › General creates `Yahya Drive.lnk` in `shell:sendto`, forwards quoted file/folder paths to an active instance over loopback IPC (or queues them on cold start), and uploads into the active folder.
- **Unit & widget tests**: `test/windows_send_to_test.dart`, `test/drag_out_and_marquee_test.dart`, and `test/context_menu_and_unmount_test.dart`.

### Fixed
- **Quit / close freeze (10–15s hang)** (`lib/app/desktop_tray.dart`, `lib/app/app.dart`, `lib/features/mount/data/drive_mount.dart`, `drive_mount_controller.dart`, `lib/infrastructure/telegram/td_receiver.dart`, `telegram_client.dart`): hides the window and destroys the tray icon immediately on Quit with re-entrancy protection, unmounts WebDAV using the cached drive letter (skipping redundant `net use` queries) in parallel with a bounded TDLib shutdown, and trims receiver poll/exit timeouts.

### Changed
- **Auto-mount setting label** (`lib/features/mount/presentation/drive_mount_section.dart`): renamed `Show it whenever Yahya Drive starts` to `Mount Yahya Drive on startup` with a clearer subtitle explaining automatic mounting when the app starts.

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
