import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/settings.dart';
import '../../domain/domain.dart';
import 'chapter_screen.dart';
import 'reader_labels.dart';
import 'reader_library.dart';
import 'reader_state_view.dart';

/// Each chapter's verses; a chapter the files have nothing for is not in it.
typedef _Counts = Map<ReaderChapterRef, List<ReaderVerse>>;

/// A book: its chapters, under the titles of its parts (`SCREENS.md` 8.2).
class BookScreen extends StatefulWidget {
  const BookScreen({super.key, required this.book});

  final ReaderBook book;

  @override
  State<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<BookScreen> {
  Outcome<_Counts>? _counts;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// The counts come from the book's verse files; the engine reads each file
  /// once however many chapters ask for it.
  Future<void> _load() async {
    final library = context.read<ReaderLibrary>();
    final chapters = [
      for (final part in widget.book.parts)
        for (final sub in part.subParts) ...sub.chapters,
    ];
    final answers = await Future.wait(chapters.map(library.verses));
    if (!mounted) return;
    setState(() => _counts = _countsOf(chapters, answers));
  }

  Outcome<_Counts> _countsOf(List<ReaderChapterRef> chapters,
      List<Outcome<List<ReaderVerse>>> answers) {
    final counts = <ReaderChapterRef, List<ReaderVerse>>{};
    ResultSource? source;
    for (final (i, answer) in answers.indexed) {
      switch (answer) {
        case Found(:final value, source: final s):
          counts[chapters[i]] = value;
          source = s;
        case NotFound():
          break;
        case Unreachable(:final detail):
          return Unreachable(detail);
        case ServerFault(:final detail):
          return ServerFault(detail);
        case BadInput() || Unsupported():
          return const ServerFault('could not read the verses');
      }
    }
    return source == null ? const NotFound() : Found(counts, source);
  }

  void _retry() {
    setState(() => _counts = null);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(bookName(widget.book.title.published))),
      body: ReaderStateView<_Counts>(
        outcome: _counts,
        onRetry: _retry,
        builder: _list,
      ),
    );
  }

  Widget _list(_Counts counts) {
    final settings = context.watch<AppSettings>();
    final theme = Theme.of(context);
    final script = settings.displayScript.script;
    final sentences = widget.book.title.published == sentencesTitle;

    Widget heading(ReaderTitle title, TextStyle? style) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(titleText(title, script), style: style),
        );

    final rows = <Widget>[];
    for (final part in widget.book.parts) {
      if (!part.title.isEmpty) {
        rows.add(heading(part.title, theme.textTheme.titleLarge));
      }
      for (final sub in part.subParts) {
        if (!sub.title.isEmpty) {
          rows.add(heading(sub.title, theme.textTheme.titleMedium));
        }
        for (final chapter in sub.chapters) {
          final verses = counts[chapter];
          final section = sectionOf(widget.book, chapter);
          // A group of verses is named by them and needs no count.
          final range = verses == null || !isGroupsBook(chapter)
              ? null
              : verseRangeLabel(verses,
                  language: settings.labelLanguage, display: script);
          rows.add(ListTile(
            title: Text(range ??
                chapterLabel(chapter,
                    section: section,
                    language: settings.labelLanguage,
                    display: script)),
            subtitle: verses == null || range != null
                ? null
                : Text(countLabel(verseCount(verses, sentences: sentences),
                    sentences: sentences,
                    language: settings.labelLanguage,
                    display: script)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => ChapterScreen(
                  bookTitle: widget.book.title.published,
                  section: section,
                  chapter: chapter),
            )),
          ));
        }
      }
    }
    rows.add(const ReaderCreditLine());
    return ListView.builder(
      itemCount: rows.length,
      itemBuilder: (_, i) => rows[i],
    );
  }
}
