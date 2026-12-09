import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/settings.dart';
import '../../domain/domain.dart';
import '../reader/book_screen.dart';
import '../reader/reader_labels.dart';
import '../reader/reader_library.dart';
import '../reader/reader_state_view.dart';
import '../reader/verse_screen.dart';

/// The Read tab (D7, `SCREENS.md` 8.1): where the user was, then the books as
/// cards, two to a row where every name fits, drawn like the cards on Tools. The Gītā comes first
/// and needs no connection; the other books come from the e-reader.
class ReadPage extends StatefulWidget {
  const ReadPage({super.key});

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
    return Scaffold(
      appBar: AppBar(title: const Text('Read')),
      body: LayoutBuilder(builder: (context, constraints) {
        // The list's, the card's and the text's own padding come off a half.
        final room = (constraints.maxWidth - 24) / 2 - 8 - 24;
        final two = [gita, ...others].every((c) => c.fitsIn(context, room));
        return ListView(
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
                  onTap: () => _push((_) => VerseScreen(
                      bookTitle: position.bookTitle,
                      chapter: position.chapter,
                      verse: position.verse)),
                ),
              ),
            ..._rows([gita, ...others], two: two),
            if (books is! Found<List<ReaderBook>>) _waitingOrFailed(books),
          ],
        );
      }),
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

  List<Widget> _rows(List<Widget> cards, {required bool two}) => [
        if (!two)
          for (final card in cards) card,
        for (var i = 0; two && i < cards.length; i += 2)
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

  static TextStyle? _enStyle(ThemeData theme) => theme.textTheme.bodyLarge
      ?.copyWith(fontWeight: FontWeight.w500, height: 1.2);

  // A title: always Devanagari, never below 16 sp.
  static TextStyle? _saStyle(ThemeData theme) =>
      theme.textTheme.bodyMedium?.copyWith(
          fontSize: 16,
          height: 1.25,
          color: theme.colorScheme.onSurfaceVariant);

  /// Whether every word of the titles fits [width], so that none is broken.
  bool fitsIn(BuildContext context, double width) {
    final theme = Theme.of(context);
    bool fits(String? text, TextStyle? style) =>
        text == null ||
        text.split(' ').every((word) {
          final painter = TextPainter(
            text: TextSpan(
                text: word,
                style: DefaultTextStyle.of(context).style.merge(style)),
            textDirection: TextDirection.ltr,
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final result = painter.width <= width;
          painter.dispose();
          return result;
        });
    return fits(nameEn, _enStyle(theme)) && fits(nameSa, _saStyle(theme));
  }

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
          // Spread, so that the note sits at the foot of the taller card.
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (nameEn != null) Text(nameEn!, style: _enStyle(theme)),
                  if (nameSa != null) Text(nameSa!, style: _saStyle(theme)),
                ],
              ),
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
