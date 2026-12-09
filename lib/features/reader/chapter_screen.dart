import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/settings.dart';
import '../../domain/domain.dart';
import 'reader_bar_title.dart';
import 'reader_labels.dart';
import 'reader_library.dart';
import 'reader_state_view.dart';
import 'verse_screen.dart';

/// A chapter: one row per verse, its number and first line (`SCREENS.md`
/// 8.3). A row opens the verse.
class ChapterScreen extends StatefulWidget {
  const ChapterScreen({
    super.key,
    required this.bookTitle,
    required this.chapter,
    this.section = '',
  });

  /// As published.
  final String bookTitle;
  final ReaderChapterRef chapter;

  /// The published titles of the parts the chapter is under.
  final String section;

  @override
  State<ChapterScreen> createState() => _ChapterScreenState();
}

class _ChapterScreenState extends State<ChapterScreen> {
  Outcome<List<ReaderVerse>>? _verses;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final answer = await context.read<ReaderLibrary>().verses(widget.chapter);
    if (mounted) setState(() => _verses = answer);
  }

  void _retry() {
    setState(() => _verses = null);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final script = settings.displayScript.script;
    final verses = _verses;
    final range =
        verses is Found<List<ReaderVerse>> && isGroupsBook(widget.chapter)
            ? verseRangeLabel(verses.value,
                language: settings.labelLanguage, display: script)
            : null;
    return Scaffold(
      appBar: AppBar(
        title: ReaderBarTitle(
          bookName(widget.bookTitle),
          range ??
              chapterLabel(widget.chapter,
                  section: widget.section,
                  language: settings.labelLanguage,
                  display: script),
        ),
      ),
      body: ReaderStateView<List<ReaderVerse>>(
        outcome: _verses,
        onRetry: _retry,
        builder: (verses) => _list(verses, script),
      ),
    );
  }

  Widget _list(List<ReaderVerse> verses, Script script) {
    final theme = Theme.of(context);
    return ListView.builder(
      itemCount: verses.length + 1,
      itemBuilder: (context, i) {
        if (i == verses.length) return const ReaderCreditLine();
        final verse = verses[i];
        return InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => VerseScreen(
              bookTitle: widget.bookTitle,
              chapter: widget.chapter,
              verse: verse.number,
            ),
          )),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
        );
      },
    );
  }
}
