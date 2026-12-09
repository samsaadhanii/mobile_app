import 'package:flutter/material.dart';

import '../features/home/home_page.dart';
import '../features/read/read_page.dart';
import '../features/settings/settings_page.dart';
import '../features/tools/tools_list_page.dart';
import 'routes.dart';

/// Home, Tools, Read, Settings in a Material 3 `NavigationBar`. The four pages are
/// kept alive together, so each tab is where the user left it. A tool opens
/// full screen over the shell and back returns to the tab (no custom back
/// handling).
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _read = 2;

  int _index = 0;

  /// The Read tab is built when first shown, so that the app asks the
  /// e-reader for its books only then.
  bool _readShown = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomePage(
              onOpen: (entry, input, {gender, prefix, prayoga}) =>
                  openTool(context, entry, input, gender: gender, prefix: prefix, prayoga: prayoga)),
          ToolsListPage(
              onOpen: (entry, input, {gender, prefix, prayoga}) =>
                  openTool(context, entry, input, gender: gender, prefix: prefix, prayoga: prayoga)),
          _readShown ? const ReadPage() : const SizedBox.shrink(),
          const SettingsPage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() {
          _index = i;
          _readShown = _readShown || i == _read;
        }),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home'),
          NavigationDestination(
              icon: Icon(Icons.build_outlined),
              selectedIcon: Icon(Icons.build),
              label: 'Tools'),
          NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'Read'),
          NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'Settings'),
        ],
      ),
    );
  }
}
