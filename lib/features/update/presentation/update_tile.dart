import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/format/formatters.dart';
import '../../../core/widgets/common.dart';
import '../data/app_updater.dart';
import 'release_notes_view.dart';
import '../../../core/l10n/app_strings.dart';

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
          title: Text(context.tr('Check for updates')),
          subtitle: Text(context.tr('From GitHub Releases')),
          trailing: Icon(Icons.system_update_alt_rounded, size: 20, color: colors.text3),
          onTap: () => unawaited(controller.check()),
        );

      case UpdateStatus.checking:
        return ListTile(
          title: Text(context.tr('Checking for updates…')),
          subtitle: Text(context.tr('Contacting GitHub Releases')),
          trailing: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: colors.text3),
          ),
        );

      case UpdateStatus.upToDate:
        return ListTile(
          title: Text(context.tr('Yahya Drive is up to date')),
          subtitle: Text(context.tr('Version $currentVersion is the latest · Tap to check again')),
          trailing: Icon(Icons.check_circle_outline_rounded, size: 20, color: colors.text3),
          onTap: () => unawaited(controller.check()),
        );

      case UpdateStatus.available:
        final release = update.release!;
        final sizeText = release.size == null ? '' : ' · ${Formatters.bytes(release.size!)}';
        return ListTile(
          title: Text(context.tr('Update available: v${release.version}')),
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
          title: Text(context.tr('Downloading v${release.version}…')),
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
        return ListTile(
          title: Text(context.tr('Verifying update…')),
          subtitle: Text(context.tr('Checking payload signature and SHA-256')),
          trailing: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );

      case UpdateStatus.restarting:
        final release = update.release;
        return ListTile(
          title: Text(context.tr('Restarting Yahya Drive…')),
          subtitle: Text(
            context.tr(release == null ? 'Applying update' : 'Applying v${release.version}'),
          ),
          trailing: const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );

      case UpdateStatus.error:
        final release = update.release;
        return ListTile(
          title: Text(context.tr('Update check failed')),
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
    final sizeText = release.size == null ? null : Formatters.bytes(release.size!);

    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.colors;
        final text = dialogContext.text;

        Widget pill(String label, {IconData? icon, bool accent = false}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: accent ? colors.accentSoft : colors.surface2,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: accent ? colors.accent.withValues(alpha: 0.25) : colors.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13, color: accent ? colors.accent : colors.text2),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: text.labelSmall?.copyWith(
                  color: accent ? colors.accent : colors.text2,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );

        return AlertDialog(
          titlePadding: const EdgeInsets.fromLTRB(Space.xl, Space.xl, Space.xl, Space.m),
          contentPadding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.l),
          actionsPadding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.l),
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.accentSoft,
                  borderRadius: BorderRadius.circular(dialogContext.radii.control),
                ),
                child: Icon(Icons.system_update_alt_rounded, size: 20, color: colors.accent),
              ),
              const SizedBox(width: Space.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Yahya Drive v${release.version}', style: text.titleMedium),
                    SizedBox(height: 2),
                    Text(context.tr('Update available'),
                      style: text.bodySmall?.copyWith(color: colors.text2),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480, maxHeight: 380),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.xs,
                  children: [
                    pill('v$currentVersion  →  v${release.version}', accent: true),
                    if (sizeText != null) pill(sizeText, icon: Icons.download_rounded),
                    if (release.checksumsUrl != null)
                      pill('SHA-256 verified', icon: Icons.verified_user_outlined),
                  ],
                ),
                const SizedBox(height: Space.m),
                Flexible(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: colors.bg,
                      borderRadius: BorderRadius.circular(dialogContext.radii.card),
                      border: Border.all(color: colors.line),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(dialogContext.radii.card),
                      child: SelectionArea(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(Space.l),
                          child: ReleaseNotesView(markdown: release.notes),
                        ),
                      ),
                    ),
                  ),
                ),
                if (!canSelf) ...[
                  SizedBox(height: Space.m),
                  Text(context.tr('1-click install works when Yahya Drive is launched from the portable YahyaDrive.exe.'),
                    style: text.bodySmall?.copyWith(color: colors.text3),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(context.tr('Later')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'github'),
              child: Text(context.tr('Release page')),
            ),
            if (canSelf)
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, 'install'),
                child: Text(context.tr('Update & restart')),
              ),
          ],
        );
      },
    );

    if (action == 'github') {
      await launchUrl(release.htmlUrl, mode: LaunchMode.externalApplication);
    } else if (action == 'install') {
      if (context.mounted) showSnack(context, 'Downloading Yahya Drive v${release.version}…');
      unawaited(ref.read(appUpdateProvider.notifier).install());
    }
  }
}
