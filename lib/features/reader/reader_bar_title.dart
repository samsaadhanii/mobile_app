import 'package:flutter/material.dart';

/// A book's name over where the user is in it, in the top bar's own text
/// colour (the page's text styles are dark, and the bar is teal).
class ReaderBarTitle extends StatelessWidget {
  const ReaderBarTitle(this.title, this.subtitle, {super.key});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colour =
        theme.appBarTheme.foregroundColor ?? theme.colorScheme.onPrimary;
    Widget line(String text, TextStyle? style) => Text(text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style?.copyWith(color: colour));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        line(title, theme.textTheme.titleMedium),
        line(subtitle, theme.textTheme.bodySmall),
      ],
    );
  }
}
