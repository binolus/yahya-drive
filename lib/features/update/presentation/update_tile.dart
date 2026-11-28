import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/format/formatters.dart';
import '../../../core/widgets/common.dart';
import '../data/app_updater.dart';

/// Settings › About row for 1-click GitHub Releases updates on Windows.
class UpdateTile extends ConsumerWidget {
  const UpdateTile({super.key, required this.currentVersion});

  final String currentVersion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final update = ref.watch(appUpdateProvider);
    final controller = ref.read(appUpdateProvider.notifier);

    switch (update.status) {
      case UpdateStatus.idle:
        return ListTile(
          title: const Text('Check for updates'),
          subtitle: const Text('From GitHub Releases'),
          trailing: Icon(Icons.system_update_alt_rounded, size: 20, color: colors.text3),
          onTap: () => unawaited(controller.check()),
        );

      case UpdateStatus.checking:
        return ListTile(
          title: const Text('Checking for updates…'),
          subtitle: const Text('Contacting GitHub Releases'),
          trailing: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: colors.text3),
          ),
        );

      case UpdateStatus.upToDate:
        return ListTile(
          title: const Text('Yahya Drive is up to date'),
          subtitle: Text('Version $currentVersion is the latest · Tap to check again'),
          trailing: Icon(Icons.check_circle_outline_rounded, size: 20, color: colors.text3),
          onTap: () => unawaited(controller.check()),
        );

      case UpdateStatus.available:
        final release = update.release!;
        final sizeText = release.size == null ? '' : ' · ${Formatters.bytes(release.size!)}';
        return ListTile(
          title: Text('Update available: v${release.version}'),
          subtitle: Text(
            AppUpdater.canSelfUpdate
                ? 'Tap to review and install$sizeText'
                : 'Tap to open on GitHub$sizeText',
          ),
          trailing: FilledButton.tonal(
            onPressed: () => _showReleaseDialog(context, ref, release),
            child: Text(AppUpdater.canSelfUpdate ? 'Update' : 'Open'),
          ),
          onTap: () => _showReleaseDialog(context, ref, release),
        );

      case UpdateStatus.downloading:
        final release = update.release!;
        final progressText = update.totalBytes == null
            ? Formatters.bytes(update.receivedBytes)
            : '${Formatters.bytes(update.receivedBytes)} / ${Formatters.bytes(update.totalBytes!)}';
        return ListTile(
          title: Text('Downloading v${release.version}…'),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(progressText),
              const SizedBox(height: Space.xs),
              LinearProgressIndicator(value: update.progress),
            ],
          ),
        );

      case UpdateStatus.verifying:
        return const ListTile(
          title: Text('Verifying update…'),
          subtitle: Text('Checking payload signature and SHA-256'),
          trailing: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );

      case UpdateStatus.restarting:
        final release = update.release;
        return ListTile(
          title: const Text('Restarting Yahya Drive…'),
          subtitle: Text(release == null ? 'Applying update' : 'Applying v${release.version}'),
          trailing: const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );

      case UpdateStatus.error:
        final release = update.release;
        return ListTile(
          title: const Text('Update check failed'),
          subtitle: Text(update.error ?? 'Could not complete the update.'),
          trailing: Icon(Icons.refresh_rounded, size: 20, color: colors.text3),
          onTap: () => unawaited(release == null ? controller.check() : controller.install()),
        );
    }
  }

  Future<void> _showReleaseDialog(
    BuildContext context,
    WidgetRef ref,
    UpdateRelease release,
  ) async {
    final canSelf = AppUpdater.canSelfUpdate;
    final sizeText = release.size == null ? '' : ' (${Formatters.bytes(release.size!)})';
    final notes = release.notes.isEmpty
        ? 'A new portable Windows build of Yahya Drive is available.'
        : release.notes;

    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Yahya Drive v${release.version}'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440, maxHeight: 320),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Current version: v$currentVersion$sizeText',
                  style: context.text.bodySmall,
                ),
                const SizedBox(height: Space.m),
                SelectableText(notes),
                if (!canSelf) ...[
                  const SizedBox(height: Space.m),
                  Text(
                    '1-click install works when Yahya Drive is launched from the portable YahyaDrive.exe.',
                    style: context.text.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Later'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'github'),
            child: const Text('Release page'),
          ),
          if (canSelf)
            FilledButton(
              onPressed: () => Navigator.pop(context, 'install'),
              child: const Text('Update & restart'),
            ),
        ],
      ),
    );

    if (action == 'github') {
      await launchUrl(release.htmlUrl, mode: LaunchMode.externalApplication);
    } else if (action == 'install') {
      if (context.mounted) showSnack(context, 'Downloading Yahya Drive v${release.version}…');
      unawaited(ref.read(appUpdateProvider.notifier).install());
    }
  }
}
