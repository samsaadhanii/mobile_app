/// The Reader's books, verses and word analysis (ARCHITECTURE.md D8). All
/// Sanskrit is in WX (D4); Hindi, English and codes stay as published.
library;

import 'list_equality.dart';
import 'sanskrit_text.dart';
import 'word_analysis.dart';

/// A book, part or sub-part title.
class ReaderTitle {
  /// As published; empty when the book has no named part.
  final String published;

  /// The title in WX; null when it is not written in Devanagari
  /// ("1000 Sentences"), and then [published] is what to show.
  final SanskritText? sanskrit;

  const ReaderTitle(this.published, [this.sanskrit]);

  bool get isEmpty => published.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is ReaderTitle &&
      other.published == published &&
      other.sanskrit == sanskrit;

  @override
  int get hashCode => Object.hash(published, sanskrit);

  @override
  String toString() => 'ReaderTitle($published)';
}

class ReaderBook {
  /// ASCII id made from the published title, e.g. `shrimadbhagavadgita`.
  final String id;
  final ReaderTitle title;
  final List<ReaderPart> parts;

  const ReaderBook(
      {required this.id, required this.title, required this.parts});

  @override
  bool operator ==(Object other) =>
      other is ReaderBook &&
      other.id == id &&
      other.title == title &&
      listEq(other.parts, parts);

  @override
  int get hashCode => Object.hash(id, title, listHash(parts));

  @override
  String toString() => 'ReaderBook($id)';
}

class ReaderPart {
  final ReaderTitle title;
  final List<ReaderSubPart> subParts;

  const ReaderPart(this.title, this.subParts);

  @override
  bool operator ==(Object other) =>
      other is ReaderPart &&
      other.title == title &&
      listEq(other.subParts, subParts);

  @override
  int get hashCode => Object.hash(title, listHash(subParts));
}

class ReaderSubPart {
  final ReaderTitle title;

  /// In reading order.
  final List<ReaderChapterRef> chapters;

  const ReaderSubPart(this.title, this.chapters);

  @override
  bool operator ==(Object other) =>
      other is ReaderSubPart &&
      other.title == title &&
      listEq(other.chapters, chapters);

  @override
  int get hashCode => Object.hash(title, listHash(chapters));
}

/// Identifies a chapter: book id, 1-based part and sub-part, chapter id.
class ReaderChapterRef {
  final String bookId;
  final int part;
  final int subPart;

  /// The chapter id without padding ("3", not "03"); not always a number.
  final String chapter;

  const ReaderChapterRef({
    required this.bookId,
    required this.part,
    required this.subPart,
    required this.chapter,
  });

  ReaderVerseRef verse(String number) => ReaderVerseRef(this, number);

  @override
  bool operator ==(Object other) =>
      other is ReaderChapterRef &&
      other.bookId == bookId &&
      other.part == part &&
      other.subPart == subPart &&
      other.chapter == chapter;

  @override
  int get hashCode => Object.hash(bookId, part, subPart, chapter);

  @override
  String toString() => '$bookId/$part-$subPart-$chapter';
}

class ReaderVerseRef {
  final ReaderChapterRef chapter;

  /// As [ReaderVerse.number].
  final String number;

  const ReaderVerseRef(this.chapter, this.number);

  @override
  bool operator ==(Object other) =>
      other is ReaderVerseRef &&
      other.chapter == chapter &&
      other.number == number;

  @override
  int get hashCode => Object.hash(chapter, number);

  @override
  String toString() => '$chapter/$number';
}

class ReaderVerse {
  /// Without padding ("1"); combined or divided verses keep their id as it
  /// is ("004-006", "030_1").
  final String number;

  /// The number as published, e.g. "001".
  final String label;
  final List<SanskritText> lines;

  /// The verse numbers this entry covers: 4, 5 and 6 for "004-006". Empty
  /// when its id holds none.
  final List<int> covers;

  const ReaderVerse(
      {required this.number,
      required this.label,
      required this.lines,
      this.covers = const []});

  @override
  bool operator ==(Object other) =>
      other is ReaderVerse &&
      other.number == number &&
      other.label == label &&
      listEq(other.lines, lines) &&
      listEq(other.covers, covers);

  @override
  int get hashCode =>
      Object.hash(number, label, listHash(lines), listHash(covers));

  @override
  String toString() => 'ReaderVerse($label)';
}

/// One relation of a word to another word of its sentence.
class ReaderRelation {
  /// The relation's Sanskrit name; null when it is a code.
  final SanskritText? name;

  /// A name written in Latin letters (compound types such as `T6`, `Bs6`).
  final String? code;

  /// The anvaya position of the word it points to; null when none is given.
  final String? target;

  const ReaderRelation({this.name, this.code, this.target});

  @override
  bool operator ==(Object other) =>
      other is ReaderRelation &&
      other.name == name &&
      other.code == code &&
      other.target == target;

  @override
  int get hashCode => Object.hash(name, code, target);

  @override
  String toString() => 'ReaderRelation(${name?.wx ?? code}, $target)';
}

/// What is published about the root in the dhātupāṭha.
class ReaderDhatu {
  /// The root with its markers (`asaz`, `dukqF`).
  final SanskritText? form;
  final SanskritText? gana;

  /// Parasmaipadī, ātmanepadī or ubhayapadī.
  final SanskritText? pada;

  const ReaderDhatu({this.form, this.gana, this.pada});

  @override
  bool operator ==(Object other) =>
      other is ReaderDhatu &&
      other.form == form &&
      other.gana == gana &&
      other.pada == pada;

  @override
  int get hashCode => Object.hash(form, gana, pada);

  @override
  String toString() =>
      'ReaderDhatu(${form?.wx}, ${gana?.wx}, ${pada?.wx})';
}

class ReaderWord {
  /// Position in prose (anvaya) order, e.g. "3.1"; null when not given.
  final String? anvayaPosition;

  /// Position in the verse (pada-ccheda order); null when not given.
  final String? versePosition;

  /// The word; a compound member ends in `-`, a supplied word keeps its
  /// brackets.
  final SanskritText text;

  /// Not in the text itself: supplied by the e-reader, written in brackets.
  final bool supplied;

  /// The dictionary form, without its homonym number; null when not given.
  final SanskritText? headword;
  final int? homonym;

  /// The word to look up in a dictionary: the headword, or the root alone
  /// where the headword is a prefixed or derived root.
  final SanskritText? dictionaryForm;

  /// The root of a verb or participle, without prefix or sanādi suffix; null
  /// when the tags do not say.
  final SanskritText? root;

  /// The root's prefixes as the app's prefix key (`sam_Af`); null for none.
  final String? prefix;

  /// Causative, desiderative, intensive or denominative: the plain root's
  /// forms are not this word's.
  final bool derived;
  final ReaderDhatu? dhatu;
  final WordClass wordClass;
  final List<Feature> features;
  final List<ReaderRelation> relations;

  /// In Hindi, as published; null when none.
  final String? hindiMeaning;

  const ReaderWord({
    this.anvayaPosition,
    this.versePosition,
    required this.text,
    this.supplied = false,
    this.headword,
    this.homonym,
    this.dictionaryForm,
    this.root,
    this.prefix,
    this.derived = false,
    this.dhatu,
    required this.wordClass,
    this.features = const [],
    this.relations = const [],
    this.hindiMeaning,
  });

  @override
  bool operator ==(Object other) =>
      other is ReaderWord &&
      other.anvayaPosition == anvayaPosition &&
      other.versePosition == versePosition &&
      other.text == text &&
      other.supplied == supplied &&
      other.headword == headword &&
      other.homonym == homonym &&
      other.dictionaryForm == dictionaryForm &&
      other.root == root &&
      other.prefix == prefix &&
      other.derived == derived &&
      other.dhatu == dhatu &&
      other.wordClass == wordClass &&
      listEq(other.features, features) &&
      listEq(other.relations, relations) &&
      other.hindiMeaning == hindiMeaning;

  @override
  int get hashCode => Object.hash(
      anvayaPosition,
      versePosition,
      text,
      supplied,
      headword,
      homonym,
      dictionaryForm,
      root,
      prefix,
      derived,
      dhatu,
      wordClass,
      listHash(features),
      listHash(relations),
      hindiMeaning);

  @override
  String toString() => 'ReaderWord(${text.wx}, $anvayaPosition)';
}

class ReaderSentence {
  final String number;

  /// In anvaya order.
  final List<ReaderWord> words;

  /// In verse order; null when any word has no verse position, so there is no
  /// pada-ccheda to offer (SCREENS 8.7).
  final List<ReaderWord>? verseOrder;

  const ReaderSentence(
      {required this.number, required this.words, this.verseOrder});

  @override
  bool operator ==(Object other) =>
      other is ReaderSentence &&
      other.number == number &&
      listEq(other.words, words) &&
      listEq(other.verseOrder, verseOrder);

  @override
  int get hashCode =>
      Object.hash(number, listHash(words), listHash(verseOrder));
}

class ReaderVerseAnalysis {
  /// Empty when the verse has no word analysis.
  final List<ReaderSentence> sentences;

  const ReaderVerseAnalysis(this.sentences);

  @override
  bool operator ==(Object other) =>
      other is ReaderVerseAnalysis && listEq(other.sentences, sentences);

  @override
  int get hashCode => listHash(sentences);
}
