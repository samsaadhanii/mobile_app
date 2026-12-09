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
  'सङ्क्षेपरामायणम्': 'Saṅkṣeparāmāyaṇa',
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

String _devanagariDigits(String s) => s.replaceAllMapped(
    RegExp('[0-9]'), (m) => '०१२३४५६७८९'[int.parse(m[0]!)]);

/// A Sanskrit label given in IAST, with its number, in the display script.
String _sanskritNumber(String number, Script script) =>
    script == Script.devanagari ? _devanagariDigits(number) : number;

String _sanskrit(String iast, Script script) =>
    SanskritText.from(iast, Script.iast).display(script);

/// "Chapter 3" / "अध्यायः ३", or "Lesson 3" / "पाठः ३".
String chapterLabel(
  String chapter, {
  required bool sentences,
  required LabelLanguage language,
  required Script display,
}) {
  if (language == LabelLanguage.english) {
    return '${sentences ? 'Lesson' : 'Chapter'} ${numberText(chapter)}';
  }
  return '${_sanskrit(sentences ? 'pāṭhaḥ' : 'adhyāyaḥ', display)} '
      '${_sanskritNumber(numberText(chapter), display)}';
}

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
    return 'Continue: $sentencesTitle · ${numberText(p.verse)}';
  }
  final name = p.bookTitle == gitaTitle ? 'Gītā' : bookName(p.bookTitle);
  final section = p.section.isEmpty
      ? ''
      : ', ${SanskritText.from(p.section, Script.devanagari).display(display)}';
  return 'Continue: $name$section ${numberText(p.chapter.chapter)}.'
      '${numberText(p.verse)}';
}
