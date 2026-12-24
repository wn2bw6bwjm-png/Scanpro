import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../l10n/app_localizations.dart';
import '../documents/providers.dart';

class ToolsScreen extends ConsumerWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final repo = ref.read(repoProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t.tools)),
      body: ListView(
        children: [
          for (final (icon, label, action) in [
            (Icons.merge, t.merge, mergePdfs),
            (Icons.photo_library, t.photos, importPhotos),
            (Icons.upload_file, t.importPdf, importPdf),
            (Icons.image, t.imageFiles, importImageFiles),
          ])
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              onTap: () => guard(context, ref, () => action(repo)),
            ),
          ListTile(
            leading: const Icon(Icons.edit_document),
            title: Text(t.edit),
            onTap: () => context.go('/documents'),
          ),
        ],
      ),
    );
  }
}
