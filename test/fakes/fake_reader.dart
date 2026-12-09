import 'package:mobile_app/domain/domain.dart';
import 'package:mobile_app/features/reader/reader_library.dart';

final source = ResultSource(
    engine: EngineId.samsaadhanii,
    program: 'ereader/slokas.json',
    time: DateTime(2026));

ReaderTitle title(String published) => ReaderTitle(
    published,
    published.contains(RegExp(r'[ऀ-ॿ]'))
        ? SanskritText.from(published, Script.devanagari)
        : null);

/// A book from `{(part, sub-part): [chapter ids]}`, one part per entry.
ReaderBook book(String id, String name, Map<(String, String), List<String>> of) =>
    ReaderBook(id: id, title: title(name), parts: [
      for (final (i, e) in of.entries.indexed)
        ReaderPart(title(e.key.$1), [
          ReaderSubPart(title(e.key.$2), [
            for (final c in e.value)
              ReaderChapterRef(
                  bookId: id, part: i + 1, subPart: 1, chapter: c),
          ]),
        ]),
    ]);

final gitaBook = book('shrimadbhagavadgita', 'श्रीमद्भगवद्गीता', {
  ('', ''): ['1', '2'],
});

final upanishads = book('upanishad', 'उपनिषद्', {
  ('ईशावास्योपनिषद्', ''): ['1'],
  ('कठोपनिषद्', ''): ['1'],
});

final sentencesBook = book('1000-sentences', '1000 Sentences', {
  ('', ''): ['3'],
});

/// A book the app has no English name for.
final newBook = book('hitopadesha', 'हितोपदेशः', {
  ('', ''): ['1'],
});

ReaderVerse verse(String number, String line) => ReaderVerse(
    number: number,
    label: number,
    lines: [SanskritText.from(line, Script.devanagari)]);

/// Books and verses held in memory. [offline] fails every call that would use
/// the network; the Gītā never does.
class FakeReader implements ReaderLibrary {
  FakeReader({this.offline = false, this.verseCount = 3});

  bool offline;
  int verseCount;
  int bookCalls = 0;

  @override
  Future<Outcome<ReaderBook>> bundledBook() async => Found(gitaBook, source);

  @override
  Future<Outcome<List<ReaderBook>>> serverBooks() async {
    bookCalls++;
    return offline
        ? const Unreachable('offline')
        : Found([upanishads, sentencesBook, newBook], source);
  }

  @override
  Future<Outcome<List<ReaderVerse>>> verses(ReaderChapterRef chapter) async {
    if (offline && chapter.bookId != gitaBook.id) {
      return const Unreachable('offline');
    }
    return Found([
      for (var i = 1; i <= verseCount; i++) verse('$i', 'धर्मक्षेत्रे $i'),
    ], source);
  }
}
