import 'package:flutter/material.dart';

import '../../app/engine_identity.dart';
import '../../domain/domain.dart';
import '../tools/tool_entries.dart';

const _title = 'About the two engines';

/// The names of the tools [engine] answers, in the Tools order. Read from the
/// Tools entries and so from `engineSupport`, never typed out.
List<String> toolsAnsweredBy(EngineId engine) => [
      for (final e in toolEntries)
        if (e.engines.contains(engine)) e.nameEn,
    ];

/// Opens About the two engines (`SCREENS.md` 1.2) as a bottom sheet.
Future<void> showEnginesSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      // The engines' colours are chosen to be readable on `surface`.
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => const EnginesSheet(),
    );

/// The ⓘ action that opens the sheet, in the top bar of a task screen with an
/// engine switch and of Compare.
class EnginesInfoButton extends StatelessWidget {
  const EnginesInfoButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        key: const Key('engines-info'),
        icon: const Icon(Icons.info_outline),
        tooltip: _title,
        onPressed: () => showEnginesSheet(context),
      );
}

class EnginesSheet extends StatelessWidget {
  const EnginesSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    Widget heading(String text, [Color? colour]) => Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 4),
          child: Semantics(
            header: true,
            child: Text(text,
                style: theme.textTheme.titleMedium?.copyWith(color: colour)),
          ),
        );
    Widget paragraph(String text) =>
        Text(text, style: theme.textTheme.bodyLarge);
    Widget answers(EngineId id) =>
        paragraph('Answers: ${toolsAnsweredBy(id).join(', ')}.');

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(_title, style: theme.textTheme.titleLarge),
          ),
          const SizedBox(height: 8),
          paragraph('The app brings together two Sanskrit engines, built by '
              'two research teams. They are independent programs, so the same '
              'word can get different answers.'),
          heading('Samsaadhanii', samsaadhaniiColor(scheme)),
          answers(EngineId.samsaadhanii),
          heading('Sanskrit Heritage Platform', heritageColor(scheme)),
          answers(EngineId.heritage),
          // The app's own description until the Heritage team words it
          // (HERITAGE-QUESTIONS.md Q25).
          paragraph('Its frequency data gives the Most frequent mark.'),
          heading('Which to use'),
          paragraph("Either. The switch above a result shows the other "
              "engine's answer. Settings → Preferred engine sets which comes "
              'first.'),
          heading('Compare'),
          paragraph('Under a result, Compare shows both answers side by side. '
              'It says Both engines agree, or The engines differ and marks '
              'the differences.'),
          const SizedBox(height: 16),
          paragraph('More about each team: Settings → About.'),
        ],
      ),
    );
  }
}
