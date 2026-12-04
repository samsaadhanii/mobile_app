import 'package:flutter/material.dart';

/// The three pages of the introduction (`SCREENS.md` 1.1).
const _pages = <({IconData icon, String title, String text})>[
  (
    icon: Icons.edit_note,
    title: 'Type or paste Sanskrit',
    text: 'Start on Home. Type a word or a sentence in any script, and the '
        'app suggests what to do with it: analyse it, split it, look it up or '
        'show its forms. Every tool is also in the Tools tab, and books to '
        'read are in the Read tab.',
  ),
  (
    icon: Icons.alt_route,
    title: 'Two engines',
    text: 'Some tools can be answered by two independent programs, '
        'Samsaadhanii and the Sanskrit Heritage Platform. Where both can '
        'answer, a switch above the result chooses one. Settings sets which '
        'one comes first.',
  ),
  (
    icon: Icons.compare_arrows,
    title: 'Compare their answers',
    text: 'Under a result, Compare puts the two answers side by side and '
        'marks where they differ. When they agree you can be more confident; '
        'when they differ, it is worth a closer look.',
  ),
];

/// The first-launch introduction: swipeable pages with Skip in the top bar and
/// Next, then Start, at the bottom. Back goes to the previous page; on the
/// first page it does what Back does on this route.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key, required this.onDone});

  /// Called when the user leaves with Skip or Start, and only then.
  final VoidCallback onDone;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Next and Back change the page at once: the introduction has no animation
  // of its own, only the user's swipe.
  void _show(int page) => _controller.jumpToPage(page);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final last = _page == _pages.length - 1;
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _show(_page - 1);
      },
      child: Scaffold(
        appBar: AppBar(
          actions: [
            TextButton(
              key: const Key('intro-skip'),
              style: TextButton.styleFrom(
                  foregroundColor: theme.appBarTheme.foregroundColor),
              onPressed: widget.onDone,
              child: const Text('Skip'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageView(
                  controller: _controller,
                  onPageChanged: (p) => setState(() => _page = p),
                  children: [
                    for (final p in _pages)
                      _IntroPage(icon: p.icon, title: p.title, text: p.text),
                  ],
                ),
              ),
              _Dots(count: _pages.length, current: _page),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('intro-next'),
                    onPressed: last ? widget.onDone : () => _show(_page + 1),
                    child: Text(last ? 'Start' : 'Next'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One page: centred, and scrolling when the text is too large to fit.
class _IntroPage extends StatelessWidget {
  const _IntroPage(
      {required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 96, color: theme.colorScheme.primary),
                const SizedBox(height: 24),
                Semantics(
                  header: true,
                  child: Text(title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall),
                ),
                const SizedBox(height: 16),
                Text(text,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Page ${current + 1} of $count',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            Container(
              key: Key(i == current ? 'intro-dot-on' : 'intro-dot-$i'),
              width: 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i == current ? colors.primary : colors.outlineVariant,
              ),
            ),
        ],
      ),
    );
  }
}
