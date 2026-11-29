import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:telegrive/core/files/file_kind.dart';
import 'package:telegrive/features/drive/domain/drive_models.dart';
import 'package:telegrive/features/files/data/drag_out.dart';
import 'package:telegrive/features/files/presentation/marquee_selection.dart';

DriveFile _file(String id, String name, {int size = 1024}) {
  final now = DateTime.utc(2026, 6, 1, 12, 0);
  return DriveFile(
    id: id,
    name: name,
    size: size,
    mimeType: 'application/octet-stream',
    kind: FileKind.other,
    folderId: null,
    createdAt: now,
    modifiedAt: now,
    partCount: 1,
    starred: false,
  );
}

DriveFolder _folder(String id, String name) {
  final now = DateTime.utc(2026, 6, 1, 12, 0);
  return DriveFolder(
    id: id,
    name: name,
    parentId: null,
    createdAt: now,
    modifiedAt: now,
  );
}

void main() {
  group('DragOut.buildPayload', () {
    test('uses localPath for offline files and StreamServer URL for remote files', () async {
      final cached = _file('f1', 'report.pdf', size: 2048);
      final remote = _file('f2', 'video.mp4', size: 8192);

      final payload = await DragOut.buildPayload(
        files: [cached, remote],
        folders: const [],
        listFolder: (_) async => const FolderContents(folders: [], files: []),
        urlFor: (f) async => Uri.parse('http://127.0.0.1:4321/tok/${f.id}/${f.name}'),
        offlineCopies: {'f1': r'D:\cache\offline\f1.bin'},
        fileExists: (p) => p == r'D:\cache\offline\f1.bin',
      );

      expect(payload, hasLength(2));
      expect(payload[0]['name'], 'report.pdf');
      expect(payload[0]['localPath'], r'D:\cache\offline\f1.bin');
      expect(payload[0]['url'], '');
      expect(payload[1]['name'], 'video.mp4');
      expect(payload[1]['localPath'], '');
      expect(payload[1]['url'], 'http://127.0.0.1:4321/tok/f2/video.mp4');
    });

    test('expands folders recursively and deduplicates colliding names', () async {
      final folder = _folder('d1', 'Docs');
      final nested = _folder('d2', 'Sub');
      final childFile = _file('f1', 'notes.txt', size: 42);
      final dup1 = _file('f2', 'same.txt', size: 10);
      final dup2 = _file('f3', 'same.txt', size: 20);

      final payload = await DragOut.buildPayload(
        files: [dup1, dup2],
        folders: [folder],
        listFolder: (id) async => switch (id) {
          'd1' => FolderContents(folders: [nested], files: const []),
          'd2' => FolderContents(folders: const [], files: [childFile]),
          _ => const FolderContents(folders: [], files: []),
        },
        urlFor: (f) async => Uri.parse('http://127.0.0.1:4321/tok/${f.id}/${f.name}'),
      );

      expect(
        payload.map((e) => (e['name'], e['isDir'])).toList(),
        [
          ('Docs', true),
          (r'Docs\Sub', true),
          (r'Docs\Sub\notes.txt', false),
          ('same.txt', false),
          ('same (2).txt', false),
        ],
      );
    });
  });

  group('computeMarqueeSelection', () {
    final bounds = {
      'f:1': const Rect.fromLTWH(0, 0, 100, 40),
      'f:2': const Rect.fromLTWH(0, 50, 100, 40),
      'f:3': const Rect.fromLTWH(0, 100, 100, 40),
    };

    test('selects every item intersecting the marquee rect', () {
      final hit = computeMarqueeSelection(
        marquee: const Rect.fromLTRB(10, 20, 80, 70),
        itemBounds: bounds,
      );
      expect(hit, {'f:1', 'f:2'});
    });

    test('unions with baseSelection when Ctrl-dragging', () {
      final hit = computeMarqueeSelection(
        marquee: const Rect.fromLTRB(10, 110, 80, 130),
        itemBounds: bounds,
        baseSelection: {'f:1'},
      );
      expect(hit, {'f:1', 'f:3'});
    });
  });
}
