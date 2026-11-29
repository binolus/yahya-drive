import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:telegrive/app/theme/app_theme.dart';
import 'package:telegrive/features/update/presentation/release_notes_view.dart';

void main() {
  testWidgets('ReleaseNotesView renders formatted Markdown and hides Verification hash block',
      (tester) async {
    const raw = '''
Portable Windows x64 fork of [Telegrive](https://github.com/daveragos/telegrive) (based on `v1.2.2`).

### What's New in v1.2.0
- **Instant Quit**: closes immediately without hanging.
- **Drag-Out**: uses `DoDragDrop` into File Explorer.

### Verification
- `YahyaDrive.exe` SHA-256: `3b5cad56dcb36f3d96a47844a05b8be423204dfbce8e664251952c382490fde6`
''';

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: ReleaseNotesView(markdown: raw),
          ),
        ),
      ),
    );

    expect(find.text("What's New in v1.2.0"), findsOneWidget);
    expect(find.text('v1.2.2'), findsOneWidget);
    expect(find.text('DoDragDrop'), findsOneWidget);
    expect(find.textContaining('Instant Quit', findRichText: true), findsOneWidget);
    expect(find.textContaining('Telegrive', findRichText: true), findsOneWidget);

    // Raw Markdown syntax and Verification section must not leak into UI text
    expect(find.textContaining('###', findRichText: true), findsNothing);
    expect(find.textContaining('**', findRichText: true), findsNothing);
    expect(find.textContaining('https://github.com', findRichText: true), findsNothing);
    expect(find.textContaining('Verification', findRichText: true), findsNothing);
    expect(find.textContaining('3b5cad56', findRichText: true), findsNothing);
  });

  testWidgets('showChangelogDialog renders version badges and hides raw Markdown',
      (tester) async {
    const sampleChangelog = '''
# Changelog

All notable changes in **Yahya Drive** are documented here.

## v1.2.0

### Added
- **Drag-Out**: streams files via `DoDragDrop`.

## v1.1.0

### Added
- **Auto-Update**: 1-click updates from GitHub Releases.
''';

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showChangelogDialog(
                context,
                currentVersion: '1.2.0',
                loadChangelog: () async => sampleChangelog,
              ),
              child: const Text('Open Changelog'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Changelog'));
    await tester.pumpAndSettle();

    expect(find.text('Changelog'), findsOneWidget);
    expect(find.text('Current version: v1.2.0'), findsOneWidget);
    expect(find.text('v1.2.0'), findsOneWidget);
    expect(find.text('v1.1.0'), findsOneWidget);
    expect(find.text('DoDragDrop'), findsOneWidget);
    expect(find.textContaining('##', findRichText: true), findsNothing);
    expect(find.textContaining('**', findRichText: true), findsNothing);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Current version: v1.2.0'), findsNothing);
  });
}
