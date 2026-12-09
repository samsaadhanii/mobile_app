import 'package:flutter/material.dart';

import '../../domain/domain.dart';

/// The credit line of the Reader (`SCREENS.md` 8.4).
const readerCredit = 'From the Samsaadhanii e-reader';

class ReaderCreditLine extends StatelessWidget {
  const ReaderCreditLine({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(readerCredit,
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
    );
  }
}

/// The states of `SCREENS.md` section 4 for what is read from the e-reader.
/// A null [outcome] is the waiting state.
class ReaderStateView<T> extends StatelessWidget {
  const ReaderStateView({
    super.key,
    required this.outcome,
    required this.onRetry,
    required this.builder,
  });

  final Outcome<T>? outcome;
  final VoidCallback onRetry;
  final Widget Function(T value) builder;

  @override
  Widget build(BuildContext context) {
    final o = outcome;
    if (o == null) {
      return const Center(
        key: Key('state-waiting'),
        child: CircularProgressIndicator(),
      );
    }
    final (key, title, body) = switch (o) {
      Found<T>() => (null, '', null),
      NotFound<T>() => ('state-notFound', 'Nothing here yet.', null),
      Unreachable<T>() => (
          'state-unreachable',
          "Can't reach the e-reader.",
          'Check your connection.'
        ),
      _ => (
          'state-serverFault',
          "The e-reader sent an answer the app can't read.",
          null
        ),
    };
    if (o is Found<T>) return builder(o.value);
    return ReaderMessage(
        key: Key(key!), title: title, body: body, onRetry: onRetry);
  }
}

/// A message with Retry, scrollable so large text never overflows.
class ReaderMessage extends StatelessWidget {
  const ReaderMessage(
      {super.key, required this.title, this.body, required this.onRetry});

  final String title;
  final String? body;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          if (body != null) ...[const SizedBox(height: 8), Text(body!)],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child:
                OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ),
        ],
      ),
    );
  }
}
