import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import '../../l10n/app_localizations.dart';
import '../editor/editor_screen.dart';
import '../ocr/ocr_screen.dart';
import '../settings/settings.dart';
import 'providers.dart';
import 'thumbnail.dart';

class DocTile extends ConsumerWidget {
  const DocTile(this.file, {super.key});
  final File file;

  Future<void> _push(BuildContext context, Widget screen) => Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  Future<void> _action(
    BuildContext context,
    WidgetRef ref,
    String action,
  ) async {
    final t = AppLocalizations.of(context);
    final repo = ref.read(repoProvider);
    final settings = ref.read(settingsProvider.notifier);
    final old = docName(file);
    final favorite = ref.read(settingsProvider).favorites.contains(old);
    if (action == 'star') {
      await settings.setFavorite(old, !favorite);
    } else if (action == 'ocr') {
      final container = ProviderScope.containerOf(context, listen: false);
      await _push(context, OcrScreen(file: file));
      container.invalidate(docsProvider);
    } else if (action == 'edit') {
      final container = ProviderScope.containerOf(context, listen: false);
      await _push(context, EditorScreen(file: file));
      container.invalidate(docsProvider);
    } else if (action == 'folder') {
      var value = ref.read(settingsProvider).folders[old] ?? '';
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(t.folder),
          content: TextFormField(
            initialValue: value,
            onChanged: (v) => value = v,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(t.save),
            ),
          ],
        ),
      );
      if (ok == true) await settings.setFolder(old, value.trim());
    } else if (action == 'delete') {
      await guard(context, ref, () async {
        await repo.delete(file);
        await settings.setFavorite(old, false);
        await settings.setFolder(old, '');
      });
    } else {
      var value = old;
      final name = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(t.rename),
          content: TextFormField(
            initialValue: value,
            onChanged: (v) => value = v,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text(t.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, value.trim()),
              child: Text(t.save),
            ),
          ],
        ),
      );
      if (name == null || name == old || !context.mounted) return;
      final folder = ref.read(settingsProvider).folders[old] ?? '';
      await guard(context, ref, () async {
        await repo.rename(file, name);
        await settings.setFolder(old, '');
        await settings.setFolder(
          name.replaceAll(RegExp(r'[/\\]'), '_'),
          folder,
        );
        if (favorite) {
          await settings.setFavorite(old, false);
          await settings.setFavorite(
            name.replaceAll(RegExp(r'[/\\]'), '_'),
            true,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final name = docName(file);
    final favorite = ref.watch(settingsProvider).favorites.contains(name);
    final stat = file.statSync();
    final date = MaterialLocalizations.of(
      context,
    ).formatShortDate(stat.modified);
    final info = ref.watch(pdfInfoProvider((file.path, stat.modified))).value;
    return Card(
      child: ListTile(
        title: Text(favorite ? '★ $name' : name),
        subtitle: Text(
          [
            date,
            '${(stat.size / 1024).ceil()} KB',
            if (info != null) t.pages(info.pages),
          ].join(' · '),
        ),
        leading: Thumbnail(info?.first),
        onTap: () => _push(
          context,
          Scaffold(
            appBar: AppBar(title: Text(name)),
            body: PdfPreview(
              build: (_) => file.readAsBytes(),
              canChangePageFormat: false,
              canChangeOrientation: false,
              canDebug: false,
              pdfFileName: '$name.pdf',
            ),
          ),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (a) => _action(context, ref, a),
          itemBuilder: (_) => [
            PopupMenuItem(value: 'star', child: Text(t.favorites)),
            PopupMenuItem(value: 'ocr', child: Text(t.ocr)),
            PopupMenuItem(value: 'edit', child: Text(t.edit)),
            PopupMenuItem(value: 'folder', child: Text(t.folder)),
            PopupMenuItem(value: 'rename', child: Text(t.rename)),
            PopupMenuItem(value: 'delete', child: Text(t.delete)),
          ],
        ),
      ),
    );
  }
}

class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen({super.key});
  @override
  ConsumerState<DocumentsScreen> createState() => _State();
}

class _State extends ConsumerState<DocumentsScreen> {
  String query = '';
  int sort = 0;
  bool onlyFavorites = false;
  String? folder;

  String _content(File f) {
    final text = ref.read(repoProvider).textOf(f);
    return text.existsSync() ? text.readAsStringSync().toLowerCase() : '';
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final favorites = ref.watch(settingsProvider).favorites;
    final folders = ref.watch(settingsProvider).folders;
    final names = folders.values.toSet();
    if (!names.contains(folder)) folder = null;
    final all = ref.watch(docsProvider).value ?? [];
    final files =
        all
            .where(
              (f) =>
                  (docName(f).toLowerCase().contains(query) ||
                      _content(f).contains(query)) &&
                  (!onlyFavorites || favorites.contains(docName(f))) &&
                  (folder == null || folders[docName(f)] == folder),
            )
            .toList()
          ..sort(
            (a, b) => switch (sort) {
              1 => docName(a).compareTo(docName(b)),
              2 => b.lengthSync().compareTo(a.lengthSync()),
              _ => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
            },
          );
    return Scaffold(
      appBar: AppBar(
        title: Text(t.documents),
        actions: [
          PopupMenuButton<int>(
            icon: const Icon(Icons.sort),
            initialValue: sort,
            onSelected: (v) => setState(() => sort = v),
            itemBuilder: (_) => [
              for (final (i, label) in [t.byDate, t.byName, t.bySize].indexed)
                PopupMenuItem(value: i, child: Text(label)),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          SearchBar(
            hintText: t.search,
            onChanged: (v) => setState(() => query = v.toLowerCase()),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilterChip(
              label: Text(t.favorites),
              selected: onlyFavorites,
              onSelected: (v) => setState(() => onlyFavorites = v),
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final n in names)
                ChoiceChip(
                  label: Text(n),
                  selected: folder == n,
                  onSelected: (v) => setState(() => folder = v ? n : null),
                ),
            ],
          ),
          if (files.isEmpty) Center(child: Text(t.empty)),
          for (final f in files) DocTile(f, key: ValueKey(f.path)),
        ],
      ),
    );
  }
}
