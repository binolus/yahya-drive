import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Local file and folder paths handed to Yahya Drive from the command line
/// (for example Windows Explorer's Right-click -> Send to -> Yahya Drive),
/// whether on a cold start or forwarded from a second launch via InstanceLock.
class DesktopUploadIntake extends Notifier<List<String>> {
  @override
  List<String> build() => const [];

  /// Appends [paths] to the pending upload list.
  void add(Iterable<String> paths) {
    final next = [
      for (final path in paths)
        if (path.trim().isNotEmpty) path.trim(),
    ];
    if (next.isEmpty) return;
    state = [...state, ...next];
  }

  /// Takes all queued paths and clears the queue.
  List<String> take() {
    final current = state;
    if (current.isEmpty) return const [];
    state = const [];
    return current;
  }

  /// Extracts existing file and directory paths from command-line [args],
  /// ignoring app flags such as `--hidden` or `--wait-pid <pid>`.
  static List<String> extractPaths(
    List<String> args, {
    bool Function(String path)? exists,
  }) {
    final check = exists ?? _defaultExists;
    final out = <String>[];
    for (var i = 0; i < args.length; i++) {
      final arg = args[i].trim();
      if (arg.isEmpty) continue;
      if (arg == '--wait-pid') {
        i++;
        continue;
      }
      if (arg.startsWith('-')) continue;
      if (check(arg)) out.add(arg);
    }
    return out;
  }

  static bool _defaultExists(String path) {
    try {
      return FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound;
    } catch (_) {
      return false;
    }
  }
}

final desktopUploadIntakeProvider =
    NotifierProvider<DesktopUploadIntake, List<String>>(DesktopUploadIntake.new);
