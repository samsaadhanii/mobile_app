import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/settings.dart';
import '../../domain/domain.dart';
import '../gita_page/gita_page_screen.dart';
import '../reader/book_screen.dart';
import '../reader/chapter_screen.dart';
import '../reader/reader_labels.dart';
import '../reader/reader_library.dart';
import '../reader/reader_state_view.dart';

/// The Read tab (D7, `SCREENS.md` 8.1): where the user was, then the books as
/// cards, two to a row, drawn like the cards on Tools. The Gītā comes first
/// and needs no connection; the other books come from the e-reader.
class ReadPage extends StatefulWidget {
  const ReadPage({super.key, this.gitaViewFactory});

  /// Stands in for the WebView in tests.
  final GitaPageViewFactory? gitaViewFactory;

  @override
  State<ReadPage> createState() => _ReadPageState();
}

class _ReadPageState extends State<ReadPage> {
  ReaderBook? _gita;
  Outcome<List<ReaderBook>>? _books;

  @override
  void initState() {
    super.initState();
    _loadGita();
    _loadBooks();
  }

  Future<void> _loadGita() async {
    final answer = await context.read<ReaderLibrary>().bundledBook();
    if (mounted && answer is Found<ReaderBook>) {
      setState(() => _gita = answer.value);
    }
  }

  Future<void> _loadBooks() async {
    final answer = await context.read<ReaderLibrary>().serverBooks();
    if (mounted) setState(() => _books = answer);
  }

  void _retry() {
    setState(() => _books = null);
    _loadBooks();
  }

  void _push(WidgetBuilder builder) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));

  void _openBook(ReaderBook book) => _push((_) => BookScreen(book: book));

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final position = settings.lastReading;
    final books = _books;

    final gita = _BookCard(
      nameEn: bookName(gitaTitle),
      nameSa: gitaTitle,
      note: 'Works offline',
      onTap: () {
        if (_gita != null) _openBook(_gita!);
      },
    );
    final others = [
      if (books is Found<List<ReaderBook>>)
        for (final b in books.value)
          _BookCard(
            nameEn: englishBookName(b.title.published),
            // A title that is also the English name is written once.
            nameSa: englishBookName(b.title.published) == b.title.published
                ? null
                : b.title.published,
            onTap: () => _openBook(b),
          ),
    ];
    // Sarath Oruganti's page (D6), until the verse screen replaces it.
    final sarath = _BookCard(
      nameEn: 'Bhagavad Gītā',
      nameSa: 'भगवद्गीता',
      note: gitaPageCredit,
      onTap: () => _push((_) => widget.gitaViewFactory == null
          ? const GitaPageScreen()
          : GitaPageScreen(viewFactory: widget.gitaViewFactory!)),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Read')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        children: [
          if (position != null)
            Card(
              key: const Key('continue-reading'),
              margin: const EdgeInsets.all(4),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: const Icon(Icons.bookmark_outline),
                title: Text(
                    continueLabel(position, settings.displayScript.script)),
                onTap: () => _push((_) => ChapterScreen(
                    bookTitle: position.bookTitle,
                    chapter: position.chapter,
                    scrollTo: position.verse)),
              ),
            ),
          if (books is Found<List<ReaderBook>>)
            ..._rows([gita, ...others, sarath])
          else ...[
            ..._rows([gita]),
            _waitingOrFailed(books),
            ..._rows([sarath]),
          ],
        ],
      ),
    );
  }

  /// Where the other books will be.
  Widget _waitingOrFailed(Outcome<List<ReaderBook>>? books) => switch (books) {
        null => const Padding(
            key: Key('books-waiting'),
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
        Unreachable() => ReaderMessage(
            key: const Key('books-unreachable'),
            title: 'The other books need an internet connection',
            onRetry: _retry),
        _ => ReaderMessage(
            key: const Key('books-serverFault'),
            title: "The e-reader sent an answer the app can't read.",
            onRetry: _retry),
      };

  List<Widget> _rows(List<Widget> cards) => [
        for (var i = 0; i < cards.length; i += 2)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: cards[i]),
                Expanded(
                    child: i + 1 < cards.length
                        ? cards[i + 1]
                        : const SizedBox.shrink()),
              ],
            ),
          ),
      ];
}

/// One book: its English name where the app knows one, its Devanagari title,
/// and a quiet bottom line.
class _BookCard extends StatelessWidget {
  const _BookCard(
      {required this.nameEn,
      required this.nameSa,
      this.note,
      required this.onTap});

  final String? nameEn;
  final String? nameSa;
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.all(4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (nameEn != null)
                Text(nameEn!,
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(fontWeight: FontWeight.w500, height: 1.2)),
              // A title: always Devanagari, never below 16 sp.
              if (nameSa != null)
                Text(nameSa!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 16,
                        height: 1.25,
                        color: theme.colorScheme.onSurfaceVariant)),
              const Spacer(),
              if (note != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(note!,
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
