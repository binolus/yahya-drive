import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/l10n/app_strings.dart';

enum _BlockKind { h1, h2, h3, bullet, paragraph }

class _NoteBlock {
  const _NoteBlock(this.kind, this.text);

  final _BlockKind kind;
  final String text;
}

/// Renders GitHub Release notes or `CHANGELOG.md` Markdown with clean
/// typography (headings, bullet lists, **bold**, *italic*, `inline code`,
/// and [links](url)) matching Yahya Drive's theme.
class ReleaseNotesView extends StatelessWidget {
  const ReleaseNotesView({
    super.key,
    required this.markdown,
    this.hideVerificationSection = true,
    this.hideTopTitle = false,
  });

  final String markdown;

  /// Omits the trailing `### Verification` SHA-256 hash section when the
  /// update dialog already communicates automatic SHA-256 verification.
  final bool hideVerificationSection;

  /// Omits a leading `# Title` heading (useful when the dialog already shows it).
  final bool hideTopTitle;

  @override
  Widget build(BuildContext context) {
    final blocks = _parseBlocks(
      markdown,
      hideVerification: hideVerificationSection,
      hideTopTitle: hideTopTitle,
    );
    final colors = context.colors;
    final text = context.text;

    if (blocks.isEmpty) {
      return Text(context.tr('A new portable Windows build of Yahya Drive is available.'),
        style: text.bodyMedium?.copyWith(color: colors.text2),
      );
    }

    final children = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      final block = blocks[i];
      switch (block.kind) {
        case _BlockKind.h1:
          if (children.isNotEmpty) {
            children.add(const SizedBox(height: Space.l));
          }
          children.add(
            Text.rich(
              TextSpan(
                style: text.titleMedium?.copyWith(color: colors.text),
                children: _parseInline(block.text, context, isHeading: true),
              ),
            ),
          );
          children.add(const SizedBox(height: Space.s));
        case _BlockKind.h2:
          if (children.isNotEmpty) {
            children.add(const SizedBox(height: Space.l));
            children.add(Divider(height: 1, color: colors.line));
            children.add(const SizedBox(height: Space.l));
          }
          children.add(
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    block.text,
                    style: text.labelMedium?.copyWith(
                      color: colors.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          );
          children.add(const SizedBox(height: Space.s));
        case _BlockKind.h3:
          if (children.isNotEmpty) {
            children.add(const SizedBox(height: Space.m));
          }
          children.add(
            Text.rich(
              TextSpan(
                style: text.labelLarge?.copyWith(color: colors.text),
                children: _parseInline(block.text, context, isHeading: true),
              ),
            ),
          );
          children.add(const SizedBox(height: Space.s));
        case _BlockKind.bullet:
          children.add(
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7, right: Space.s),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: colors.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: text.bodyMedium?.copyWith(color: colors.text2, height: 1.5),
                        children: _parseInline(block.text, context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        case _BlockKind.paragraph:
          children.add(
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s),
              child: Text.rich(
                TextSpan(
                  style: text.bodySmall?.copyWith(color: colors.text2, height: 1.45),
                  children: _parseInline(block.text, context),
                ),
              ),
            ),
          );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  static List<_NoteBlock> _parseBlocks(
    String raw, {
    required bool hideVerification,
    required bool hideTopTitle,
  }) {
    final blocks = <_NoteBlock>[];
    var skipSection = false;
    var seenNonEmpty = false;

    for (final rawLine in raw.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      final headingMatch = RegExp(r'^(#{1,6})\s+(.+)$').firstMatch(line);
      if (headingMatch != null) {
        final hashes = headingMatch.group(1)!.length;
        final title = headingMatch.group(2)!.trim();
        if (!seenNonEmpty && hideTopTitle && hashes == 1) {
          seenNonEmpty = true;
          continue;
        }
        seenNonEmpty = true;
        if (hideVerification && title.toLowerCase().startsWith('verification')) {
          skipSection = true;
          continue;
        }
        skipSection = false;
        final kind = switch (hashes) {
          1 => _BlockKind.h1,
          2 => _BlockKind.h2,
          _ => _BlockKind.h3,
        };
        blocks.add(_NoteBlock(kind, title));
        continue;
      }

      seenNonEmpty = true;
      if (skipSection) continue;

      final bulletMatch = RegExp(r'^[-*•]\s+(.+)$').firstMatch(line);
      if (bulletMatch != null) {
        blocks.add(_NoteBlock(_BlockKind.bullet, bulletMatch.group(1)!.trim()));
        continue;
      }

      blocks.add(_NoteBlock(_BlockKind.paragraph, line));
    }

    return blocks;
  }

  static final _inlinePattern = RegExp(
    r'\[([^\]]+)\]\(([^)]+)\)|\*\*([^*]+)\*\*|`([^`]+)`|\*([^*]+)\*',
  );

  static List<InlineSpan> _parseInline(
    String input,
    BuildContext context, {
    bool isHeading = false,
  }) {
    final colors = context.colors;
    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final match in _inlinePattern.allMatches(input)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: input.substring(cursor, match.start)));
      }
      if (match.group(1) case final linkText?) {
        spans.add(
          TextSpan(
            text: linkText,
            style: TextStyle(
              color: colors.accent,
              fontWeight: FontWeight.w500,
            ),
          ),
        );
      } else if (match.group(3) case final boldText?) {
        spans.add(
          TextSpan(
            text: boldText,
            style: TextStyle(
              color: colors.text,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      } else if (match.group(4) case final codeText?) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 1),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: colors.surface2,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: colors.line),
              ),
              child: Text(
                codeText,
                style: TextStyle(
                  fontFamily: 'Consolas',
                  fontSize: isHeading ? 12.5 : 12,
                  color: colors.text,
                  height: 1.2,
                ),
              ),
            ),
          ),
        );
      } else if (match.group(5) case final italicText?) {
        spans.add(
          TextSpan(
            text: italicText,
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      }
      cursor = match.end;
    }

    if (cursor < input.length) {
      spans.add(TextSpan(text: input.substring(cursor)));
    }
    return spans;
  }
}

/// Opens a formatted dialog displaying the bundled `CHANGELOG.md`.
Future<void> showChangelogDialog(
  BuildContext context, {
  required String currentVersion,
  Future<String> Function()? loadChangelog,
}) {
  final future = (loadChangelog ?? () => rootBundle.loadString('CHANGELOG.md'))();
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final colors = dialogContext.colors;
      final text = dialogContext.text;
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
                borderRadius: BorderRadius.circular(context.radii.control),
              ),
              child: Icon(Icons.history_rounded, size: 20, color: colors.accent),
            ),
            SizedBox(width: Space.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(context.tr('Changelog'), style: text.titleMedium),
                  SizedBox(height: 2),
                  Text(
                    context.tr('Current version: v$currentVersion'),
                    style: text.bodySmall?.copyWith(color: colors.text2),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 420),
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: colors.bg,
              borderRadius: BorderRadius.circular(context.radii.card),
              border: Border.all(color: colors.line),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(context.radii.card),
              child: FutureBuilder<String>(
                future: future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(Space.xl),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    );
                  }
                  if (snapshot.hasError || !snapshot.hasData) {
                    return Padding(
                      padding: EdgeInsets.all(Space.l),
                      child: Text(context.tr('Could not load the changelog.'),
                        style: text.bodyMedium?.copyWith(color: colors.text2),
                      ),
                    );
                  }
                  return SelectionArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(Space.l),
                      child: ReleaseNotesView(
                        markdown: snapshot.data!,
                        hideVerificationSection: false,
                        hideTopTitle: true,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        actions: [
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(context.tr('Close')),
          ),
        ],
      );
    },
  );
}
