import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/settings.dart';
import '../../domain/domain.dart';
import 'reader_bar_title.dart';
import 'reader_labels.dart';
import 'reader_library.dart';
import 'reader_state_view.dart';
import 'word_sheet.dart';
import 'word_views.dart';

/// A verse (`SCREENS.md` 8.4, 8.7): its lines, its words in prose or verse
/// order, and each word's analysis. Swiping or the arrows go to the verse
/// before and after, across chapter ends. Opening a verse is what Continue
/// reading remembers.
class VerseScreen extends StatefulWidget {
  const VerseScreen({
    super.key,
    required this.bookTitle,
    required this.chapter,
    required this.verse,
  });

  /// As published.
  final String bookTitle;
  final ReaderChapterRef chapter;
  final String verse;

  @override
  State<VerseScreen> createState() => _VerseScreenState();
}

class _VerseScreenState extends State<VerseScreen> {
  late final ReaderLibrary _library;
  late ReaderChapterRef _chapter = widget.chapter;

  ReaderBook? _book;

  /// The chapter's verses, or why they could not be read; null while waiting.
  Outcome<List<ReaderVerse>>? _verses;
  int _index = 0;
  Outcome<ReaderVerseAnalysis>? _analysis;

  /// Verse order instead of prose order; kept from verse to verse.
  bool _padaccheda = false;

  /// Numbers the requests, so a late answer for an earlier verse is dropped.
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    _library = context.read<ReaderLibrary>();
    _open(widget.chapter, verse: widget.verse);
  }

  List<ReaderVerse>? get _list {
    final v = _verses;
    return v is Found<List<ReaderVerse>> ? v.value : null;
  }

  ReaderVerse? get _verse => _list?[_index];

  List<ReaderChapterRef> get _chapters => [
        for (final part in _book?.parts ?? const <ReaderPart>[])
          for (final sub in part.subParts) ...sub.chapters,
      ];

  /// The book, from the app's own copy where it can be, so the Gītā never
  /// waits on the network.
  Future<Outcome<ReaderBook>> _findBook() async {
    final bundled = await _library.bundledBook();
    if (bundled is Found<ReaderBook> &&
        bundled.value.id == widget.chapter.bookId) {
      return bundled;
    }
    return switch (await _library.serverBooks()) {
      Found(:final value, :final source) => switch (
            value.where((b) => b.id == widget.chapter.bookId).firstOrNull) {
          null => const NotFound(),
          final book => Found(book, source),
        },
      NotFound() => const NotFound(),
      Unreachable(:final detail) => Unreachable(detail),
      ServerFault(:final detail) => ServerFault(detail),
      BadInput() || Unsupported() => const ServerFault('could not read books'),
    };
  }

  /// Reads [chapter] and shows [verse] of it, or its first or last verse. A
  /// chapter with nothing in it is passed over in the direction of [step].
  Future<void> _open(ReaderChapterRef chapter,
      {String? verse, int step = 1}) async {
    final turn = ++_turn;
    setState(() {
      _chapter = chapter;
      _verses = null;
      _analysis = null;
    });
    if (_book == null) {
      final book = await _findBook();
      if (!mounted || turn != _turn) return;
      switch (book) {
        case Found(:final value):
          _book = value;
        case Unreachable(:final detail):
          return setState(() => _verses = Unreachable(detail));
        case ServerFault(:final detail):
          return setState(() => _verses = ServerFault(detail));
        case NotFound() || BadInput() || Unsupported():
          return setState(() => _verses = const NotFound());
      }
    }
    final answer = await _library.verses(chapter);
    if (!mounted || turn != _turn) return;
    if (answer is NotFound<List<ReaderVerse>> && verse == null) {
      final next = _neighbour(step);
      if (next != null) return _open(next, step: step);
    }
    setState(() => _verses = answer);
    final list = _list;
    if (list == null || list.isEmpty) return;
    var index = verse == null
        ? (step < 0 ? list.length - 1 : 0)
        : list.indexWhere((v) => v.number == verse);
    if (index < 0) index = 0;
    _show(index);
  }

  /// The chapter [step] away from the one shown, or null at an end.
  ReaderChapterRef? _neighbour(int step) {
    final all = _chapters;
    final i = all.indexOf(_chapter);
    return i < 0 || i + step < 0 || i + step >= all.length
        ? null
        : all[i + step];
  }

  Future<void> _show(int index) async {
    final turn = ++_turn;
    setState(() {
      _index = index;
      _analysis = null;
    });
    final verse = _verse!;
    await context.read<AppSettings>().setReadingPosition(ReadingPosition(
          chapter: _chapter,
          verse: verse.number,
          bookTitle: widget.bookTitle,
          section: sectionOf(_book!, _chapter),
        ));
    final answer = await _library.analysis(_chapter.verse(verse.number));
    if (mounted && turn == _turn) setState(() => _analysis = answer);
  }

  bool _canStep(int step) {
    // Not while a chapter is being read: a second tap would skip it.
    if (_verses == null) return false;
    final list = _list;
    if (list != null && _index + step >= 0 && _index + step < list.length) {
      return true;
    }
    return _neighbour(step) != null;
  }

  void _step(int step) {
    if (!_canStep(step)) return;
    final list = _list;
    if (list != null && _index + step >= 0 && _index + step < list.length) {
      _show(_index + step);
    } else {
      _open(_neighbour(step)!, step: step);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final number = _verse?.number;
    final section = _book == null ? '' : sectionOf(_book!, _chapter);
    final reference = number == null
        ? ''
        : verseReference(widget.bookTitle, _chapter.chapter, number);
    final sentences = widget.bookTitle == sentencesTitle;
    final script = settings.displayScript.script;
    final under = section.isEmpty
        ? ''
        : '${SanskritText.from(section, Script.devanagari).display(script)} ';
    return Scaffold(
      appBar: AppBar(
        // A sentence's number is its own: "1000 Sentences · 999".
        title: sentences
            ? Text('$sentencesTitle ·\u00A0$reference')
            : ReaderBarTitle(bookName(widget.bookTitle), '$under$reference'),
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (details) {
          final v = details.primaryVelocity ?? 0;
          if (v < -100) _step(1);
          if (v > 100) _step(-1);
        },
        child: SizedBox.expand(
          child: ReaderStateView<List<ReaderVerse>>(
            outcome: _verses,
            onRetry: () => _open(_chapter,
                verse: widget.chapter == _chapter ? widget.verse : null),
            builder: (list) => _page(list[_index], settings),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Previous verse',
              icon: const Icon(Icons.chevron_left),
              onPressed: _canStep(-1) ? () => _step(-1) : null,
            ),
            IconButton(
              tooltip: 'Next verse',
              icon: const Icon(Icons.chevron_right),
              onPressed: _canStep(1) ? () => _step(1) : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _page(ReaderVerse verse, AppSettings settings) {
    final script = settings.displayScript.script;
    return SingleChildScrollView(
      // A new verse starts at its top.
      key: ValueKey(_chapter.verse(verse.number)),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Column(
              key: const Key('verse-lines'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final line in verse.lines)
                  Text(line.display(script),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22, height: 1.6)),
              ],
            ),
          ),
          _words(settings),
          const ReaderCreditLine(),
        ],
      ),
    );
  }

  Widget _words(AppSettings settings) {
    final answer = _analysis;
    if (answer is NotFound<ReaderVerseAnalysis> ||
        (answer is Found<ReaderVerseAnalysis> &&
            answer.value.sentences.isEmpty)) {
      return const Padding(
        padding: EdgeInsets.all(8),
        child: Text('No word analysis for this verse yet.'),
      );
    }
    return ReaderStateView<ReaderVerseAnalysis>(
      outcome: answer,
      onRetry: () => _show(_index),
      builder: (analysis) => _analysed(analysis, settings),
    );
  }

  Widget _analysed(ReaderVerseAnalysis analysis, AppSettings settings) {
    final script = settings.displayScript.script;
    // No switch for words without a place in the verse (SCREENS 8.7).
    final both = analysis.sentences.every((s) => s.verseOrder != null);
    List<ReaderWord> ordered(ReaderSentence s) =>
        both && _padaccheda ? s.verseOrder! : s.words;
    String label(String iast, String english) =>
        settings.labelLanguage == LabelLanguage.sanskrit
            ? SanskritText.from(iast, Script.iast).display(script)
            : english;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (both) ...[
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                  value: false, label: Text(label('anvayaḥ', 'Anvaya'))),
              ButtonSegment(
                  value: true,
                  label: Text(label('padacchedaḥ', 'Pada-ccheda'))),
            ],
            selected: {_padaccheda},
            onSelectionChanged: (s) => setState(() => _padaccheda = s.first),
          ),
          const SizedBox(height: 12),
        ],
        for (final (i, sentence) in analysis.sentences.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              key: Key('sentence-$i'),
              spacing: 8,
              children: [
                for (final word in ordered(sentence))
                  WordChip(
                      word: word,
                      script: script,
                      onTap: () => showWordSheet(context, word, sentence)),
              ],
            ),
          ),
        const SizedBox(height: 8),
        for (final (i, sentence) in analysis.sentences.indexed) ...[
          if (i > 0) const Divider(height: 24),
          for (final word in ordered(sentence))
            WordRow(
                word: word,
                sentence: sentence,
                settings: settings,
                onTap: () => showWordSheet(context, word, sentence)),
        ],
      ],
    );
  }
}
