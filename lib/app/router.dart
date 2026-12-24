import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/documents/documents_screen.dart';
import '../features/home/home_screen.dart';
import '../features/settings/settings.dart';
import '../features/tools/tools_screen.dart';
import '../l10n/app_localizations.dart';

final routerProvider = Provider(
  (ref) => GoRouter(
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) {
          final t = AppLocalizations.of(context);
          return Scaffold(
            body: shell,
            bottomNavigationBar: NavigationBar(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: shell.goBranch,
              destinations: [
                for (final (icon, label) in [
                  (Icons.home_outlined, t.home),
                  (Icons.folder_outlined, t.documents),
                  (Icons.build_outlined, t.tools),
                  (Icons.settings_outlined, t.settings),
                ])
                  NavigationDestination(icon: Icon(icon), label: label),
              ],
            ),
          );
        },
        branches: [
          for (final (path, screen) in const [
            ('/', HomeScreen()),
            ('/documents', DocumentsScreen()),
            ('/tools', ToolsScreen()),
            ('/settings', SettingsScreen()),
          ])
            StatefulShellBranch(
              routes: [GoRoute(path: path, builder: (_, _) => screen)],
            ),
        ],
      ),
    ],
  ),
);
