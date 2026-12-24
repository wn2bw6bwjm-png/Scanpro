import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:file_selector/file_selector.dart';
import 'package:cunning_document_scanner/cunning_document_scanner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/pdf_service.dart';
import '../../data/document_repository.dart';
import '../../l10n/app_localizations.dart';
import '../editor/pages.dart';

final repoProvider = Provider<DocumentRepository>(
  (_) => throw UnimplementedError(),
);
final docsProvider = FutureProvider((ref) => ref.watch(repoProvider).list());

String docName(File f) => f.uri.pathSegments.last.replaceAll('.pdf', '');

/// Runs a file action, reports failure, refreshes the lists.
Future<void> guard(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() action,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final error = AppLocalizations.of(context).error;
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    await action();
  } catch (e, s) {
    debugPrint('$e\n$s');
    messenger.showSnackBar(SnackBar(content: Text(error)));
  } finally {
    container.invalidate(docsProvider);
  }
}

Future<void> fromImages(DocumentRepository repo, List<String> paths) async {
  if (paths.isEmpty) return;
  final images = [for (final p in paths) await File(p).readAsBytes()];
  await repo.save(await buildPdf(images));
}

Future<void> scan(DocumentRepository repo) async =>
    fromImages(repo, await CunningDocumentScanner.getPictures() ?? []);

Future<void> importPhotos(DocumentRepository repo) async => fromImages(repo, [
  for (final x in await ImagePicker().pickMultiImage(imageQuality: 85)) x.path,
]);

Future<void> importPdf(DocumentRepository repo) async {
  for (final bytes in await pickPdfs()) {
    await repo.save(bytes);
  }
}

Future<void> mergePdfs(DocumentRepository repo) async {
  final pages = [for (final pdf in await pickPdfs()) ...await rasterize(pdf)];
  if (pages.isNotEmpty) await repo.save(await buildPdf(pages));
}

Future<void> importImageFiles(DocumentRepository repo) async {
  final files = await openFiles(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'Images',
        extensions: ['jpg', 'jpeg', 'png', 'webp', 'heic'],
        mimeTypes: ['image/jpeg', 'image/png', 'image/webp', 'image/heic'],
        uniformTypeIdentifiers: ['public.image'],
      ),
    ],
  );
  final images = <Uint8List>[];
  for (final f in files) {
    if (f.path.toLowerCase().endsWith('.heic')) {
      // Decoded by the OS: iOS, or Android 9 and newer.
      final jpeg = await FlutterImageCompress.compressWithFile(
        f.path,
        quality: 90,
      );
      if (jpeg == null) throw const FormatException('HEIC not supported');
      images.add(jpeg);
    } else {
      images.add(await f.readAsBytes());
    }
  }
  if (images.isNotEmpty) await repo.save(await buildPdf(images));
}
