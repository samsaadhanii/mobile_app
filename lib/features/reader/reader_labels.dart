/// The Reader's names and counts (`SCREENS.md` 8.1 to 8.3, 8.7).
library;

import '../../app/settings.dart';
import '../../domain/domain.dart';

/// The one book of sentences, by its published title: it has lessons and
/// sentences where the others have chapters and verses (SCREENS 8.7).
const sentencesTitle = '1000 Sentences';

/// The Gītā as published; its names are shown before the file has been read.
const gitaTitle = 'श्रीमद्भगवद्गीता';

/// English names of the books the app knows, by published title. A book the
/// server adds later has none and shows its own title.
const _englishNames = {
  sentencesTitle: sentencesTitle,
  gitaTitle: 'Bhagavad Gītā',
  'अष्टाङ्गहृदयम्': 'Aṣṭāṅgahṛdayam',
  'उपनिषद्': 'Upaniṣads',
  'चरकसंहिता': 'Carakasaṃhitā',
  'महाभारतम्': 'Mahābhārata',
  'रघुवंशम्': 'Raghuvaṃśa',
  'लीलावती': 'Līlāvatī',
  'वेद': 'Ṛgveda',
  // Two words, so that a narrow card breaks between them.
  'सङ्क्षेपरामायणम्': 'Saṅkṣepa Rāmāyaṇa',
  'सुन्दरकाण्डम्': 'Sundarakāṇḍa',
};

String? englishBookName(String published) => _englishNames[published];

/// A book's name for a top bar.
String bookName(String published) => englishBookName(published) ?? published;

/// A part or sub-part title in the user's display script.
String titleText(ReaderTitle title, Script script) =>
    title.sanskrit?.display(script) ?? title.published;

final _digits = RegExp(r'\d+');

/// A verse or chapter id without padding: "004-006" reads "4-6".
String numberText(String id) =>
    id.replaceAllMapped(_digits, (m) => int.parse(m[0]!).toString());

String _devanagariDigits(String s) =>
    s.replaceAllMapped(RegExp('[0-9]'), (m) => '०१२३४५६७८९'[int.parse(m[0]!)]);

/// A Sanskrit label given in IAST, with its number, in the display script.
String _sanskritNumber(String number, Script script) =>
    script == Script.devanagari ? _devanagariDigits(number) : number;

String _sanskrit(String iast, Script script) =>
    SanskritText.from(iast, Script.iast).display(script);

/// The part and sub-part titles a chapter is under, as published.
String sectionOf(ReaderBook book, ReaderChapterRef chapter) {
  final part = book.parts[chapter.part - 1];
  return [
    part.title.published,
    part.subParts[chapter.subPart - 1].title.published
  ].where((t) => t.isNotEmpty).join(' ');
}

/// The book whose chapters are the e-reader's groups of verses, with no name
/// of their own: they are called by the verses they hold.
const _groupsBookId = 'sanksheparamayanam';

bool isGroupsBook(ReaderChapterRef chapter) => chapter.bookId == _groupsBookId;

/// What the book calls its chapters: IAST and English. By book id, and for the
/// Upaniṣads by the one in hand.
(String, String) _division(ReaderChapterRef chapter, String section) =>
    switch (chapter.bookId) {
      '1000-sentences' => ('pāṭhaḥ', 'Lesson'),
      'raghuvamsham' || 'sundarakandam' => ('sargaḥ', 'Sarga'),
      'veda' => ('sūktam', 'Sūkta'),
      'upanishad' when section.startsWith('कठोपनिषद्') => ('vallī', 'Vallī'),
      'upanishad' when section.startsWith('केनोपनिषत्') => (
          'khaṇḍaḥ',
          'Khaṇḍa'
        ),
      _ => ('adhyāyaḥ', 'Chapter'),
    };

/// "Chapter 3" / "अध्यायः ३", or the book's own name for the division.
String chapterLabel(
  ReaderChapterRef chapter, {
  required String section,
  required LabelLanguage language,
  required Script display,
}) {
  final (iast, english) = _division(chapter, section);
  final number = numberText(chapter.chapter);
  return language == LabelLanguage.english
      ? '$english $number'
      : '${_sanskrit(iast, display)} ${_sanskritNumber(number, display)}';
}

/// "Verses 11–20" / "श्लोकाः ११–२०"; null when the verses carry no numbers.
String? verseRangeLabel(
  List<ReaderVerse> verses, {
  required LabelLanguage language,
  required Script display,
}) {
  final numbers = [for (final v in verses) ...v.covers]..sort();
  if (numbers.isEmpty) return null;
  final range = '${numbers.first}–${numbers.last}';
  return language == LabelLanguage.english
      ? 'Verses $range'
      : '${_sanskrit('ślokāḥ', display)} ${_sanskritNumber(range, display)}';
}

/// How many verses a chapter has: the different verse numbers its entries
/// cover, an entry without a number counting as one. A book of sentences
/// counts its entries.
int verseCount(List<ReaderVerse> verses, {required bool sentences}) {
  if (sentences) return verses.length;
  return {for (final v in verses) ...v.covers}.length +
      verses.where((v) => v.covers.isEmpty).length;
}

/// "2.47"; a book of sentences numbers through the whole book.
String verseReference(String bookTitle, String chapter, String verse) =>
    bookTitle == sentencesTitle
        ? numberText(verse)
        : '${numberText(chapter)}.${numberText(verse)}';

/// "43 verses" / "४३ श्लोकाः", or "50 sentences" / "५० वाक्यानि".
String countLabel(
  int count, {
  required bool sentences,
  required LabelLanguage language,
  required Script display,
}) {
  if (language == LabelLanguage.english) {
    final noun = sentences ? 'sentence' : 'verse';
    return '$count $noun${count == 1 ? '' : 's'}';
  }
  final (one, two, many) = sentences
      ? ('vākyam', 'vākye', 'vākyāni')
      : ('ślokaḥ', 'ślokau', 'ślokāḥ');
  final noun = switch (count) { 1 => one, 2 => two, _ => many };
  return '${_sanskritNumber('$count', display)} ${_sanskrit(noun, display)}';
}

/// "Continue: Gītā 2.47". A book of sentences numbers through the book; a
/// book with parts names the part, as its chapter numbers start again in each.
String continueLabel(ReadingPosition p, Script display) {
  if (p.bookTitle == sentencesTitle) {
    // No-break space: the number stays with the dot at large text sizes.
    return 'Continue: $sentencesTitle ·\u00A0${numberText(p.verse)}';
  }
  final name = p.bookTitle == gitaTitle ? 'Gītā' : bookName(p.bookTitle);
  final section = p.section.isEmpty
      ? ''
      : ', ${SanskritText.from(p.section, Script.devanagari).display(display)}';
  return 'Continue: $name$section '
      '${verseReference(p.bookTitle, p.chapter.chapter, p.verse)}';
}
