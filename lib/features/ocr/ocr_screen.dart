import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:flutter_tesseract_ocr/flutter_tesseract_ocr.dart';
import '../../core/pdf_service.dart';
import '../../l10n/app_localizations.dart';
import '../documents/providers.dart';
import '../editor/pages.dart';

class OcrScreen extends ConsumerStatefulWidget {
  const OcrScreen({super.key, required this.file});
  final File file;
  @override
  ConsumerState<OcrScreen> createState() => _State();
}

class _State extends ConsumerState<OcrScreen> {
  List<Uint8List> images = [];
  final texts = <String>[];
  final words = <List<Word>>[];
  bool busy = true;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _recognize();
  }

  Future<void> _recognize() async {
    final repo = ref.read(repoProvider);
    Directory? temp;
    try {
      images = await rasterize(await widget.file.readAsBytes());
      temp = await (await getTemporaryDirectory()).createTemp('ocr');
      for (var i = 0; i < images.length && mounted; i++) {
        final page = await File('${temp.path}/$i.png').writeAsBytes(images[i]);
        texts.add(
          await FlutterTesseractOcr.extractText(page.path, language: 'rus+eng'),
        );
        // Word boxes are requested on Android only.
        if (Platform.isAndroid) {
          words.add(
            parseHocr(
              await FlutterTesseractOcr.extractHocr(
                page.path,
                language: 'rus+eng',
              ),
            ),
          );
        }
      }
      if (mounted) {
        await repo.textOf(widget.file).writeAsString(texts.join('\n\n'));
      }
    } catch (e, s) {
      debugPrint('$e\n$s');
      failed = true;
    } finally {
      await temp?.delete(recursive: true);
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _saveSearchable() async {
    setState(() => busy = true);
    await guard(context, ref, () async {
      final repo = ref.read(repoProvider);
      final font = pw.Font.ttf(
        await rootBundle.load('assets/NotoSans-Regular.ttf'),
      );
      final file = await repo.save(
        await buildSearchablePdf(images, texts, font, words),
      );
      await repo.textOf(file).writeAsString(texts.join('\n\n'));
    });
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = texts.join('\n\n').trim();
    final ready = !busy && !failed;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.ocr),
        actions: [
          IconButton(
            tooltip: t.copy,
            icon: const Icon(Icons.copy),
            onPressed: ready && text.isNotEmpty
                ? () => Clipboard.setData(ClipboardData(text: text))
                : null,
          ),
          IconButton(
            tooltip: t.searchable,
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: ready && text.isNotEmpty ? _saveSearchable : null,
          ),
        ],
      ),
      body: busy
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: SelectableText(
                failed
                    ? t.error
                    : text.isEmpty
                    ? t.noText
                    : text,
              ),
            ),
    );
  }
}
