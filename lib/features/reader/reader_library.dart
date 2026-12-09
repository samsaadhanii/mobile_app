import '../../domain/domain.dart';

/// What the Reader's screens ask of the e-reader's data. Screens never import
/// an engine (ARCHITECTURE.md 8.2); `lib/app` provides this.
abstract interface class ReaderLibrary {
  /// The book that ships inside the app. Never uses the network.
  Future<Outcome<ReaderBook>> bundledBook();

  /// The server's books, without the one the app carries.
  Future<Outcome<List<ReaderBook>>> serverBooks();

  Future<Outcome<List<ReaderVerse>>> verses(ReaderChapterRef chapter);

  /// A verse's word analysis; found with no sentences when it has none.
  Future<Outcome<ReaderVerseAnalysis>> analysis(ReaderVerseRef verse);
}
