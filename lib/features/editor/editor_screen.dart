import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/pdf_service.dart';
import '../../l10n/app_localizations.dart';
import '../documents/providers.dart';
import 'pages.dart';
import 'page_edit_screen.dart';

class PageItem {
  PageItem(this.bytes, [this.turns = 0]);
  Uint8List bytes;
  int turns;
  bool selected = false;
}

class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key, required this.file});
  final File file;
  @override
  ConsumerState<EditorScreen> createState() => _State();
}

class _State extends ConsumerState<EditorScreen> {
  final pages = <PageItem>[];
  bool busy = false;
  bool loaded = false;
  bool landscape = false;
  bool split = false;
  bool numbers = false;
  String watermark = '';
  int quality = 1;
  int mode = 0;
  bool shadows = false;
  double brightness = 1;
  double contrast = 1;
  PdfPageFormat format = PdfPageFormat.a4;

  @override
  void initState() {
    super.initState();
    run(() async {
      await addPdf(await widget.file.readAsBytes());
      loaded = true;
    });
  }

  Future<void> addPdf(Uint8List pdf) async =>
      pages.addAll((await rasterize(pdf)).map(PageItem.new));

  Future<void> run(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
    } catch (e, s) {
      debugPrint('$e\n$s');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).error)),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<List<Uint8List>> render() async {
    final chosen = pages.where((p) => p.selected).toList();
    final (width, jpeg) = [(900, 50), (1600, 75), (2400, 90)][quality];
    return [
      for (final p in chosen.isEmpty ? pages : chosen)
        await compute(processPage, (
          bytes: p.bytes,
          turns: p.turns,
          width: width,
          quality: jpeg,
          mode: mode,
          shadows: shadows,
          brightness: brightness,
          contrast: contrast,
        )),
    ];
  }

  Future<Uint8List> _build(List<Uint8List> images, PdfPageFormat size) async =>
      buildPdf(
        images,
        format: size,
        numbers: numbers,
        watermark: watermark.trim(),
        font: pw.Font.ttf(await rootBundle.load('assets/NotoSans-Regular.ttf')),
      );

  Future<void> _editPage(PageItem page) => run(() async {
    // Apply the pending rotation first so drawing matches what is seen.
    final upright = await compute(processPage, (
      bytes: page.bytes,
      turns: page.turns,
      width: 2400,
      quality: 95,
      mode: 0,
      shadows: false,
      brightness: 1.0,
      contrast: 1.0,
    ));
    if (!mounted) return;
    final result = await Navigator.push<Uint8List>(
      context,
      MaterialPageRoute(builder: (_) => PageEditScreen(bytes: upright)),
    );
    if (result != null) {
      page.bytes = result;
      page.turns = 0;
    }
  });

  Future<void> save() => run(() async {
    final repo = ref.read(repoProvider);
    final images = await render();
    final size = landscape ? format.landscape : format.portrait;
    for (final group
        in split
            ? [
                for (final i in images) [i],
              ]
            : [images]) {
      await repo.save(await _build(group, size));
    }
    if (mounted) Navigator.pop(context);
  });

  Future<void> preview() => run(() async {
    final size = landscape ? format.landscape : format.portrait;
    final pdf = await _build(await render(), size);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(AppLocalizations.of(context).preview)),
          body: PdfPreview(build: (_) => pdf, useActions: false),
        ),
      ),
    );
  });

  Future<void> shareImages() => run(() async {
    final images = await render();
    await SharePlus.instance.share(
      ShareParams(
        files: [
          for (final i in images) XFile.fromData(i, mimeType: 'image/jpeg'),
        ],
        fileNameOverrides: [
          for (var i = 0; i < images.length; i++) 'page_${i + 1}.jpg',
        ],
        sharePositionOrigin: const Rect.fromLTWH(0, 0, 1, 1),
      ),
    );
  });

  Widget options(AppLocalizations t) => ExpansionTile(
    title: Text(t.quality),
    children: [
      SegmentedButton<int>(
        segments: [
          for (final (i, label) in [t.color, t.gray, t.bw].indexed)
            ButtonSegment(value: i, label: Text(label)),
        ],
        selected: {mode},
        onSelectionChanged: (v) => setState(() => mode = v.first),
      ),
      SwitchListTile(
        title: Text(t.shadows),
        value: shadows,
        onChanged: (v) => setState(() => shadows = v),
      ),
      Text(t.brightness),
      Slider(
        min: 0.5,
        max: 1.5,
        value: brightness,
        onChanged: (v) => setState(() => brightness = v),
      ),
      Text(t.contrast),
      Slider(
        min: 0.5,
        max: 1.5,
        value: contrast,
        onChanged: (v) => setState(() => contrast = v),
      ),
      SegmentedButton<int>(
        segments: [
          for (final (i, label) in [t.low, t.medium, t.high].indexed)
            ButtonSegment(value: i, label: Text(label)),
        ],
        selected: {quality},
        onSelectionChanged: (v) => setState(() => quality = v.first),
      ),
      DropdownButton<PdfPageFormat>(
        value: format,
        items: const [
          DropdownMenuItem(value: PdfPageFormat.a4, child: Text('A4')),
          DropdownMenuItem(value: PdfPageFormat.a5, child: Text('A5')),
          DropdownMenuItem(value: PdfPageFormat.letter, child: Text('Letter')),
        ],
        onChanged: (v) => setState(() => format = v!),
      ),
      SwitchListTile(
        title: Text(t.landscape),
        value: landscape,
        onChanged: (v) => setState(() => landscape = v),
      ),
      SwitchListTile(
        title: Text(t.numbers),
        value: numbers,
        onChanged: (v) => setState(() => numbers = v),
      ),
      Padding(
        padding: const EdgeInsets.all(12),
        child: TextFormField(
          initialValue: watermark,
          decoration: InputDecoration(labelText: t.watermark),
          onChanged: (v) => watermark = v,
        ),
      ),
      SwitchListTile(
        title: Text(t.split),
        value: split,
        onChanged: (v) => setState(() => split = v),
      ),
    ],
  );

  Widget row(AppLocalizations t, int i) {
    final page = pages[i];
    return ListTile(
      key: ObjectKey(page),
      leading: InkWell(
        onTap: () => _editPage(page),
        child: SizedBox.square(
          dimension: 56,
          child: RotatedBox(
            quarterTurns: page.turns,
            child: Image.memory(page.bytes, cacheWidth: 160),
          ),
        ),
      ),
      title: Row(
        children: [
          Checkbox(
            value: page.selected,
            onChanged: (v) => setState(() => page.selected = v!),
          ),
          Text('${i + 1}'),
        ],
      ),
      trailing: Padding(
        padding: const EdgeInsetsDirectional.only(end: 32),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: t.rotate,
              icon: const Icon(Icons.rotate_right),
              onPressed: () => setState(() => page.turns++),
            ),
            IconButton(
              tooltip: t.duplicate,
              icon: const Icon(Icons.copy),
              onPressed: () => setState(
                () => pages.insert(i + 1, PageItem(page.bytes, page.turns)),
              ),
            ),
            IconButton(
              tooltip: t.delete,
              icon: const Icon(Icons.delete_outline),
              onPressed: pages.length == 1
                  ? null
                  : () => setState(() => pages.removeAt(i)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final ready = !busy && loaded;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.edit),
        actions: [
          IconButton(
            tooltip: t.addPdf,
            icon: const Icon(Icons.note_add),
            onPressed: ready
                ? () => run(() async {
                    for (final pdf in await pickPdfs()) {
                      await addPdf(pdf);
                    }
                  })
                : null,
          ),
          IconButton(
            tooltip: t.addPhotos,
            icon: const Icon(Icons.add_photo_alternate),
            onPressed: ready
                ? () => run(() async {
                    for (final x in await ImagePicker().pickMultiImage(
                      imageQuality: 90,
                    )) {
                      pages.add(PageItem(await x.readAsBytes()));
                    }
                  })
                : null,
          ),
          IconButton(
            tooltip: t.shareImages,
            icon: const Icon(Icons.image),
            onPressed: ready ? shareImages : null,
          ),
          IconButton(
            tooltip: t.save,
            icon: const Icon(Icons.save),
            onPressed: ready ? save : null,
          ),
        ],
      ),
      body: Column(
        children: [
          if (busy) const LinearProgressIndicator(),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.4,
            ),
            child: SingleChildScrollView(child: options(t)),
          ),
          TextButton.icon(
            onPressed: ready ? preview : null,
            icon: const Icon(Icons.visibility),
            label: Text(t.preview),
          ),
          Text(t.selectedOnly),
          Text(t.tapPage),
          Expanded(
            child: AbsorbPointer(
              absorbing: busy,
              child: ReorderableListView.builder(
                itemCount: pages.length,
                itemBuilder: (_, i) => row(t, i),
                onReorder: (from, to) => setState(
                  () => pages.insert(
                    to > from ? to - 1 : to,
                    pages.removeAt(from),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
