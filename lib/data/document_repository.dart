import 'dart:io';
import 'dart:typed_data';

/// PDFs stored as files in one private folder.
class DocumentRepository {
  DocumentRepository(this.dir);
  final Directory dir;

  Future<List<File>> list() async {
    final files = await dir
        .list()
        .where((e) => e is File && e.path.endsWith('.pdf'))
        .cast<File>()
        .toList();
    return files..sort((a, b) => b.path.compareTo(a.path));
  }

  Future<File> save(Uint8List bytes) => File(
    '${dir.path}/Scan_${DateTime.now().microsecondsSinceEpoch}.pdf',
  ).writeAsBytes(bytes, flush: true);

  /// Never overwrites another document.
  Future<void> rename(File file, String name) async {
    final clean = name.replaceAll(RegExp(r'[/\\]'), '_').trim();
    final target = File('${dir.path}/$clean.pdf');
    if (clean.isEmpty || await target.exists()) {
      throw FileSystemException('Invalid name', target.path);
    }
    final text = textOf(file);
    await file.rename(target.path);
    if (await text.exists()) await text.rename(textOf(target).path);
  }

  /// Recognized text kept beside the PDF for content search.
  File textOf(File pdf) => File('${pdf.path}.txt');

  Future<void> delete(File file) async {
    if (await textOf(file).exists()) await textOf(file).delete();
    await file.delete();
  }
}
