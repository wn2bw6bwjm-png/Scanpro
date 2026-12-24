import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../l10n/app_localizations.dart';

final prefsProvider = Provider<SharedPreferences>(
  (_) => throw UnimplementedError(),
);

typedef Settings = ({
  ThemeMode theme,
  String? language,
  Set<String> favorites,
  Map<String, String> folders,
});

class SettingsNotifier extends Notifier<Settings> {
  @override
  Settings build() {
    final p = ref.read(prefsProvider);
    return (
      theme: ThemeMode.values.byName(p.getString('theme') ?? 'system'),
      language: p.getString('language'),
      favorites: {...?p.getStringList('favorites')},
      folders: Map<String, String>.from(
        jsonDecode(p.getString('folders') ?? '{}') as Map,
      ),
    );
  }

  Future<void> _save(Future<bool> Function(SharedPreferences) write) async {
    await write(ref.read(prefsProvider));
    state = build();
  }

  Future<void> setTheme(ThemeMode mode) =>
      _save((p) => p.setString('theme', mode.name));

  Future<void> setLanguage(String code) => _save(
    (p) => code.isEmpty ? p.remove('language') : p.setString('language', code),
  );

  Future<void> setFolder(String name, String folder) {
    final next = {...state.folders};
    folder.isEmpty ? next.remove(name) : next[name] = folder;
    return _save((p) => p.setString('folders', jsonEncode(next)));
  }

  Future<void> setFavorite(String name, bool value) {
    final next = {...state.favorites};
    value ? next.add(name) : next.remove(name);
    return _save((p) => p.setStringList('favorites', next.toList()));
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, Settings>(
  SettingsNotifier.new,
);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final s = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: Text(t.settings)),
      body: ListView(
        children: [
          ListTile(
            title: Text(t.theme),
            trailing: DropdownButton<ThemeMode>(
              value: s.theme,
              items: [
                for (final (mode, label) in [
                  (ThemeMode.system, t.system),
                  (ThemeMode.light, t.light),
                  (ThemeMode.dark, t.dark),
                ])
                  DropdownMenuItem(value: mode, child: Text(label)),
              ],
              onChanged: (v) => notifier.setTheme(v!),
            ),
          ),
          ListTile(
            title: Text(t.language),
            trailing: DropdownButton<String>(
              value: s.language ?? '',
              items: [
                DropdownMenuItem(value: '', child: Text(t.system)),
                const DropdownMenuItem(value: 'ru', child: Text('Русский')),
                const DropdownMenuItem(value: 'en', child: Text('English')),
              ],
              onChanged: (v) => notifier.setLanguage(v!),
            ),
          ),
        ],
      ),
    );
  }
}
