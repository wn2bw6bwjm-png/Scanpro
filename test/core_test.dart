import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:scanpro/core/pdf_service.dart';
import 'package:scanpro/data/document_repository.dart';
import 'package:scanpro/features/editor/pages.dart';

final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAIAAAAmkwkpAAAAD0lEQVR4nGP4jwQYiOMAANuQL9FuRbCyAAAAAElFTkSuQmCC',
);

void main() {
  test('builds a PDF', () async {
    final pdf = await buildPdf([png, png]);
    expect(ascii.decode(pdf.sublist(0, 5)), '%PDF-');
  });
  test('rejects empty input', () {
    expect(() => buildPdf([]), throwsArgumentError);
  });
  test('saves, renames without overwriting, deletes', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final repo = DocumentRepository(dir);
    final a = await repo.save(png);
    await repo.rename(a, 'one');
    final b = await repo.save(png);
    await expectLater(
      repo.rename(b, 'one'),
      throwsA(isA<FileSystemException>()),
    );
    await repo.delete(b);
    expect(await repo.list(), hasLength(1));
  });
  test('builds a searchable PDF with Cyrillic text', () async {
    final font = pw.Font.ttf(
      File('assets/NotoSans-Regular.ttf').readAsBytesSync().buffer.asByteData(),
    );
    final pdf = await buildSearchablePdf([png], ['Привет world'], font);
    expect(ascii.decode(pdf.sublist(0, 5)), '%PDF-');
  });
  test('moves recognized text with its document', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final repo = DocumentRepository(dir);
    final a = await repo.save(png);
    await repo.textOf(a).writeAsString('hello');
    await repo.rename(a, 'two');
    final moved = (await repo.list()).single;
    expect(await repo.textOf(moved).readAsString(), 'hello');
    await repo.delete(moved);
    expect(dir.listSync(), isEmpty);
  });
  test('processes a page to JPEG', () {
    final out = processPage((
      bytes: png,
      turns: 1,
      width: 100,
      quality: 80,
      mode: 1,
      shadows: true,
      brightness: 1.1,
      contrast: 1.1,
    ));
    expect(out.sublist(0, 2), [0xFF, 0xD8]);
  });
  test('merged input produces one page per image', () async {
    final pdf = await buildPdf([png, png, png]);
    final pages = RegExp(
      r'/Type\s*/Page(?![a-z])',
    ).allMatches(latin1.decode(pdf));
    expect(pages, hasLength(3));
  });
  test('reads word boxes from hOCR', () {
    final words = parseHocr(
      "<span class='ocrx_word' title='bbox 1 2 30 40; x_wconf 9'>A&amp;B</span>",
    );
    expect(words.single.text, 'A&B');
    expect(words.single.x1, 30);
  });
  test('adds a Cyrillic watermark and page numbers', () async {
    final data = File('assets/NotoSans-Regular.ttf').readAsBytesSync();
    final pdf = await buildPdf(
      [png],
      watermark: 'Копия',
      numbers: true,
      font: pw.Font.ttf(data.buffer.asByteData()),
    );
    expect(ascii.decode(pdf.sublist(0, 5)), '%PDF-');
  });
}
