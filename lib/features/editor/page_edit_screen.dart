import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';

enum Tool { pen, marker, text, crop }

/// A stroke (points) or a label (text at the first point).
class Mark {
  Mark(this.points, this.color, this.size, [this.text]);
  final List<Offset> points;
  final Color color;
  final double size;
  final String? text;
}

void paintPage(Canvas canvas, ui.Image image, List<Mark> marks) {
  canvas.drawImage(image, Offset.zero, Paint());
  for (final m in marks) {
    if (m.text != null) {
      TextPainter(
          text: TextSpan(
            text: m.text,
            style: TextStyle(color: m.color, fontSize: m.size),
          ),
          textDirection: TextDirection.ltr,
        )
        ..layout(maxWidth: image.width - m.points.first.dx)
        ..paint(canvas, m.points.first)
        ..dispose();
      continue;
    }
    final path = Path()..moveTo(m.points.first.dx, m.points.first.dy);
    for (final p in m.points) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = m.color
        ..strokeWidth = m.size
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }
}

class _Painter extends CustomPainter {
  _Painter(this.image, this.marks, this.crop);
  final ui.Image image;
  final List<Mark> marks;
  final Rect? crop;

  @override
  void paint(Canvas canvas, Size size) {
    paintPage(canvas, image, marks);
    if (crop != null) {
      canvas.drawRect(
        crop!,
        Paint()
          ..color = Colors.blue
          ..style = PaintingStyle.stroke
          ..strokeWidth = image.width / 150,
      );
    }
  }

  @override
  bool shouldRepaint(_Painter old) => true;
}

/// Returns the edited page as PNG bytes.
class PageEditScreen extends StatefulWidget {
  const PageEditScreen({super.key, required this.bytes});
  final Uint8List bytes;
  @override
  State<PageEditScreen> createState() => _State();
}

class _State extends State<PageEditScreen> {
  ui.Image? image;
  final marks = <Mark>[];
  Rect? crop;
  Offset? anchor;
  Tool tool = Tool.pen;
  Color color = Colors.blue;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final codec = await ui.instantiateImageCodec(widget.bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    if (mounted) setState(() => image = frame.image);
  }

  Offset _clamp(Offset p) => Offset(
    p.dx.clamp(0, image!.width.toDouble()),
    p.dy.clamp(0, image!.height.toDouble()),
  );

  void _start(Offset p) => setState(() {
    final w = image!.width.toDouble();
    if (tool == Tool.crop) {
      anchor = _clamp(p);
      crop = null;
    } else if (tool == Tool.marker) {
      marks.add(Mark([p], color.withValues(alpha: 0.35), w / 30));
    } else if (tool == Tool.pen) {
      marks.add(Mark([p], color, w / 200));
    }
  });

  void _move(Offset p) => setState(() {
    if (tool == Tool.crop) {
      crop = Rect.fromPoints(anchor!, _clamp(p));
    } else if (tool != Tool.text) {
      marks.last.points.add(p);
    }
  });

  Future<void> _addText(Offset p) async {
    var value = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: TextField(autofocus: true, onChanged: (v) => value = v),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(AppLocalizations.of(c).save),
          ),
        ],
      ),
    );
    if (ok == true && value.isNotEmpty && mounted) {
      setState(() => marks.add(Mark([p], color, image!.width / 25, value)));
    }
  }

  Future<void> _done() async {
    setState(() => saving = true);
    final source = image!;
    final full = Rect.fromLTWH(
      0,
      0,
      source.width.toDouble(),
      source.height.toDouble(),
    );
    // A tap or a sliver is not a crop.
    final area = crop != null && crop!.width > 20 && crop!.height > 20
        ? crop!
        : full;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..translate(-area.left, -area.top);
    paintPage(canvas, source, marks);
    final picture = recorder.endRecording();
    final result = await picture.toImage(
      area.width.round(),
      area.height.round(),
    );
    final data = await result.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    result.dispose();
    if (mounted) Navigator.pop(context, data!.buffer.asUint8List());
  }

  @override
  void dispose() {
    image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final img = image;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.markup),
        actions: [
          IconButton(
            tooltip: t.undo,
            icon: const Icon(Icons.undo),
            onPressed: () => setState(() {
              if (crop != null) {
                crop = null;
              } else if (marks.isNotEmpty) {
                marks.removeLast();
              }
            }),
          ),
          IconButton(
            tooltip: t.save,
            icon: const Icon(Icons.check),
            onPressed: img == null || saving ? null : _done,
          ),
        ],
      ),
      body: img == null
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: FittedBox(
                child: GestureDetector(
                  onPanStart: (d) => _start(d.localPosition),
                  onPanUpdate: (d) => _move(d.localPosition),
                  onTapUp: tool == Tool.text
                      ? (d) => _addText(d.localPosition)
                      : null,
                  child: CustomPaint(
                    size: Size(img.width.toDouble(), img.height.toDouble()),
                    painter: _Painter(img, marks, crop),
                  ),
                ),
              ),
            ),
      bottomNavigationBar: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 12,
              children: [
                for (final c in [
                  Colors.blue,
                  Colors.black,
                  Colors.red,
                  Colors.green,
                  Colors.yellow,
                ])
                  IconButton(
                    icon: Icon(
                      c == color ? Icons.check_circle : Icons.circle,
                      color: c,
                    ),
                    onPressed: () => setState(() => color = c),
                  ),
              ],
            ),
            SegmentedButton<Tool>(
              showSelectedIcon: false,
              segments: [
                for (final (value, icon, label) in [
                  (Tool.pen, Icons.draw, t.pen),
                  (Tool.marker, Icons.highlight, t.marker),
                  (Tool.text, Icons.title, t.textTool),
                  (Tool.crop, Icons.crop, t.crop),
                ])
                  ButtonSegment(value: value, icon: Icon(icon), tooltip: label),
              ],
              selected: {tool},
              onSelectionChanged: (v) => setState(() => tool = v.first),
            ),
          ],
        ),
      ),
    );
  }
}
