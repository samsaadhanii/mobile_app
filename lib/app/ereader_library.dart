import 'package:flutter/services.dart' show rootBundle;

import '../domain/domain.dart';
import '../engines/ereader/ereader_engine.dart';
import '../features/reader/reader_library.dart';

/// The Reader's data from the e-reader engine, with the Gītā read from the
/// app's assets.
class EreaderLibrary implements ReaderLibrary {
  EreaderLibrary({EreaderClient? client})
      : _engine = EreaderEngine(
          client: client ?? HttpEreaderClient(),
          // Not cached: the engine keeps what it makes of the file.
          bundled: (name) =>
              rootBundle.loadString('$gitaAssetFolder/$name', cache: false),
        );

  final EreaderEngine _engine;

  @override
  Future<Outcome<ReaderBook>> bundledBook() => _engine.bundledBook();

  @override
  Future<Outcome<List<ReaderBook>>> serverBooks() => _engine.serverBooks();

  @override
  Future<Outcome<List<ReaderVerse>>> verses(ReaderChapterRef chapter) =>
      _engine.verses(chapter);

  @override
  Future<Outcome<ReaderVerseAnalysis>> analysis(ReaderVerseRef verse) =>
      _engine.analysis(verse);
}
