import 'package:flutter_test/flutter_test.dart';
import 'package:telegrive/app/desktop_tray.dart';

void main() {
  group('DesktopTray.tooltipFor', () {
    test('returns app name when idle and unmounted', () {
      expect(
        DesktopTray.tooltipFor((uploads: 0, downloads: 0, percent: 0, paused: 0)),
        'Yahya Drive',
      );
    });

    test('shows mounted drive letter when idle and mounted', () {
      expect(
        DesktopTray.tooltipFor(
          (uploads: 0, downloads: 0, percent: 0, paused: 0),
          mountedPlace: 'Y:',
        ),
        'Yahya Drive · Mounted at Y:',
      );
    });

    test('shows upload, download, combined, and paused transfer states', () {
      expect(
        DesktopTray.tooltipFor((uploads: 1, downloads: 0, percent: 42, paused: 0)),
        'Yahya Drive · Uploading 1 file (42%)',
      );
      expect(
        DesktopTray.tooltipFor((uploads: 0, downloads: 3, percent: 85, paused: 0)),
        'Yahya Drive · Downloading 3 files (85%)',
      );
      expect(
        DesktopTray.tooltipFor((uploads: 2, downloads: 1, percent: 60, paused: 0)),
        'Yahya Drive · 2 up, 1 down (60%)',
      );
      expect(
        DesktopTray.tooltipFor((uploads: 0, downloads: 0, percent: 0, paused: 2)),
        'Yahya Drive · 2 transfers paused',
      );
    });
  });
}
