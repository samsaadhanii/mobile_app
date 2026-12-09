import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/routes.dart';
import '../../app/settings.dart';
import '../../domain/domain.dart';
import '../../shared/data/dhatu_choice.dart';
import '../../shared/data/word_lists.dart';
import '../../shared/field_labels.dart';
import '../analyse_word/feature_labels.dart';
import '../analyse_word/feature_tag.dart';
import '../task_frame/input_parsing.dart';
import '../tools/tool_entries.dart';
import 'word_views.dart';

/// One word's details, and the ways from it into the app's own tools
/// (`SCREENS.md` 8.4).
void showWordSheet(
    BuildContext context, ReaderWord word, ReaderSentence sentence) {
  final settings = context.read<AppSettings>();
  final prefixes = context.read<PrefixList>();
  final dhatus = context.read<DhatuList>();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheet) => _WordSheet(
      word: word,
      sentence: sentence,
      settings: settings,
      actions: [
        for (final a in wordActions(word, settings, prefixes, dhatus))
          FilledButton.tonal(
            onPressed: () {
              Navigator.of(sheet).pop();
              openTool(context, entryFor(a.task), a.input,
                  gender: a.gender, prefix: a.prefix, prayoga: a.prayoga);
            },
            child: Text(a.label),
          ),
      ],
    ),
  );
}

typedef WordAction = ({
  String label,
  Task task,
  String input,
  FeatureValue? gender,
  String? prefix,
  VerbPrayoga? prayoga,
});

/// The dhātu of the list that a word's root is, told by its published gaṇa
/// (and homonym number): कृ of करोति is not the कृ of class 1, which the bare
/// root would open. Null when the tags give nothing to choose by.
String? dhatuKeyOf(ReaderWord word, DhatuList dhatus) => dhatuKeyFor(dhatus,
    root: word.root, features: word.features, homonym: word.homonym);

/// What a word can be opened in, and with what.
List<WordAction> wordActions(ReaderWord word, AppSettings settings,
    PrefixList prefixes, DhatuList dhatus) {
  WordAction action(String label, Task task, String input,
          {FeatureValue? gender, String? prefix, VerbPrayoga? prayoga}) =>
      (
        label: label,
        task: task,
        input: input,
        gender: gender,
        prefix: prefix,
        prayoga: prayoga,
      );
  // Devanagari is the one script the tools never misread.
  String devanagari(SanskritText t) => t.display(Script.devanagari);

  final member = isCompoundMember(word);
  final bare = bareWord(word);
  // The word in the display script, unless the tool would read it as another
  // word (plain letters in IAST are taken for the input script).
  var typed = bare.display(settings.displayScript.script);
  if (parseSanskrit(typed, settings) != bare) typed = devanagari(bare);

  // A compound member often has no analysis of its own: it is looked up as it
  // stands.
  final compound = compoundParts(word) != null;
  final headword = compound ? null : word.dictionaryForm ?? (member ? bare : null);

  WordAction? forms() {
    if (member || compound) return null;
    switch (word.wordClass) {
      case WordClass.noun:
        final gender = word.features
            .where((f) =>
                f.kind == FeatureKind.gender && f.value != FeatureValue.unknown)
            .firstOrNull;
        return word.headword == null
            ? null
            : action('All forms', Task.nounForms, devanagari(word.headword!),
                gender: gender?.value);
      case WordClass.verb || WordClass.participle:
        // Never the plain root's forms for a derived root (a causative verb
        // opens in the ṇijanta voice), or for a prefix the app does not have.
        final root = word.root;
        final prefix =
            word.prefix == null ? null : prefixes.keyFor(word.prefix!);
        final isVerb = word.wordClass == WordClass.verb;
        final voice = verbVoiceFor(word.features);
        if (root == null ||
            (word.derived &&
                !(isVerb &&
                    voice.offered &&
                    voice.prayoga != VerbPrayoga.kartari)) ||
            (word.prefix != null && prefix == null)) {
          return null;
        }
        return action(
            'All forms',
            isVerb ? Task.verbForms : Task.krtForms,
            // The exact dhātu where it can be told, else the root as Analyse
            // a word passes it.
            dhatuKeyOf(word, dhatus) ?? devanagari(root),
            prefix: prefix,
            prayoga: isVerb ? voice.prayoga : null);
      case WordClass.indeclinable ||
            WordClass.compoundMember ||
            WordClass.other:
        return null;
    }
  }

  final all = forms();
  return [
    if (!member) action('Analyse', Task.analyseWord, typed),
    if (headword != null)
      action('Dictionary', Task.dictionary, devanagari(headword)),
    if (all != null) all,
  ];
}

/// The root's own line: the dhātupāṭha form where the tags have one, else the
/// root itself, then the gaṇa and the pada. Empty when the tags give none.
String _rootLine(ReaderWord word, Script script) {
  SanskritText? published(FeatureKind kind) => word.features
      .where((f) => f.kind == kind && f.value.iast.isNotEmpty)
      .map((f) => SanskritText.from(f.value.iast, Script.iast))
      .firstOrNull;
  final dhatu = word.dhatu;
  final parts = dhatu != null
      ? [dhatu.form ?? word.root, dhatu.gana, dhatu.pada]
      : [
          published(FeatureKind.gana) == null &&
                  published(FeatureKind.pada) == null
              ? null
              : word.root,
          published(FeatureKind.gana),
          published(FeatureKind.pada),
        ];
  return parts.nonNulls.map((t) => t.display(script)).join(' · ');
}

/// The parts of a compound headword (`इन्द्रिय_अर्थ`), which neither the
/// dictionary nor the generator knows as a whole; null for any other word.
List<SanskritText>? compoundParts(ReaderWord word) {
  final headword = word.headword;
  if (headword == null ||
      word.root != null ||
      (word.wordClass != WordClass.noun && word.wordClass != WordClass.other)) {
    return null;
  }
  final parts = [
    for (final p in headword.wx.split('_'))
      if (p.replaceAll(RegExp(r'\d+$'), '').isNotEmpty)
        SanskritText(p.replaceAll(RegExp(r'\d+$'), '')),
  ];
  return headword.wx.contains('_') && parts.length > 1 ? parts : null;
}

class _WordSheet extends StatelessWidget {
  const _WordSheet(
      {required this.word,
      required this.sentence,
      required this.settings,
      required this.actions});

  final ReaderWord word;
  final ReaderSentence sentence;
  final AppSettings settings;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final script = settings.displayScript.script;
    final features = shownFeatures(word);
    final rootLine = _rootLine(word, script);
    final others = [
      for (final f in word.features)
        if (f.kind == FeatureKind.unknown) f.original,
    ];
    final headword = word.headword;

    Widget gap(Widget child) =>
        Padding(padding: const EdgeInsets.only(top: 8), child: child);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(word.text.display(script),
              style:
                  const TextStyle(fontSize: 26, fontWeight: FontWeight.w600)),
          if (word.supplied)
            gap(Text('Not in the sentence; supplied by the e-reader.',
                style: theme.textTheme.bodyMedium)),
          if (headword != null && headword != bareWord(word))
            gap(Text.rich(TextSpan(children: [
              TextSpan(
                  text: headword.display(script),
                  style: const TextStyle(fontSize: 20)),
              if (word.homonym != null)
                TextSpan(
                    text: ' ${word.homonym}', style: theme.textTheme.bodySmall),
            ]))),
          if (compoundParts(word) case final parts?)
            gap(Text(
                'A compound of ${_joinParts([
                  for (final p in parts) p.display(script),
                ])}',
                key: const Key('compound-line'),
                style: theme.textTheme.bodyLarge)),
          gap(Text(
              wordClassLabel(word.wordClass,
                  language: settings.labelLanguage, display: script),
              style:
                  TextStyle(fontSize: 16, color: theme.colorScheme.primary))),
          if (features.isNotEmpty)
            gap(FeatureTags(features, settings: settings)),
          if (word.relations.isNotEmpty)
            gap(RelationLines(word: word, sentence: sentence, script: script)),
          if (word.hindiMeaning != null)
            gap(Text(word.hindiMeaning!, style: theme.textTheme.bodyLarge)),
          if (rootLine.isNotEmpty)
            gap(Text(
                '${toolFieldLabel(ToolField.dhatu, language: settings.labelLanguage, display: script)} '
                '$rootLine',
                key: const Key('dhatu-line'),
                style: theme.textTheme.bodyLarge)),
          if (others.isNotEmpty) ...[
            gap(Text('Other tags', style: theme.textTheme.titleSmall)),
            gap(Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final o in others) FeatureTag(o, sanskrit: true),
              ],
            )),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ],
      ),
    );
  }
}

/// "a and b", "a, b and c".
String _joinParts(List<String> parts) => parts.length < 2
    ? parts.join()
    : '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
