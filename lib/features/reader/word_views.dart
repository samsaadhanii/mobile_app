/// The words of a verse as chips and rows (`SCREENS.md` 8.4).
library;

import 'package:flutter/material.dart';

import '../../app/engine_identity.dart' show readableOn;
import '../../app/settings.dart';
import '../../app/word_class_colours.dart';
import '../../domain/domain.dart';
import '../analyse_word/feature_labels.dart';
import '../analyse_word/feature_tag.dart';

/// The word without the brackets of a supplied word or the hyphen of a
/// compound member.
SanskritText bareWord(ReaderWord word) =>
    SanskritText(word.text.wx.replaceAll(RegExp(r'[()\-]'), ''));

bool isCompoundMember(ReaderWord word) =>
    word.text.wx.endsWith('-') || word.text.wx.endsWith('-)');

/// The grey of supplied words and dyotaka relations: lighter than the text,
/// still 4.5 to 1.
Color readerGrey(ColorScheme scheme) => readableOn(
    Colors.grey,
    scheme.surfaceContainerLow,
    scheme.brightness == Brightness.light ? Colors.black : Colors.white);

/// The mapped features in the app's fixed order, for the rows and the sheet's
/// tags. The pada and gaṇa of a root are on the sheet's root line, so rows show
/// grammar only; unmapped values are in the word sheet.
List<Feature> shownFeatures(ReaderWord word) => orderedFeatures(Analysis(
      lemma: word.headword ?? word.text,
      wordClass: word.wordClass,
      features: [
        for (final f in word.features)
          if (f.kind != FeatureKind.unknown &&
              f.kind != FeatureKind.pada &&
              f.kind != FeatureKind.gana)
            f,
      ],
    ));

/// "कर्ता → अकुर्वत" for each relation of [word] in [sentence].
class RelationLines extends StatelessWidget {
  const RelationLines(
      {super.key,
      required this.word,
      required this.sentence,
      required this.script});

  final ReaderWord word;
  final ReaderSentence sentence;
  final Script script;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String line(ReaderRelation r) {
      final name = r.name?.display(script) ?? r.code!;
      final target = r.target == null
          ? null
          : sentence.words
              .where((w) => w.anvayaPosition == r.target)
              .firstOrNull;
      return target == null ? name : '$name → ${target.text.display(script)}';
    }

    // A dyotaka only marks another relation, so it is drawn greyed.
    bool dyotaka(ReaderRelation r) =>
        r.name?.display(Script.devanagari).contains('द्यो') ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final r in word.relations)
          Text(line(r),
              style: theme.textTheme.bodyLarge?.copyWith(
                  color: dyotaka(r)
                      ? readerGrey(theme.colorScheme)
                      : theme.colorScheme.onSurface)),
      ],
    );
  }
}

class FeatureTags extends StatelessWidget {
  const FeatureTags(this.features, {super.key, required this.settings});

  final List<Feature> features;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final f in features)
            FeatureTag(
              featureLabel(f,
                  language: settings.labelLanguage,
                  display: settings.displayScript.script),
              sanskrit: featureIsSanskrit(f, language: settings.labelLanguage),
            ),
        ],
      );
}

/// A word in the order of the sentence: outlined and pill-shaped, so it can be
/// tapped, with the colour of its class.
class WordChip extends StatelessWidget {
  const WordChip(
      {super.key,
      required this.word,
      required this.script,
      required this.onTap});

  final ReaderWord word;
  final Script script;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mark = wordClassColour(word.wordClass, scheme);
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        foregroundColor: word.supplied ? readerGrey(scheme) : scheme.onSurface,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mark != null) ...[
            Container(
              key: const Key('class-mark'),
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: mark, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
              child: Text(word.text.display(script),
                  style: const TextStyle(fontSize: 18))),
        ],
      ),
    );
  }
}

/// A word with its tags, relations and Hindi meaning.
class WordRow extends StatelessWidget {
  const WordRow(
      {super.key,
      required this.word,
      required this.sentence,
      required this.settings,
      required this.onTap});

  final ReaderWord word;
  final ReaderSentence sentence;
  final AppSettings settings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final script = settings.displayScript.script;
    final mark = wordClassColour(word.wordClass, theme.colorScheme);
    final features = shownFeatures(word);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          decoration: mark == null
              ? null
              : BoxDecoration(
                  border: Border(left: BorderSide(color: mark, width: 4))),
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(word.text.display(script),
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: word.supplied
                          ? readerGrey(theme.colorScheme)
                          : theme.colorScheme.onSurface)),
              if (features.isNotEmpty) ...[
                const SizedBox(height: 6),
                FeatureTags(features, settings: settings),
              ],
              if (word.relations.isNotEmpty) ...[
                const SizedBox(height: 6),
                RelationLines(word: word, sentence: sentence, script: script),
              ],
              // Hindi, so in Devanagari whatever the script setting.
              if (word.hindiMeaning != null) ...[
                const SizedBox(height: 6),
                Text(word.hindiMeaning!,
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
