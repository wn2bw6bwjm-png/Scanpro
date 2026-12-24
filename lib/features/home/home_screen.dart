import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../l10n/app_localizations.dart';
import '../documents/documents_screen.dart';
import '../documents/providers.dart';
import '../scanner/camera_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final repo = ref.read(repoProvider);
    final recent = (ref.watch(docsProvider).value ?? []).take(5);
    return Scaffold(
      appBar: AppBar(title: const Text('ScanPro')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(96),
            ),
            onPressed: () => guard(context, ref, () => scan(repo)),
            icon: const Icon(Icons.document_scanner),
            label: Text(t.scan),
          ),
          OutlinedButton(
            onPressed: () => guard(context, ref, () async {
              final shots = await Navigator.of(context, rootNavigator: true)
                  .push<List<String>>(
                    MaterialPageRoute(builder: (_) => const CameraScreen()),
                  );
              await fromImages(repo, shots ?? []);
            }),
            child: Text(t.camera),
          ),
          OutlinedButton(
            onPressed: () => guard(context, ref, () => importPhotos(repo)),
            child: Text(t.photos),
          ),
          OutlinedButton(
            onPressed: () => guard(context, ref, () => importPdf(repo)),
            child: Text(t.importPdf),
          ),
          const SizedBox(height: 16),
          Text(t.recent, style: Theme.of(context).textTheme.titleMedium),
          if (recent.isEmpty) Text(t.empty),
          for (final f in recent) DocTile(f, key: ValueKey(f.path)),
        ],
      ),
    );
  }
}
