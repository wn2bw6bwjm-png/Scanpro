import 'dart:math';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// One page per image, fitted without cropping.
Future<Uint8List> buildPdf(
  List<Uint8List> images, {
  PdfPageFormat format = PdfPageFormat.a4,
  bool numbers = false,
  String watermark = '',
  pw.Font? font,
}) {
  if (images.isEmpty) throw ArgumentError('No images');
  final doc = pw.Document();
  for (final bytes in images) {
    final image = pw.MemoryImage(bytes);
    doc.addPage(
      pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.zero,
        build: (context) => pw.Stack(
          fit: pw.StackFit.expand,
          children: [
            pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
            if (watermark.isNotEmpty)
              pw.Center(
                child: pw.Transform.rotate(
                  angle: 0.6,
                  child: pw.Opacity(
                    opacity: 0.25,
                    child: pw.Text(
                      watermark,
                      style: pw.TextStyle(font: font, fontSize: 48),
                    ),
                  ),
                ),
              ),
            if (numbers)
              pw.Positioned(
                bottom: 12,
                right: 16,
                child: pw.Text(
                  '${context.pageNumber}',
                  style: pw.TextStyle(font: font, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }
  return doc.save();
}

typedef Word = ({String text, double x0, double y0, double x1, double y1});

/// Reads word boxes from Tesseract hOCR output.
List<Word> parseHocr(String hocr) => [
  for (final m in RegExp(
    r"""class=.ocrx_word.[^>]*?bbox (\d+) (\d+) (\d+) (\d+)[^>]*>(.*?)</span>""",
    dotAll: true,
  ).allMatches(hocr))
    (
      text: m[5]!
          .replaceAll(RegExp(r'<[^>]+>'), '')
          .replaceAll('&lt;', '<')
          .replaceAll('&gt;', '>')
          .replaceAll('&quot;', '"')
          .replaceAll('&#39;', "'")
          .replaceAll('&amp;', '&'),
      x0: double.parse(m[1]!),
      y0: double.parse(m[2]!),
      x1: double.parse(m[3]!),
      y1: double.parse(m[4]!),
    ),
];

/// Page images with invisible text: per word when boxes are known.
Future<Uint8List> buildSearchablePdf(
  List<Uint8List> images,
  List<String> texts,
  pw.Font font, [
  List<List<Word>> words = const [],
]) {
  final doc = pw.Document();
  for (var i = 0; i < images.length; i++) {
    final image = pw.MemoryImage(images[i]);
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Stack(
          fit: pw.StackFit.expand,
          children: [
            pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
            if (i < words.length && words[i].isNotEmpty)
              ..._placed(image, words[i], font)
            else if (texts[i].trim().isNotEmpty)
              pw.FittedBox(child: _hidden(texts[i], font)),
          ],
        ),
      ),
    );
  }
  return doc.save();
}

pw.Widget _hidden(String text, pw.Font font) => pw.Text(
  text,
  style: pw.TextStyle(
    font: font,
    renderingMode: PdfTextRenderingMode.invisible,
  ),
);

/// Maps image pixels to the contain-fitted image on the A4 page.
List<pw.Widget> _placed(
  pw.ImageProvider image,
  List<Word> words,
  pw.Font font,
) {
  const page = PdfPageFormat.a4;
  final w = image.width!.toDouble();
  final h = image.height!.toDouble();
  final k = min(page.width / w, page.height / h);
  final dx = (page.width - w * k) / 2;
  final dy = (page.height - h * k) / 2;
  return [
    for (final word in words)
      if (word.text.trim().isNotEmpty)
        pw.Positioned(
          left: dx + word.x0 * k,
          top: dy + word.y0 * k,
          child: pw.SizedBox(
            width: (word.x1 - word.x0) * k,
            height: (word.y1 - word.y0) * k,
            child: pw.FittedBox(
              fit: pw.BoxFit.fill,
              child: _hidden(word.text, font),
            ),
          ),
        ),
  ];
}
