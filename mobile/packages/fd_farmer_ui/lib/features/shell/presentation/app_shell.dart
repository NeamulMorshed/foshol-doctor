import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// Home · Khata · Diagnose · Help · Me (PRD §21). Diagnose is oversized, in the centre,
// and opens the camera directly (flows §5.1); it is not a tab.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: shell,
    bottomNavigationBar: SafeArea(
      child: Row(
        children: [
          _Tab('tab-home', Icons.home_outlined, UiKeys.navHome, shell, 0),
          _Tab(
            'tab-khata',
            Icons.menu_book_outlined,
            UiKeys.navKhata,
            shell,
            1,
          ),
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: FilledButton(
                key: const Key('tab-diagnose'),
                style: const ButtonStyle(
                  minimumSize: WidgetStatePropertyAll(Size.fromHeight(72)),
                ),
                onPressed: () => context.push(Routes.capture),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.photo_camera, size: 32),
                    SpokenText(UiKeys.navDiagnose),
                  ],
                ),
              ),
            ),
          ),
          _Tab('tab-help', Icons.support_agent, UiKeys.navHelp, shell, 2),
          _Tab('tab-me', Icons.person_outline, UiKeys.navMe, shell, 3),
        ],
      ),
    ),
  );
}

class _Tab extends StatelessWidget {
  const _Tab(this.id, this.icon, this.textKey, this.shell, this.branch);

  final String id;
  final IconData icon;
  final String textKey;
  final StatefulNavigationShell shell;
  final int branch;

  @override
  Widget build(BuildContext context) {
    final selected = shell.currentIndex == branch;
    final color = selected ? Theme.of(context).colorScheme.primary : null;
    return Expanded(
      child: InkWell(
        key: Key(id),
        onTap: () => shell.goBranch(branch),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color),
              SpokenText(textKey, style: TextStyle(color: color, fontSize: 14)),
            ],
          ),
        ),
      ),
    );
  }
}
