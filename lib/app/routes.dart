import 'package:flutter/material.dart';

import '../domain/domain.dart';
import '../features/tools/coming_soon_page.dart';
import '../features/krt_forms/krt_forms_screen.dart';
import '../features/analyse_word/analyse_word_screen.dart';
import '../features/noun_forms/noun_forms_screen.dart';
import '../features/split/split_screen.dart';
import '../features/dictionary/dictionary_screen.dart';
import '../features/join_words/join_words_screen.dart';
import '../features/verb_forms/verb_forms_screen.dart';
import '../features/tools/tool_entries.dart';

/// Opens the screen for [entry], with [input] filled in for the task screens
/// (Analyse a word, Split and analyse, Noun forms, Verb forms, Kṛt forms, Join
/// words, Dictionary). Noun forms also takes the [gender] and Verb and Kṛt forms
/// the [prefix], and Verb forms the [prayoga], when the caller has them. Dhātupāṭha has no screen yet and
/// opens a placeholder (D5 forbids the web page).
void openTool(BuildContext context, ToolEntry entry, String input,
    {FeatureValue? gender, String? prefix, VerbPrayoga? prayoga}) {
  final Widget page = switch (entry.task) {
    Task.analyseWord => AnalyseWordScreen(
        initialInput: input,
        onOpenTool: (e, i, {gender, prefix, prayoga}) => openTool(context, e, i, gender: gender, prefix: prefix, prayoga: prayoga),
      ),
    Task.splitText => SplitScreen(
        initialInput: input,
        onOpenTool: (e, i, {gender, prefix, prayoga}) => openTool(context, e, i, gender: gender, prefix: prefix, prayoga: prayoga),
      ),
    Task.nounForms => NounFormsScreen(
        initialInput: input,
        initialGender: gender,
        onOpenTool: (e, i, {gender, prefix, prayoga}) => openTool(context, e, i, gender: gender, prefix: prefix, prayoga: prayoga),
      ),
    Task.verbForms => VerbFormsScreen(
        initialInput: input,
        initialPrefix: prefix,
        initialPrayoga: prayoga ?? VerbPrayoga.kartari,
        onOpenTool: (e, i, {gender, prefix, prayoga}) => openTool(context, e, i, gender: gender, prefix: prefix, prayoga: prayoga),
      ),
    Task.krtForms => KrtFormsScreen(
        initialInput: input,
        initialPrefix: prefix,
        onOpenTool: (e, i, {gender, prefix, prayoga}) =>
            openTool(context, e, i, gender: gender, prefix: prefix, prayoga: prayoga),
      ),
    Task.joinWords => JoinWordsScreen(
        initialInput: input,
        onOpenTool: (e, i, {gender, prefix, prayoga}) =>
            openTool(context, e, i, gender: gender, prefix: prefix, prayoga: prayoga),
      ),
    Task.dictionary => DictionaryScreen(initialInput: input),
    _ => ComingSoonPage(title: entry.nameEn),
  };
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}
