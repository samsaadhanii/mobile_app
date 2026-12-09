/// The Reader's data (ARCHITECTURE.md D8): the Gītā from the app's own copy,
/// every other book from the e-reader server. Plain Dart, no Flutter.
///
/// One read per file per app session, a failed read forgotten so that the
/// next call tries again: e_reader_from_start
/// `v2/lib/data/content_source.dart` at e677954.
library;

import 'dart:convert';
import 'dart:isolate';

import '../../domain/domain.dart';
import 'analysis_adapter.dart';
import 'client.dart';
import 'content_parser.dart';
import 'legacy_index.dart';

export 'client.dart';

/// Reads one of the app's own files of the Gītā, by name (`slokas.json`).
/// Passed in by the app layer.
typedef BundledFileLoader = Future<String> Function(String name);

/// The folder of those files in the app's assets.
const gitaAssetFolder = 'assets/ereader/gita';

/// The names of those files; `book.json` is the Gītā's `books.json` entry.
const gitaBookFile = 'book.json';
const slokasFile = 'slokas.json';
const analysisFile = 'analysis.json';
const booksFile = 'books.json';

/// A read that did not give a file: carries the outcome to hand on.
class _Failed implements Exception {
  final Outcome<Never> outcome;

  const _Failed(this.outcome);
}

class EreaderEngine {
  EreaderEngine({
    required EreaderClient client,
    required BundledFileLoader bundled,
    DateTime Function()? now,
  })  : _client = client,
        _bundled = bundled,
        _now = now ?? DateTime.now;

  final EreaderClient _client;
  final BundledFileLoader _bundled;
  final DateTime Function() _now;

  Future<CatalogueBook>? _gita;
  Future<List<CatalogueBook>>? _server;
  final _slokas = <String, Future<Map<String, List<ReaderVerse>>>>{};
  final _analysis = <String, Future<Map<String, Map<String, List<Row>>>>>{};

  /// The book that ships inside the app. Never uses the network.
  Future<Outcome<ReaderBook>> bundledBook() =>
      _answer(gitaBookFile, () async => (await _bundledEntry()).book);

  /// The server's books in its order, without the one the app carries.
  Future<Outcome<List<ReaderBook>>> serverBooks() => _answer(booksFile, () async {
        final gita = await _bundledEntry();
        return [
          for (final b in await _serverCatalogue())
            if (b.book.id != gita.book.id) b.book,
        ];
      });

  /// A chapter's verses in order; `NotFound` when there are none.
  Future<Outcome<List<ReaderVerse>>> verses(ReaderChapterRef chapter) =>
      _answer(slokasFile, () async {
        final (folder, isBundled) = await _folderOf(chapter);
        final key = folder.join('/');
        final index = await (_slokas[key] ??= _kept(
          () async => _verseIndex(
              await _body([...folder, slokasFile], isBundled: isBundled)),
          () => _slokas.remove(key),
        ));
        return index[chapter.chapter] ??
            (throw const _Failed(NotFound<Never>()));
      });

  /// A verse's word analysis; found with no sentences when it has none.
  Future<Outcome<ReaderVerseAnalysis>> analysis(ReaderVerseRef verse) =>
      _answer(analysisFile, () async {
        final (folder, isBundled) = await _folderOf(verse.chapter);
        final key = folder.join('/');
        final index = await (_analysis[key] ??= _kept(
          () async => _wordIndex(
              await _body([...folder, analysisFile], isBundled: isBundled)),
          () => _analysis.remove(key),
        ));
        return analysisFromRows(
            index[verse.chapter.chapter]?[verse.number] ?? const []);
      });

  Future<Outcome<T>> _answer<T>(
      String program, Future<T> Function() read) async {
    try {
      final value = await read();
      return Found(
          value,
          // The e-reader is Samsaadhanii's own publication.
          ResultSource(
              engine: EngineId.samsaadhanii,
              program: 'ereader/$program',
              time: _now()));
    } on _Failed catch (f) {
      return switch (f.outcome) {
        NotFound() => NotFound<T>(),
        Unreachable(:final detail) => Unreachable<T>(detail),
        ServerFault(:final detail) => ServerFault<T>(detail),
        _ => ServerFault<T>('could not read $program'),
      };
    } catch (e) {
      return ServerFault<T>('could not read $program: $e');
    }
  }

  /// Keeps the future, but forgets it on failure so the next call retries.
  Future<T> _kept<T>(Future<T> Function() load, void Function() forget) =>
      load().catchError((Object e, StackTrace s) {
        forget();
        Error.throwWithStackTrace(e, s);
      });

  Future<CatalogueBook> _bundledEntry() => _gita ??= _kept(
        () async => parseCatalogue([jsonDecode(await _bundled(gitaBookFile))])
            .single,
        () => _gita = null,
      );

  Future<List<CatalogueBook>> _serverCatalogue() => _server ??= _kept(
        () async {
          final books = parseCatalogue(_decodeRows(
              await _body([booksFile], isBundled: false), booksFile));
          if (books.isEmpty) {
            throw const _Failed(ServerFault<Never>('no books in books.json'));
          }
          return books;
        },
        () => _server = null,
      );

  Future<(List<String>, bool)> _folderOf(ReaderChapterRef ref) async {
    final gita = await _bundledEntry();
    final isBundled = ref.bookId == gita.book.id;
    final book = isBundled
        ? gita
        : (await _serverCatalogue())
            .where((b) => b.book.id == ref.bookId)
            .firstOrNull;
    final folder = book?.folderOf(ref);
    if (folder == null) throw const _Failed(NotFound<Never>());
    return (folder, isBundled);
  }

  /// The text of a file: from the app for the Gītā, else from the server.
  Future<String> _body(List<String> path, {required bool isBundled}) async {
    if (isBundled) return _bundled(path.last);
    final ClientResponse response;
    try {
      response = await _client.get(path);
    } on UnreachableException catch (e) {
      throw _Failed(Unreachable<Never>(e.message));
    }
    // A missing book list is the server's fault, a missing book file is
    // simply not there.
    if (response.statusCode == 404 && path.last != booksFile) {
      throw const _Failed(NotFound<Never>());
    }
    if (response.statusCode != 200) {
      throw _Failed(ServerFault<Never>(
          'HTTP ${response.statusCode} from ${path.last}'));
    }
    return response.body;
  }
}

// A book's files run to megabytes, so they are decoded and indexed on another
// isolate and the screen stays responsive. These are top-level functions so
// that what is sent there is the text alone, not the engine and its client.

Future<Map<String, List<ReaderVerse>>> _verseIndex(String body) =>
    Isolate.run(() => indexSlokas(_decodeRows(body, slokasFile)));

Future<Map<String, Map<String, List<Row>>>> _wordIndex(String body) =>
    Isolate.run(
        () => indexAnalysis(_trimmed(_decodeRows(body, analysisFile))));

/// One object where a list is expected is taken as a list of one.
List<Object?> _decodeRows(String body, String name) =>
    switch (jsonDecode(body)) {
      List<Object?> list => list,
      Map<String, Object?> map => [map],
      _ => throw _Failed(ServerFault<Never>('$name is not a list')),
    };

/// Drops the fields the engine does not read, so a large book held for the
/// session takes less memory.
List<Object?> _trimmed(List<Object?> rows) => [
      for (final r in rows)
        if (r is Row)
          {
            for (final k in analysisFields)
              if (r.containsKey(k)) k: r[k],
          },
    ];
