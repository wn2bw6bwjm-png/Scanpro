import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

typedef PdfInfo = ({Uint8List? first, int pages});

/// Keyed by modification time so a changed file is read again.
final pdfInfoProvider = FutureProvider.autoDispose
    .family<PdfInfo, (String, DateTime)>((ref, key) async {
      Uint8List? first;
      var pages = 0;
      final bytes = await File(key.$1).readAsBytes();
      await for (final page in Printing.raster(bytes, dpi: 24)) {
        first ??= await page.toPng();
        pages++;
      }
      ref.keepAlive();
      return (first: first, pages: pages);
    });

class Thumbnail extends StatelessWidget {
  const Thumbnail(this.bytes, {super.key});
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 44,
    height: 56,
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: bytes == null
          ? const Icon(Icons.picture_as_pdf)
          : ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.memory(bytes!, fit: BoxFit.cover),
            ),
    ),
  );
}
