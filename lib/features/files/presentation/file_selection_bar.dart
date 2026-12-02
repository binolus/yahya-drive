import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/files/file_kind.dart';
import '../../../core/format/formatters.dart';
import '../../../core/platform/app_platform.dart';
import '../../../core/widgets/adaptive_sheet.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/selection_bar.dart';
import '../../drive/domain/drive_models.dart';
import '../data/clipboard_files.dart';
import 'file_actions.dart';
import 'phone_folder_upload.dart';
import '../../../core/l10n/app_strings.dart';

enum _More { star, photos, private, selectAll, deselectAll }

/// What can be done with the selected [files] and [folders], in the bar at
/// the foot of Files and of Starred, Recent and the categories. Starring is
/// offered for files and folders alike, and reads Remove from Starred once
/// everything picked is starred. [onDone] ends the selection once an action
/// has gone through, and [onSelectAll] selects everything on screen. Once
/// [allSelected], the menu offers Deselect all instead, which ends it too.
Widget fileSelectionActions(
  BuildContext context,
  WidgetRef ref, {
  required List<DriveFile> files,
  List<DriveFolder> folders = const [],
  required VoidCallback onDone,
  required VoidCallback onSelectAll,
  bool allSelected = false,
}) {
  final none = files.isEmpty && folders.isEmpty;
  final allStarred =
      !none && files.every((f) => f.starred) && folders.every((f) => f.starred);
  // Files alone, outside the private folders: a folder has its own menu for
  // both, and a file in a private folder goes with it.
  final loose = files.isNotEmpty && folders.isEmpty && files.every((f) => f.private || !f.inPrivate);
  final media = loose && files.every((f) => !f.inPrivate && (f.kind == FileKind.image || f.kind == FileKind.video));
  final allHidden = media && files.every((f) => f.hiddenFromPhotos);
  final allPrivate = loose && files.every((f) => f.private);

  Future<void> then(Future<bool> action) async {
    if (await action && context.mounted) onDone();
  }

  VoidCallback? unlessNone(Future<bool> Function() action) =>
      none ? null : () => then(action());

  return SelectionActionBar(
    actions: [
      SelectionAction(
        icon: Icons.download_rounded,
        label: 'Download',
        onTap: unlessNone(
          () => FileActions.saveToDevice(
            context,
            ref,
            files: files,
            folders: folders,
          ),
        ),
      ),
      SelectionAction(
        icon: Icons.send_outlined,
        label: 'Send',
        onTap: unlessNone(
          () => FileActions.sendToChats(context, ref, files, folders: folders),
        ),
      ),
      SelectionAction(
        icon: Icons.drive_file_move_outline,
        label: 'Move',
        onTap: unlessNone(
          () => FileActions.move(context, ref, files: files, folders: folders),
        ),
      ),
      SelectionAction(
        icon: Icons.delete_outline_rounded,
        label: 'Trash',
        onTap: unlessNone(
          () =>
              FileActions.delete(context, ref, files: files, folders: folders),
        ),
      ),
    ],
    more: [
      if (!none)
        PopupMenuItem(
          value: _More.star,
          child: Text(allStarred ? 'Remove from Starred' : 'Add to Starred'),
        ),
      if (media)
        PopupMenuItem(
          value: _More.photos,
          child: Text(allHidden ? 'Show in Photos' : 'Hide from Photos'),
        ),
      if (loose && (allPrivate || AppPlatform.canLock))
        PopupMenuItem(
          value: _More.private,
          child: Text(allPrivate ? 'Take out of Private' : 'Move to Private'),
        ),
      if (allSelected)
        PopupMenuItem(value: _More.deselectAll, child: Text(context.tr('Deselect all')))
      else
        PopupMenuItem(value: _More.selectAll, child: Text(context.tr('Select all'))),
    ],
    onMore: (choice) {
      switch (choice) {
        case _More.star:
          then(
            FileActions.setStarred(
              context,
              ref,
              files,
              folders: folders,
              starred: !allStarred,
            ),
          );
        case _More.photos:
          then(FileActions.setFilesHiddenFromPhotos(context, ref, files, hidden: !allHidden));
        case _More.private:
          then(FileActions.setFilesPrivate(context, ref, files, private: !allPrivate));
        case _More.selectAll:
          onSelectAll();
        case _More.deselectAll:
          onDone();
      }
    },
  );
}

/// Right-click context menu for selected [files] and [folders], mirroring
/// every action offered by [fileSelectionActions] at the pointer position.
Future<void> showSelectionContextMenu(
  BuildContext context,
  WidgetRef ref, {
  required List<DriveFile> files,
  List<DriveFolder> folders = const [],
  required VoidCallback onDone,
  required VoidCallback onSelectAll,
  bool allSelected = false,
}) {
  final count = files.length + folders.length;
  final none = count == 0;
  final allStarred =
      !none && files.every((f) => f.starred) && folders.every((f) => f.starred);
  final loose =
      files.isNotEmpty && folders.isEmpty && files.every((f) => f.private || !f.inPrivate);
  final media = loose &&
      files.every((f) => !f.inPrivate && (f.kind == FileKind.image || f.kind == FileKind.video));
  final allHidden = media && files.every((f) => f.hiddenFromPhotos);
  final allPrivate = loose && files.every((f) => f.private);
  final totalBytes = files.fold<int>(0, (sum, f) => sum + f.size);

  return showAdaptiveSheet<void>(
    context: context,
    kind: SheetKind.menu,
    useRootNavigator: true,
    builder: (sheetContext) {
      final colors = sheetContext.colors;
      void run(Future<bool> Function() action) {
        Navigator.pop(sheetContext);
        action().then((ok) {
          if (ok && context.mounted) onDone();
        });
      }

      Widget item({
        required IconData icon,
        required String label,
        required VoidCallback? onTap,
        bool destructive = false,
      }) {
        final color = destructive ? colors.danger : colors.text;
        return ListTile(
          leading: Icon(icon, color: destructive ? colors.danger : colors.text2),
          title: Text(label, style: sheetContext.text.bodyMedium?.copyWith(color: color)),
          enabled: onTap != null,
          onTap: onTap,
        );
      }

      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.xs),
                child: Text(
                  totalBytes > 0
                      ? '${Formatters.count(count, 'item')} selected · ${Formatters.bytes(totalBytes)}'
                      : '${Formatters.count(count, 'item')} selected',
                  style: sheetContext.text.labelMedium?.copyWith(color: colors.text2),
                ),
              ),
              const Divider(height: 8),
              item(
                icon: Icons.download_rounded,
                label: 'Download',
                onTap: none
                    ? null
                    : () => run(
                          () => FileActions.saveToDevice(
                            context,
                            ref,
                            files: files,
                            folders: folders,
                          ),
                        ),
              ),
              item(
                icon: Icons.send_outlined,
                label: 'Send',
                onTap: none
                    ? null
                    : () => run(
                          () => FileActions.sendToChats(
                            context,
                            ref,
                            files,
                            folders: folders,
                          ),
                        ),
              ),
              item(
                icon: Icons.drive_file_move_outline,
                label: 'Move',
                onTap: none
                    ? null
                    : () => run(
                          () => FileActions.move(
                            context,
                            ref,
                            files: files,
                            folders: folders,
                          ),
                        ),
              ),
              if (!none)
                item(
                  icon: allStarred ? Icons.star_rounded : Icons.star_outline_rounded,
                  label: allStarred ? 'Remove from Starred' : 'Add to Starred',
                  onTap: () => run(
                    () => FileActions.setStarred(
                      context,
                      ref,
                      files,
                      folders: folders,
                      starred: !allStarred,
                    ),
                  ),
                ),
              if (media)
                item(
                  icon: allHidden ? Icons.photo_library_outlined : Icons.hide_image_outlined,
                  label: allHidden ? 'Show in Photos' : 'Hide from Photos',
                  onTap: () => run(
                    () => FileActions.setFilesHiddenFromPhotos(
                      context,
                      ref,
                      files,
                      hidden: !allHidden,
                    ),
                  ),
                ),
              if (loose && (allPrivate || AppPlatform.canLock))
                item(
                  icon: allPrivate ? Icons.lock_open_outlined : Icons.lock_outline_rounded,
                  label: allPrivate ? 'Take out of Private' : 'Move to Private',
                  onTap: () => run(
                    () => FileActions.setFilesPrivate(
                      context,
                      ref,
                      files,
                      private: !allPrivate,
                    ),
                  ),
                ),
              item(
                icon: allSelected ? Icons.deselect_rounded : Icons.select_all_rounded,
                label: allSelected ? 'Deselect all' : 'Select all',
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (allSelected) {
                    onDone();
                  } else {
                    onSelectAll();
                  }
                },
              ),
              const Divider(height: 8),
              item(
                icon: Icons.delete_outline_rounded,
                label: 'Trash',
                destructive: true,
                onTap: none
                    ? null
                    : () => run(
                          () => FileActions.delete(
                            context,
                            ref,
                            files: files,
                            folders: folders,
                          ),
                        ),
              ),
              const SizedBox(height: Space.xs),
            ],
          ),
        ),
      );
    },
  );
}

/// Right-click context menu on empty space inside a folder view.
Future<void> showFolderBackgroundContextMenu(
  BuildContext context,
  WidgetRef ref, {
  required String? folderId,
  required bool canSelectAll,
  required VoidCallback onSelectAll,
  required VoidCallback onRefresh,
}) {
  return showAdaptiveSheet<void>(
    context: context,
    kind: SheetKind.menu,
    useRootNavigator: true,
    builder: (sheetContext) {
      final colors = sheetContext.colors;
      Widget item({
        required IconData icon,
        required String label,
        required VoidCallback onTap,
      }) => ListTile(
        leading: Icon(icon, color: colors.text2),
        title: Text(label, style: sheetContext.text.bodyMedium),
        onTap: () {
          Navigator.pop(sheetContext);
          onTap();
        },
      );

      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              item(
                icon: Icons.create_new_folder_outlined,
              label: 'New folder',
              onTap: () => FileActions.createFolder(context, ref, parentId: folderId),
            ),
            item(
              icon: Icons.upload_file_outlined,
              label: 'Upload files',
              onTap: () => FileActions.upload(context, ref, folderId: folderId),
            ),
            item(
              icon: Icons.drive_folder_upload_outlined,
              label: 'Upload folder',
              onTap: () => PhoneFolderUpload.start(context, ref, folderId: folderId),
            ),
            if (ClipboardFiles.supported)
              item(
                icon: Icons.content_paste_rounded,
                label: 'Paste',
                onTap: () async {
                  final paths = await ClipboardFiles.read();
                  if (!context.mounted) return;
                  if (paths.isEmpty) {
                    showSnack(context, 'Nothing to paste. Copy files in ${AppPlatform.fileManager}, then paste here to upload.',
                    );
                    return;
                  }
                  final files = <String>[];
                  final folders = <String>[];
                  for (final path in paths) {
                    if (FileSystemEntity.isDirectorySync(path)) {
                      folders.add(path);
                    } else {
                      files.add(path);
                    }
                  }
                  if (files.isNotEmpty) {
                    await FileActions.uploadPaths(context, ref, files, folderId: folderId);
                  }
                  for (final folder in folders) {
                    if (!context.mounted) return;
                    await PhoneFolderUpload.uploadFrom(context, ref, folder, folderId: folderId);
                  }
                },
              ),
            const Divider(height: 8),
            if (canSelectAll)
              item(
                icon: Icons.select_all_rounded,
                label: 'Select all',
                onTap: onSelectAll,
              ),
            item(
              icon: Icons.refresh_rounded,
              label: 'Refresh',
              onTap: onRefresh,
            ),
            const SizedBox(height: Space.xs),
            ],
          ),
        ),
      );
    },
  );
}
