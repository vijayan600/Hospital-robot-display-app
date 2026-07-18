import 'dart:async';
import 'dart:math';
import 'package:camera/camera.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'esp32_service.dart';

/// Color matching approach: instead of decoding the raw YUV camera
/// stream by hand (fragile - different phones use different chroma
/// plane strides/padding, which silently produced garbage/gray colors
/// on some devices), this screen takes an actual JPEG still photo about
/// once a second and decodes it with the `image` package. Slower, but
/// the color values it produces are correct on every device.
class CameraScanScreen extends StatefulWidget {
  final String medicineId;
  final String medicineName;
  final int roomNumber;
  final Color targetColor;

  const CameraScanScreen({
    super.key,
    required this.medicineId,
    required this.medicineName,
    required this.roomNumber,
    required this.targetColor,
  });

  @override
  State<CameraScanScreen> createState() => _CameraScanScreenState();
}

class _CameraScanScreenState extends State<CameraScanScreen> {
  CameraController? _controller;
  bool _matched = false;
  bool _busy = false;
  bool _esp32Connected = true;
  String? _esp32State;
  double _matchScore = 0; // 0..1, how close current frame is to target
  StreamSubscription<Esp32Status?>? _connectionSub;
  Timer? _captureTimer;
  String? _frameError;

  // The color we actually match against. Starts as the palette guess from
  // main.dart, but can be overwritten live via the Calibrate button below
  // once you point the camera at the real medicine.
  late Color _effectiveTargetColor = widget.targetColor;
  Color _lastDetectedColor = Colors.grey;

  static const double _matchThreshold = 0.72;
  static const double _colorDistanceMax = 260;
  static const Duration _captureInterval = Duration(milliseconds: 900);

  @override
  void initState() {
    super.initState();
    _init();
    _connectionSub = Esp32Service.instance.watchStatus((status) {
      if (mounted) {
        setState(() {
          _esp32Connected = status != null;
          _esp32State = status?.state;
        });
      }
    });
  }

  Future<void> _init() async {
    final cameras = await availableCameras();
    final backCam = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final controller = CameraController(
      backCam,
      ResolutionPreset.medium,
      enableAudio: false,
    );
    await controller.initialize();
    if (!mounted) return;
    setState(() => _controller = controller);

    _captureTimer = Timer.periodic(_captureInterval, (_) => _captureAndCheck());
  }

  Future<void> _captureAndCheck() async {
    if (_busy || _matched) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isTakingPicture) return;

    _busy = true;
    try {
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      final decoded = img.decodeImage(bytes);

      if (decoded == null) {
        throw StateError('Could not decode captured photo.');
      }

      final avgColor = _averageCenterColor(decoded);
      final distance = _colorDistance(avgColor, _effectiveTargetColor);
      final score = (1 - (distance / _colorDistanceMax)).clamp(0.0, 1.0);

      if (mounted) {
        setState(() {
          _matchScore = score;
          _lastDetectedColor = avgColor;
          _frameError = null;
        });
      }

      // Stream detected color to ESP8266 on every frame so it can
      // navigate toward the target on its own.
      Esp32Service.instance.sendColorData(
        r: avgColor.red,
        g: avgColor.green,
        b: avgColor.blue,
        medicineName: widget.medicineName,
        roomNumber: widget.roomNumber,
        matchScore: score,
      );

      if (!_matched && score >= _matchThreshold) {
        await _onMatchFound();
      }
    } catch (e) {
      // ignore: avoid_print
      print('Capture/processing error: $e');
      if (mounted) setState(() => _frameError = e.toString());
    } finally {
      _busy = false;
    }
  }

  /// Averages a center box (~20% of width/height) of a decoded still image.
  Color _averageCenterColor(img.Image image) {
    final boxW = max(4, (image.width * 0.2).round());
    final boxH = max(4, (image.height * 0.2).round());
    final startX = (image.width - boxW) ~/ 2;
    final startY = (image.height - boxH) ~/ 2;

    int rSum = 0, gSum = 0, bSum = 0, count = 0;
    const step = 3;

    for (int y = startY; y < startY + boxH; y += step) {
      for (int x = startX; x < startX + boxW; x += step) {
        final pixel = image.getPixel(x, y);
        rSum += pixel.r.toInt();
        gSum += pixel.g.toInt();
        bSum += pixel.b.toInt();
        count++;
      }
    }

    if (count == 0) {
      throw StateError('No valid pixels sampled from center box.');
    }
    return Color.fromARGB(255, rSum ~/ count, gSum ~/ count, bSum ~/ count);
  }

  double _colorDistance(Color a, Color b) {
    final dr = a.red - b.red;
    final dg = a.green - b.green;
    final db = a.blue - b.blue;
    return sqrt((dr * dr + dg * dg + db * db).toDouble());
  }

  /// Locks in whatever color was last detected as the real target. Point
  /// the camera straight at the actual medicine before tapping this -
  /// fixes mismatches caused by the palette guess not matching real-world
  /// lighting/packaging color.
  void _calibrateToCurrentColor() {
    setState(() {
      _effectiveTargetColor = _lastDetectedColor;
      _matched = false;
      _matchScore = 0;
    });
    HapticFeedback.selectionClick();
  }

  Future<void> _onMatchFound() async {
    setState(() => _matched = true);
    HapticFeedback.mediumImpact();
    _captureTimer?.cancel();

    // Tells the ESP32 to stop turning and drive toward the target using
    // its onboard IR/UV sensors (see robot_esp32_full.ino / robot_esp8266_full.ino).
    await Esp32Service.instance.notifyFound(
      widget.medicineId,
      widget.medicineName,
      widget.roomNumber,
    );

    await FirebaseFirestore.instance
        .collection('deliveries')
        .doc(widget.medicineId)
        .update({
      'status': 'delivered',
      'deliveredAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  void dispose() {
    _connectionSub?.cancel();
    _captureTimer?.cancel();
    _controller?.dispose();
    if (!_matched) Esp32Service.instance.stopScan();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      body: controller == null || !controller.value.isInitialized
          ? const Center(
              child: CircularProgressIndicator(color: Colors.blueAccent),
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                CameraPreview(controller), // clean feed, no blur
                Center(
                  child: _ReticlePainter(
                    matched: _matched,
                    score: _matchScore,
                  ),
                ),
                if (_matched) _buildMatchGlow(),
                _buildTopBar(context),
                _buildDebugHud(),
              ],
            ),
    );
  }

  Widget _buildDebugHud() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.6),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_frameError != null) ...[
                Text(
                  'Capture error: $_frameError',
                  style: const TextStyle(color: Colors.redAccent, fontSize: 11),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  _colorSwatch('Detected', _lastDetectedColor),
                  const SizedBox(width: 16),
                  _colorSwatch('Target', _effectiveTargetColor),
                  const Spacer(),
                  Text(
                    '${(_matchScore * 100).toStringAsFixed(0)}%',
                    style: TextStyle(
                      color: _matched ? Colors.greenAccent : Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  icon: const Icon(Icons.colorize, size: 18),
                  label: const Text('Calibrate to what camera sees now'),
                  onPressed: _calibrateToCurrentColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _colorSwatch(String label, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 10),
        ),
        const SizedBox(height: 3),
        Container(
          width: 32,
          height: 20,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.white38),
          ),
        ),
      ],
    );
  }

  Widget _buildMatchGlow() {
    return IgnorePointer(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        decoration: BoxDecoration(
          gradient: RadialGradient(
            colors: [
              Colors.greenAccent.withOpacity(0.0),
              Colors.greenAccent.withOpacity(0.22),
            ],
            radius: 1.1,
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!_esp32Connected)
            Container(
              width: double.infinity,
              color: Colors.red.shade700,
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.warning_amber_rounded,
                      color: Colors.white, size: 18),
                  SizedBox(width: 6),
                  Text(
                    'ESP32 NOT CONNECTED',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          // Full-width status banner pinned to the very top.
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            color: _matched
                ? Colors.green.shade700
                : Colors.black.withOpacity(0.55),
            child: Row(
              children: [
                if (_matched)
                  const Icon(Icons.check_circle, color: Colors.white, size: 18)
                else
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _matched
                        ? 'MATCH FOUND: ${widget.medicineName}'
                        : 'Scanning for ${widget.medicineName}...',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: CircleAvatar(
              backgroundColor:
                  _matched ? Colors.green.shade700 : Colors.black54,
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sniper-scope style crosshair reticle: circle + cross + corner brackets.
/// Turns green and pulses once a color match is confirmed.
class _ReticlePainter extends StatelessWidget {
  final bool matched;
  final double score;

  const _ReticlePainter({required this.matched, required this.score});

  @override
  Widget build(BuildContext context) {
    final color = matched ? Colors.greenAccent : Colors.white70;
    return SizedBox(
      width: 220,
      height: 220,
      child: CustomPaint(
        painter: _CrosshairPainter(color: color, matched: matched, score: score),
      ),
    );
  }
}

class _CrosshairPainter extends CustomPainter {
  final Color color;
  final bool matched;
  final double score;

  _CrosshairPainter({
    required this.color,
    required this.matched,
    required this.score,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = color
      ..strokeWidth = matched ? 3 : 2
      ..style = PaintingStyle.stroke;

    final radius = 60 + (score * 20);
    canvas.drawCircle(center, radius, paint);

    const gap = 14.0;
    const armLength = 40.0;
    canvas.drawLine(
      Offset(center.dx - armLength, center.dy),
      Offset(center.dx - gap, center.dy),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx + gap, center.dy),
      Offset(center.dx + armLength, center.dy),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - armLength),
      Offset(center.dx, center.dy - gap),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy + gap),
      Offset(center.dx, center.dy + armLength),
      paint,
    );

    const bracket = 18.0;
    final corners = [
      Offset(center.dx - radius - 6, center.dy - radius - 6),
      Offset(center.dx + radius + 6, center.dy - radius - 6),
      Offset(center.dx - radius - 6, center.dy + radius + 6),
      Offset(center.dx + radius + 6, center.dy + radius + 6),
    ];
    for (final c in corners) {
      final dx = c.dx < center.dx ? bracket : -bracket;
      final dy = c.dy < center.dy ? bracket : -bracket;
      canvas.drawLine(c, Offset(c.dx + dx, c.dy), paint);
      canvas.drawLine(c, Offset(c.dx, c.dy + dy), paint);
    }

    if (matched) {
      final dot = Paint()..color = Colors.greenAccent;
      canvas.drawCircle(center, 4, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _CrosshairPainter oldDelegate) {
    return oldDelegate.matched != matched || oldDelegate.score != score;
  }
}