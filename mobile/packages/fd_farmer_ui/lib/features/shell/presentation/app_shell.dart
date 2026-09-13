import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// Home · Gallery · Diagnose · Help · Khata (amendment-04 G1 reversed 2026-09-13: khata is
// every diagnosis, automatically; Me is gone, enrolment lives under Help). Diagnose is a
// raised centre that asks how to show the plant (row 7); it isn't a tab. The prototype's
// bar (`.bottomnav`), with 56dp targets (reconciliation C10).
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _Tab('tab-home', Icons.home_outlined, UiKeys.navHome, shell, 0),
                _Tab(
                  'tab-gallery',
                  Icons.photo_library_outlined,
                  UiKeys.navGallery,
                  shell,
                  1,
                ),
                const Expanded(child: _DiagnoseButton()),
                _Tab('tab-help', Icons.support_agent, UiKeys.navHelp, shell, 2),
                _Tab(
                  'tab-khata',
                  Icons.menu_book_outlined,
                  UiKeys.navKhata,
                  shell,
                  3,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DiagnoseButton extends StatelessWidget {
  const _DiagnoseButton();

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    final label = SpokenScope.of(context).line(UiKeys.navDiagnose).text;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: 64,
          child: FilledButton(
            key: const Key('tab-diagnose'),
            style: FilledButton.styleFrom(
              shape: const CircleBorder(),
              padding: EdgeInsets.zero,
              minimumSize: const Size.square(64),
            ),
            onPressed: () => context.push(Routes.start),
            child: Icon(Icons.photo_camera, size: 30, semanticLabel: label),
          ),
        ),
        const SizedBox(height: 4),
        SpokenText(
          UiKeys.navDiagnose,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: c.accentStrong),
        ),
      ],
    );
  }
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
    final c = FasolColors.of(context);
    final color = shell.currentIndex == branch ? c.accentStrong : c.inkSoft;
    return Expanded(
      child: InkWell(
        key: Key(id),
        borderRadius: BorderRadius.circular(FasolSize.buttonRadius),
        onTap: () => shell.goBranch(branch),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FasolSize.primaryTap),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 2),
              SpokenText(
                textKey,
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
