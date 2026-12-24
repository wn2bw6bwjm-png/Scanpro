import 'dart:math';
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'package:image/image.dart' as img;
import 'package:printing/printing.dart';

Future<List<Uint8List>> pickPdfs() async {
  final files = await openFiles(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'PDF',
        extensions: ['pdf'],
        mimeTypes: ['application/pdf'],
        uniformTypeIdentifiers: ['com.adobe.pdf'],
      ),
    ],
  );
  return [for (final f in files) await f.readAsBytes()];
}

Future<List<Uint8List>> rasterize(Uint8List pdf) async => [
  await for (final page in Printing.raster(pdf, dpi: 200)) await page.toPng(),
];

/// Rotates, downsizes and re-encodes one page as JPEG.
Uint8List processPage(
  ({
    Uint8List bytes,
    int turns,
    int width,
    int quality,
    int mode,
    bool shadows,
    double brightness,
    double contrast,
  })
  a,
) {
  var image = img.decodeImage(a.bytes);
  if (image == null) throw const FormatException('Bad image');
  image = img.bakeOrientation(image);
  if (a.turns % 4 != 0) image = img.copyRotate(image, angle: a.turns * 90);
  if (image.width > a.width) image = img.copyResize(image, width: a.width);
  if (a.shadows) _flatten(image);
  if (a.brightness != 1 || a.contrast != 1) {
    image = img.adjustColor(
      image,
      brightness: a.brightness,
      contrast: a.contrast,
    );
  }
  if (a.mode == 1) image = img.grayscale(image);
  if (a.mode == 2) image = img.luminanceThreshold(image);
  return img.encodeJpg(image, quality: a.quality);
}

/// Evens out lighting by dividing by a blurred copy of the page.
void _flatten(img.Image image) {
  final light = img.gaussianBlur(img.copyResize(image, width: 64), radius: 6);
  for (final p in image) {
    final bg = light.getPixel(
      p.x * light.width ~/ image.width,
      p.y * light.height ~/ image.height,
    );
    final k = 1 / max(bg.luminanceNormalized, 0.35);
    p
      ..r = min(255, p.r * k)
      ..g = min(255, p.g * k)
      ..b = min(255, p.b * k);
  }
}
