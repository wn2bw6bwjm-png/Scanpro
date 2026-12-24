import 'dart:io';
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import '../../l10n/app_localizations.dart';

const _frame = 0.85;

/// Keeps the part of the photo that was inside the on-screen frame.
Uint8List cropToFrame(Uint8List bytes) {
  final photo = img.bakeOrientation(img.decodeImage(bytes)!);
  final w = (photo.width * _frame).round();
  final h = (photo.height * _frame).round();
  return img.encodeJpg(
    img.copyCrop(
      photo,
      x: (photo.width - w) ~/ 2,
      y: (photo.height - h) ~/ 2,
      width: w,
      height: h,
    ),
    quality: 90,
  );
}

/// Heuristic: a bright sheet in the middle of a darker background.
bool looksLikeSheet(Uint8List luma, int rowStride, int width, int height) {
  double mean(List<(double, double)> points) =>
      points
          .map(
            (p) =>
                luma[(p.$2 * (height - 1)).round() * rowStride +
                    (p.$1 * (width - 1)).round()],
          )
          .reduce((a, b) => a + b) /
      points.length;
  final center = mean([
    for (final x in [0.35, 0.5, 0.65])
      for (final y in [0.35, 0.5, 0.65]) (x, y),
  ]);
  final corners = mean(const [
    (0.02, 0.02),
    (0.98, 0.02),
    (0.02, 0.98),
    (0.98, 0.98),
  ]);
  return center > 110 && center - corners > 35;
}

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});
  @override
  State<CameraScreen> createState() => _State();
}

class _State extends State<CameraScreen> {
  CameraController? camera;
  final shots = <String>[];
  bool auto = true;
  bool armed = true;
  bool busy = false;
  bool failed = false;
  int steady = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final back = (await availableCameras()).firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await controller.initialize();
      if (!mounted) return await controller.dispose();
      setState(() => camera = controller);
      await controller.startImageStream(_onFrame);
    } catch (e) {
      debugPrint('$e');
      if (mounted) setState(() => failed = true);
    }
  }

  void _onFrame(CameraImage frame) {
    if (!auto || busy) return;
    final y = frame.planes.first;
    if (!looksLikeSheet(y.bytes, y.bytesPerRow, frame.width, frame.height)) {
      steady = 0;
      armed = true;
    } else if (armed && ++steady > 20) {
      armed = false;
      _shoot();
    }
  }

  Future<void> _shoot() async {
    final controller = camera;
    if (controller == null || busy) return;
    setState(() => busy = true);
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      final file = await controller.takePicture();
      final cropped = await compute(cropToFrame, await file.readAsBytes());
      await File(file.path).writeAsBytes(cropped);
      shots.add(file.path);
      if (mounted) await controller.startImageStream(_onFrame);
    } catch (e) {
      debugPrint('$e');
      if (mounted) setState(() => failed = true);
    } finally {
      steady = 0;
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    camera?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final controller = camera;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.camera),
        actions: [
          Center(child: Text(t.auto)),
          Switch(value: auto, onChanged: (v) => setState(() => auto = v)),
          IconButton(
            tooltip: t.save,
            icon: const Icon(Icons.check),
            onPressed: shots.isEmpty || busy
                ? null
                : () => Navigator.pop(context, shots),
          ),
        ],
      ),
      body: Center(
        child: failed
            ? Text(t.error)
            : controller == null
            ? const CircularProgressIndicator()
            : CameraPreview(
                controller,
                child: Center(
                  child: FractionallySizedBox(
                    widthFactor: _frame,
                    heightFactor: _frame,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.blue, width: 3),
                      ),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Text(
                          t.hint,
                          style: const TextStyle(
                            color: Colors.white,
                            backgroundColor: Colors.black54,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: busy ? null : _shoot,
        icon: const Icon(Icons.camera),
        label: Text('${shots.length}'),
      ),
    );
  }
}
