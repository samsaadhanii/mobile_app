import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_app/domain/domain.dart';
import 'package:mobile_app/engines/ereader/analysis_adapter.dart';
import 'package:mobile_app/engines/ereader/ereader_engine.dart';
import 'package:mobile_app/engines/ereader/ids.dart';
import 'package:mobile_app/engines/ereader/tags.dart';
import 'package:mobile_app/engines/ereader/text.dart';

/// Answers from test/fixtures/ereader/, slices of the live files
/// (8 Dec 2026). A file that is not there is a 404.
class FixtureClient implements EreaderClient {
  final calls = <String>[];

  @override
  Future<ClientResponse> get(List<String> path) async {
    calls.add(path.join('/'));
    final file = File('test/fixtures/ereader/${path.join('/')}');
    return file.existsSync()
        ? ClientResponse(200, file.readAsStringSync())
        : const ClientResponse(404, 'Not Found');
  }
}

/// Answers every call the same way.
class FixedClient implements EreaderClient {
  FixedClient(this.answer);

  ClientResponse? answer;
  int calls = 0;

  @override
  Future<ClientResponse> get(List<String> path) async {
    calls++;
    return answer ?? (throw const UnreachableException('offline'));
  }
}

Future<String> bundled(String name) =>
    File('$gitaAssetFolder/$name').readAsString();

EreaderEngine engineWith(EreaderClient client) =>
    EreaderEngine(client: client, bundled: bundled);

T value<T>(Outcome<T> outcome) => (outcome as Found<T>).value;

String deva(SanskritText t) => t.display(Script.devanagari);

const gitaId = 'shrimadbhagavadgita';

ReaderChapterRef chapter(String book, String id, {int part = 1}) =>
    ReaderChapterRef(bookId: book, part: part, subPart: 1, chapter: id);

void main() {
  test('a result names the file it was read from', () async {
    final engine = engineWith(FixtureClient());
    final verses = await engine.verses(chapter(gitaId, '1'));
    final words = await engine.analysis(chapter(gitaId, '1').verse('1'));
    expect((verses as Found<List<ReaderVerse>>).source.program,
        'ereader/slokas.json');
    expect((words as Found<ReaderVerseAnalysis>).source.program,
        'ereader/analysis.json');
    expect(words.source.engine, EngineId.samsaadhanii);
  });

  group('ids', () {
    test('padding does not make another id', () {
      expect(canonicalId('03'), canonicalId('3'));
      expect(canonicalId('  041'), '41');
    });

    test('chapters and verses go by their numbers', () {
      final ids = ['10', 'MAHE-01', '2', '030_2', '004-006', '1', '030_1', '7']
        ..sort(compareIds);
      expect(ids,
          ['1', '2', '004-006', '7', '10', '030_1', '030_2', 'MAHE-01']);
    });
  });

  group('tags', () {
    List<FeatureValue> values(String raw) =>
        [for (final f in parseTags(raw).features) f.value];

    test('a noun', () {
      expect(parseTags('क्षेत्र{नपुं;7;एक}').headword!.wx, 'kRewra');
      expect(values('क्षेत्र{नपुं;7;एक}'), [
        FeatureValue.neuter,
        FeatureValue.locative,
        FeatureValue.singular,
      ]);
    });

    test('a verb, its homonym number kept apart', () {
      const raw = 'कृ3{कर्तरि;लङ्;प्र;बहु;आत्मनेपदी;तनादिः}';
      final tags = parseTags(raw);
      expect(tags.headword!.wx, 'kq');
      expect(tags.homonym, 3);
      expect(tags.finiteVerb, isTrue);
      expect(tags.unmapped, isEmpty);
      expect(values(raw), [
        FeatureValue.kartari,
        FeatureValue.lan,
        FeatureValue.third,
        FeatureValue.plural,
        FeatureValue.atmanepada,
        FeatureValue.tanadi,
      ]);
    });

    test('an indeclinable', () {
      final tags = parseTags('च{अव्य}');
      expect(tags.indeclinable, isTrue);
      expect(tags.features, isEmpty);
    });

    test('a value that cannot be mapped is kept as text', () {
      final tags = parseTags('वात(वा1;क्त;ध्;अदादिः)');
      expect(tags.unmapped, containsAll(['ध्']));
      final kept =
          tags.features.singleWhere((f) => f.original == 'ध्');
      expect(kept.kind, FeatureKind.unknown);
      expect(kept.text, SanskritText.from('ध्', Script.devanagari));
    });

    test('a kṛt suffix with its lakāra does not make a finite verb', () {
      final tags = parseTags('सञ्जनयत्{पुं;1;एक(जन्2;शतृ_लट्;दिवादिः)}');
      expect(tags.finiteVerb, isFalse);
      expect(tags.features.map((f) => f.kind), containsAll([
        FeatureKind.krtPratyaya,
        FeatureKind.lakara,
        FeatureKind.gana,
      ]));
      expect(tags.unmapped, isEmpty);
      expect(tags.root, SanskritText.from('जन्', Script.devanagari));
    });

    test('groups in two pieces, and other readings after a slash', () {
      expect(values('एतद्{पुं}{1;बहु}'), [
        FeatureValue.masculine,
        FeatureValue.nominative,
        FeatureValue.plural,
      ]);
      final tags = parseTags('महत्{पुं;7;एक}/मह्1{कर्तरि;लट्}');
      expect(tags.finiteVerb, isFalse);
      expect(tags.unmapped, ['मह्1{कर्तरि;लट्}']);
    });
  });

  test('a joiner before a virama does not split the syllable', () {
    // Live Sundarakāṇḍa: द, joiner, virama, ग.
    expect(sanskrit('\u0926\u200d\u094d\u0917').wx, 'xga');
  });

  group('relations', () {
    test('Sanskrit names, Latin codes, several at once, and none', () {
      expect(parseRelations('T6,1.2'),
          const [ReaderRelation(code: 'T6', target: '1.2')]);
      expect(parseRelations('कर्ता,5.1;कर्ता,3.1').map((r) => r.target),
          ['5.1', '3.1']);
      expect(deva(parseRelations('वाक्य:कर्म,2.1').single.name!), 'वाक्य:कर्म');
      expect(parseRelations('-'), isEmpty);
    });
  });

  group('the Gītā, from the app', () {
    // Every call to the network would fail.
    final client = FixedClient(null);
    final engine = engineWith(client);

    Future<ReaderVerseAnalysis> analysisOf(String c, String v) async =>
        value(await engine.analysis(chapter(gitaId, c).verse(v)));

    tearDownAll(() => expect(client.calls, 0));

    test('its book: eighteen chapters in order, the stray "3" merged',
        () async {
      final book = value(await engine.bundledBook());
      expect(book.id, gitaId);
      expect(deva(book.title.sanskrit!), 'श्रीमद्भगवद्गीता');
      expect(
          book.parts.single.subParts.single.chapters.map((c) => c.chapter), [
        for (var i = 1; i <= 18; i++) '$i',
      ]);
    });

    test('3.9 is the verse of chapter "03", not the stray prose', () async {
      final verses = value(await engine.verses(chapter(gitaId, '3')));
      final nine = verses.singleWhere((v) => v.number == '9');
      expect(nine.label, '009');
      expect(nine.lines.length, 2);
      expect(deva(nine.lines.first), startsWith('यज्ञार्थात्'));
    });

    test('combined verses stand in their place', () async {
      final verses = value(await engine.verses(chapter(gitaId, '1')));
      expect(verses.map((v) => v.number).take(5),
          ['1', '2', '3', '004-006', '7']);
    });

    test('1.1 in anvaya order and in verse order', () async {
      final sentence = (await analysisOf('1', '1')).sentences.single;
      String join(List<ReaderWord> words) =>
          words.map((w) => deva(w.text)).join(' ');
      expect(join(sentence.words),
          'धर्म- क्षेत्रे कुरु- क्षेत्रे समवेताः युयुत्सवः मामकाः पाण्डवाः '
          'च एव किम् अकुर्वत सञ्जय');
      expect(join(sentence.verseOrder!),
          'सञ्जय धर्म- क्षेत्रे कुरु- क्षेत्रे समवेताः युयुत्सवः मामकाः '
          'पाण्डवाः च एव किम् अकुर्वत');

      final first = sentence.words.first;
      expect(first.wordClass, WordClass.compoundMember);
      expect(first.relations,
          const [ReaderRelation(code: 'T6', target: '1.2')]);
      expect(first.hindiMeaning, 'धर्मभूमि में');
      expect(sentence.words[1].wordClass, WordClass.noun);
      expect(sentence.words[1].hindiMeaning, isNull);
      expect(sentence.words[8].wordClass, WordClass.indeclinable);
      expect(sentence.words[11].wordClass, WordClass.verb);
      expect(sentence.words[11].headword!.wx, 'kq');
    });

    test('the label left inside 12.11 is not shown', () async {
      final verses = value(await engine.verses(chapter(gitaId, '12')));
      final line = deva(verses.singleWhere((v) => v.number == '11').lines.first);
      expect(line, startsWith('अथैत'));
    });

    test('ॐ and र्ऋ come back as published (Gītā 17.23, नैर्ऋत)', () async {
      final verses = value(await engine.verses(chapter(gitaId, '17')));
      final line = deva(verses.singleWhere((v) => v.number == '23').lines.first);
      expect(line, startsWith('ॐ तत्सदिति'));
      for (final text in ['नैर्ऋतघ्नमथ', 'नैर्ॠत', 'ॐ शान्तिः']) {
        expect(deva(sanskrit(text)), text);
      }
    });

    test('a verse the analysis does not have is found, with no sentences',
        () async {
      expect((await analysisOf('1', '999')).sentences, isEmpty);
    });

    test('every verse line goes to WX and back unchanged', () async {
      // Digits come back as Devanagari digits, and zero-width characters are
      // dropped.
      String normal(String s) => s
          .replaceAll(RegExp('[​‌‍]'), '')
          .replaceAllMapped(
              RegExp('[0-9]'), (m) => '०१२३४५६७८९'[int.parse(m[0]!)]);
      final rows = (jsonDecode(await bundled('slokas.json')) as List)
          .cast<Map<String, dynamic>>();
      var checked = 0;
      for (final row in rows) {
        for (final part in (row['sparts'] as List).cast<String>()) {
          for (var line in part.split('\n')) {
            line = line.trim().replaceFirst(RegExp(r'^spart1 : '), '');
            if (line.isEmpty) continue;
            expect(
                normal(deva(SanskritText.from(
                    line.replaceAll(RegExp('[​‌‍]'), ''),
                    Script.devanagari))),
                normal(line),
                reason: '${row['chaptno']}.${row['slokano']}');
            checked++;
          }
        }
      }
      expect(checked, greaterThan(1300));
      // And the engine's lines are those.
      for (var c = 1; c <= 18; c++) {
        for (final v in value(await engine.verses(chapter(gitaId, '$c')))) {
          expect(v.lines, isNotEmpty);
          for (final l in v.lines) {
            expect(deva(l), isNot(contains(RegExp('[a-zA-Z]'))),
                reason: '$c.${v.label}');
          }
        }
      }
    });
  });

  group('books from the server', () {
    late FixtureClient client;
    late EreaderEngine engine;

    setUp(() {
      client = FixtureClient();
      engine = engineWith(client);
    });

    test('the list leaves out the Gītā the app already has', () async {
      final books = value(await engine.serverBooks());
      expect(books.length, 10);
      expect(books.map((b) => b.id), isNot(contains(gitaId)));
      expect(books.first.title.published, '1000 Sentences');
      expect(books.first.title.sanskrit, isNull);
      expect(books.first.parts.single.title.isEmpty, isTrue);
    });

    test('1000 Sentences, sentence 1: a supplied word, no verse order',
        () async {
      final ref = chapter('1000-sentences', '1');
      expect(value(await engine.verses(ref)).single.number, '1');
      final sentence =
          value(await engine.analysis(ref.verse('1'))).sentences.single;
      expect(sentence.verseOrder, isNull);
      final supplied = sentence.words.first;
      expect(supplied.supplied, isTrue);
      expect(deva(supplied.text), '(त्वम्)');
      expect(supplied.versePosition, isNull);
      expect(sentence.words.skip(1).any((w) => w.supplied), isFalse);
    });

    test('a book with parts finds its files one folder down', () async {
      final ref = chapter('upanishad', '1');
      expect(value(await engine.verses(ref)).single.number, '2');
      await engine.analysis(ref.verse('2'));
      expect(client.calls, [
        'books.json',
        'उपनिषद्/ईशावास्योपनिषद्/slokas.json',
        'उपनिषद्/ईशावास्योपनिषद्/analysis.json',
      ]);
    });

    test('a verse with no analysis rows (Līlāvatī 2.9)', () async {
      final ref = chapter('lilavati', '2');
      expect(value(await engine.verses(ref)).single.number, '9');
      expect(value(await engine.analysis(ref.verse('9'))).sentences, isEmpty);
    });

    test('each file is read once', () async {
      final ref = chapter('1000-sentences', '1');
      await engine.verses(ref);
      await engine.verses(ref);
      await engine.serverBooks();
      expect(client.calls, ['books.json', '1000 Sentences/slokas.json']);
    });

    test('an unknown chapter or a missing file is not found', () async {
      expect(await engine.verses(chapter('no-such-book', '1')),
          isA<NotFound<List<ReaderVerse>>>());
      expect(await engine.verses(chapter('veda', '1')),
          isA<NotFound<List<ReaderVerse>>>());
    });
  });

  group('failures', () {
    test('no connection is Unreachable, and the next call tries again',
        () async {
      final client = FixedClient(null);
      final engine = engineWith(client);
      expect(await engine.serverBooks(), isA<Unreachable<List<ReaderBook>>>());
      client.answer = ClientResponse(
          200, File('test/fixtures/ereader/books.json').readAsStringSync());
      expect(await engine.serverBooks(), isA<Found<List<ReaderBook>>>());
      expect(client.calls, 2);
    });

    test('HTTP 500 and a page that is not JSON are server faults', () async {
      for (final response in const [
        ClientResponse(500, 'error'),
        ClientResponse(404, 'no book list'),
        ClientResponse(200, '<html></html>'),
      ]) {
        expect(await engineWith(FixedClient(response)).serverBooks(),
            isA<ServerFault<List<ReaderBook>>>(),
            reason: '${response.statusCode}');
      }
    });
  });

  group('HttpEreaderClient', () {
    test('encodes each segment of the path and returns any status', () async {
      late Uri asked;
      final client = HttpEreaderClient(client: MockClient((request) async {
        asked = request.url;
        return http.Response('gone', 404);
      }));
      final response = await client.get(['1000 Sentences', 'slokas.json']);
      expect(response.statusCode, 404);
      expect('$asked', '$ereaderBaseUrl/1000%20Sentences/slokas.json');
    });

    test('a connection error is UnreachableException', () {
      final client = HttpEreaderClient(
          client: MockClient((_) async => throw http.ClientException('no')));
      expect(client.get(['books.json']), throwsA(isA<UnreachableException>()));
    });
  });
}
