import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:telegrive/app/theme/app_theme.dart';
import 'package:telegrive/core/files/file_kind.dart';
import 'package:telegrive/features/drive/domain/drive_models.dart';
import 'package:telegrive/features/files/presentation/file_selection_bar.dart';

DriveFile _sampleFile(String id, String name, {bool starred = false}) {
  final now = DateTime.utc(2026, 6, 1, 12, 0);
  return DriveFile(
    id: id,
    folderId: null,
    name: name,
    mimeType: 'text/plain',
    kind: FileKind.document,
    size: 512,
    createdAt: now,
    modifiedAt: now,
    partCount: 1,
    starred: starred,
  );
}

void main() {
  testWidgets('showSelectionContextMenu lists multi-selection actions and invokes Select all',
      (tester) async {
    var selectedAll = false;
    final files = [_sampleFile('f1', 'one.txt'), _sampleFile('f2', 'two.txt')];

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => Center(
                child: ElevatedButton(
                  onPressed: () => showSelectionContextMenu(
                    context,
                    ref,
                    files: files,
                    onDone: () {},
                    onSelectAll: () => selectedAll = true,
                  ),
                  child: const Text('Open Menu'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Menu'));
    await tester.pumpAndSettle();

    expect(find.textContaining('2 items selected'), findsOneWidget);
    expect(find.text('Download'), findsOneWidget);
    expect(find.text('Send'), findsOneWidget);
    expect(find.text('Move'), findsOneWidget);
    expect(find.text('Add to Starred'), findsOneWidget);
    expect(find.text('Trash'), findsOneWidget);

    await tester.ensureVisible(find.text('Select all'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    expect(selectedAll, isTrue);
  });

  testWidgets('showFolderBackgroundContextMenu shows folder actions and triggers Refresh',
      (tester) async {
    var refreshed = false;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => Center(
                child: ElevatedButton(
                  onPressed: () => showFolderBackgroundContextMenu(
                    context,
                    ref,
                    folderId: null,
                    canSelectAll: true,
                    onSelectAll: () {},
                    onRefresh: () => refreshed = true,
                  ),
                  child: const Text('Open Folder Menu'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Folder Menu'));
    await tester.pumpAndSettle();

    expect(find.text('New folder'), findsOneWidget);
    expect(find.text('Upload files'), findsOneWidget);
    expect(find.text('Upload folder'), findsOneWidget);
    expect(find.text('Select all'), findsOneWidget);
    expect(find.text('Refresh'), findsOneWidget);

    await tester.ensureVisible(find.text('Refresh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Refresh'));
    await tester.pumpAndSettle();
    expect(refreshed, isTrue);
  });
}
