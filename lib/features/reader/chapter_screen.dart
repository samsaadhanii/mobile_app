import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/settings.dart';
import '../../domain/domain.dart';
import 'reader_labels.dart';
import 'reader_library.dart';
import 'reader_state_view.dart';

/// A chapter: one row per verse, its number and first line (`SCREENS.md`
/// 8.3). The rows open nothing until the verse screen exists.
class ChapterScreen extends StatefulWidget {
  const ChapterScreen({
    super.key,
    required this.bookTitle,
    required this.chapter,
    this.scrollTo,
  });

  /// As published.
  final String bookTitle;
  final ReaderChapterRef chapter;

  /// The number of a verse to start at, from Continue reading.
  final String? scrollTo;

  @override
  State<ChapterScreen> createState() => _ChapterScreenState();
}

class _ChapterScreenState extends State<ChapterScreen> {
  final _target = GlobalKey();
  Outcome<List<ReaderVerse>>? _verses;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final answer = await context.read<ReaderLibrary>().verses(widget.chapter);
    if (!mounted) return;
    setState(() => _verses = answer);
    if (widget.scrollTo != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _target.currentContext;
        if (target != null) Scrollable.ensureVisible(target);
      });
    }
  }

  void _retry() {
    setState(() => _verses = null);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(bookName(widget.bookTitle),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium),
            Text(
                chapterLabel(widget.chapter.chapter,
                    sentences: widget.bookTitle == sentencesTitle,
                    language: settings.labelLanguage,
                    display: settings.displayScript.script),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall),
          ],
        ),
      ),
      body: ReaderStateView<List<ReaderVerse>>(
        outcome: _verses,
        onRetry: _retry,
        builder: (verses) => _list(verses, settings.displayScript.script),
      ),
    );
  }

  Widget _list(List<ReaderVerse> verses, Script script) {
    final theme = Theme.of(context);
    // Every row is built, so that the one to start at can be scrolled to.
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final verse in verses)
            Container(
              key: verse.number == widget.scrollTo ? _target : null,
              color: verse.number == widget.scrollTo
                  ? theme.colorScheme.secondaryContainer
                  : null,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                        minWidth: MediaQuery.textScalerOf(context).scale(48)),
                    child: Text(numberText(verse.number),
                        style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                        verse.lines.isEmpty
                            ? ''
                            : verse.lines.first.display(script),
                        style: theme.textTheme.bodyLarge),
                  ),
                ],
              ),
            ),
          const ReaderCreditLine(),
        ],
      ),
    );
  }
}
