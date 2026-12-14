import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../services/motion_classifier.dart';
import '../widgets/batik_pattern.dart';

class MotionDetectorScreen extends StatefulWidget {
  const MotionDetectorScreen({super.key});

  @override
  State<MotionDetectorScreen> createState() => _MotionDetectorScreenState();
}

class _MotionDetectorScreenState extends State<MotionDetectorScreen>
    with WidgetsBindingObserver {
  final PoseDetector _poseDetector = PoseDetector(
    options: PoseDetectorOptions(mode: PoseDetectionMode.stream),
  );
  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(enableClassification: true),
  );

  CameraController? _camera;
  Future<void>? _processing;
  bool _wantsCamera = false;
  bool _appResumed = true;
  bool _starting = false;
  bool _running = false;
  bool _disposed = false;

  String? _error;
  String _gesture = 'Belum dianalisis';
  String _movement = 'Belum dianalisis';
  String _smileCue = 'Belum dianalisis';
  String _eyeCue = 'Belum dianalisis';
  double _movementIntensity = 0;
  double? _smileProbability;
  Map<String, ui.Offset>? _previousPoints;
  int _framesAnalysed = 0;

  static const Map<DeviceOrientation, int> _orientationDegrees = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    if (!_appResumed && _wantsCamera) {
      unawaited(_releaseCamera());
    } else if (_appResumed && _wantsCamera && !_running) {
      unawaited(_startCamera());
    }
  }

  Future<void> _startCamera() async {
    if (_starting || _running || !_appResumed || !_wantsCamera) return;
    _starting = true;
    if (mounted) {
      setState(() {
        _error = null;
        _gesture = 'Menyiapkan kamera…';
        _movement = 'Menunggu data gerakan';
      });
    }

    CameraController? candidate;
    try {
      if (!Platform.isAndroid) {
        throw UnsupportedError(
          'Detektor kamera saat ini disiapkan untuk Android.',
        );
      }

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw StateError('Kamera tidak ditemukan pada perangkat ini.');
      }
      final selected = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      candidate = CameraController(
        selected,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await candidate.initialize();

      if (!mounted || !_wantsCamera || !_appResumed || _disposed) {
        await candidate.dispose();
        return;
      }

      _camera = candidate;
      _running = true;
      if (mounted) setState(() {});
      await candidate.startImageStream(_onCameraImage);
    } catch (e) {
      if (candidate != null) {
        try {
          await candidate.dispose();
        } catch (_) {}
      }
      if (identical(_camera, candidate)) _camera = null;
      _running = false;
      if (mounted && !_disposed) {
        setState(() {
          _error = e.toString();
          _gesture = 'Kamera belum aktif';
        });
      }
    } finally {
      _starting = false;
    }
  }

  Future<void> _stopCamera() async {
    _wantsCamera = false;
    await _releaseCamera();
    if (mounted) {
      setState(() {
        _gesture = 'Deteksi dihentikan';
        _movement = 'Tidak ada pemindaian kamera';
        _smileCue = 'Tidak dianalisis';
        _eyeCue = 'Tidak dianalisis';
        _smileProbability = null;
        _movementIntensity = 0;
        _previousPoints = null;
      });
    }
  }

  Future<void> _releaseCamera() async {
    final controller = _camera;
    _camera = null;
    _running = false;

    if (controller != null) {
      try {
        if (controller.value.isStreamingImages) {
          await controller.stopImageStream();
        }
      } catch (_) {}
      try {
        await controller.dispose();
      } catch (_) {}
    }

    final pending = _processing;
    if (pending != null) {
      try {
        await pending;
      } catch (_) {}
    }
  }

  void _onCameraImage(CameraImage image) {
    if (!_running || _disposed || _processing != null) return;
    final task = _analyseFrame(image);
    _processing = task;
    task.whenComplete(() {
      if (identical(_processing, task)) _processing = null;
    });
  }

  Future<void> _analyseFrame(CameraImage image) async {
    try {
      final camera = _camera;
      if (camera == null) return;
      final inputImage = _inputImageFromCameraImage(image, camera);
      if (inputImage == null) return;

      final poses = await _poseDetector.processImage(inputImage);
      final faces = await _faceDetector.processImage(inputImage);
      if (!mounted || !_running || _disposed) return;

      final pose = poses.isEmpty ? null : poses.first;
      final points = pose == null
          ? <String, ui.Offset>{}
          : _extractKeyPoints(pose, image.width, image.height);
      final analysis = MotionClassifier.analyze(
        current: points,
        previous: _previousPoints,
      );
      _previousPoints = points.isEmpty ? null : analysis.points;

      final face = faces.isEmpty ? null : faces.first;
      final smile = face?.smilingProbability;
      final leftEye = face?.leftEyeOpenProbability;
      final rightEye = face?.rightEyeOpenProbability;

      setState(() {
        _framesAnalysed++;
        _gesture = analysis.gesture;
        _movement = analysis.movement;
        _movementIntensity = analysis.intensity;
        _smileProbability = smile;
        _smileCue = _smileLabel(smile);
        _eyeCue = _eyeLabel(leftEye, rightEye);
      });
    } catch (e) {
      if (mounted && !_disposed) {
        setState(() => _error = 'Analisis frame gagal: $e');
      }
    }
  }

  String _smileLabel(double? probability) {
    if (probability == null) return 'Isyarat senyum belum tersedia';
    if (probability >= 0.70) return 'Sinyal senyum terlihat';
    if (probability <= 0.25) return 'Sinyal senyum rendah';
    return 'Sinyal senyum belum jelas';
  }

  String _eyeLabel(double? left, double? right) {
    if (left == null || right == null) return 'Status mata belum tersedia';
    final average = (left + right) / 2;
    if (average >= 0.70) return 'Kedua mata terdeteksi terbuka';
    if (average <= 0.25) return 'Kedua mata terdeteksi tertutup';
    return 'Status mata tidak pasti';
  }

  Map<String, ui.Offset> _extractKeyPoints(
    Pose pose,
    int width,
    int height,
  ) {
    const requested = <String, PoseLandmarkType>{
      'leftShoulder': PoseLandmarkType.leftShoulder,
      'rightShoulder': PoseLandmarkType.rightShoulder,
      'leftElbow': PoseLandmarkType.leftElbow,
      'rightElbow': PoseLandmarkType.rightElbow,
      'leftWrist': PoseLandmarkType.leftWrist,
      'rightWrist': PoseLandmarkType.rightWrist,
      'leftHip': PoseLandmarkType.leftHip,
      'rightHip': PoseLandmarkType.rightHip,
      'leftKnee': PoseLandmarkType.leftKnee,
      'rightKnee': PoseLandmarkType.rightKnee,
      'leftAnkle': PoseLandmarkType.leftAnkle,
      'rightAnkle': PoseLandmarkType.rightAnkle,
    };

    final points = <String, ui.Offset>{};
    for (final entry in requested.entries) {
      final landmark = pose.landmarks[entry.value];
      if (landmark == null || landmark.likelihood < 0.45) continue;
      points[entry.key] = ui.Offset(
        landmark.x / width,
        landmark.y / height,
      );
    }
    return points;
  }

  InputImage? _inputImageFromCameraImage(
    CameraImage image,
    CameraController camera,
  ) {
    if (!Platform.isAndroid || image.planes.isEmpty) return null;

    final orientation =
        _orientationDegrees[camera.value.deviceOrientation];
    if (orientation == null) return null;

    final sensorOrientation = camera.description.sensorOrientation;
    final rotationDegrees =
        camera.description.lensDirection == CameraLensDirection.front
            ? (sensorOrientation + orientation) % 360
            : (sensorOrientation - orientation + 360) % 360;

    final InputImageRotation rotation;
    switch (rotationDegrees) {
      case 0:
        rotation = InputImageRotation.rotation0deg;
        break;
      case 90:
        rotation = InputImageRotation.rotation90deg;
        break;
      case 180:
        rotation = InputImageRotation.rotation180deg;
        break;
      case 270:
        rotation = InputImageRotation.rotation270deg;
        break;
      default:
        return null;
    }

    final bytes = _convertYuv420ToNv21(image);
    if (bytes == null) return null;

    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: ui.Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: InputImageFormat.nv21,
        bytesPerRow: image.width,
      ),
    );
  }

  Uint8List? _convertYuv420ToNv21(CameraImage image) {
    final width = image.width;
    final height = image.height;

    if (image.planes.length == 1) {
      final bytes = image.planes.first.bytes;
      final minimumLength = width * height + (width * height ~/ 2);
      return bytes.length >= minimumLength ? bytes : null;
    }
    if (image.planes.length < 3) return null;

    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    final chromaWidth = (width + 1) ~/ 2;
    final chromaHeight = (height + 1) ~/ 2;
    final ySize = width * height;
    final output = Uint8List(ySize + 2 * chromaWidth * chromaHeight);

    final yPixelStride = yPlane.bytesPerPixel ?? 1;
    for (var row = 0; row < height; row++) {
      final rowStart = row * yPlane.bytesPerRow;
      for (var column = 0; column < width; column++) {
        output[row * width + column] =
            yPlane.bytes[rowStart + column * yPixelStride];
      }
    }

    final uPixelStride = uPlane.bytesPerPixel ?? 1;
    final vPixelStride = vPlane.bytesPerPixel ?? 1;
    for (var row = 0; row < chromaHeight; row++) {
      for (var column = 0; column < chromaWidth; column++) {
        final uIndex = row * uPlane.bytesPerRow + column * uPixelStride;
        final vIndex = row * vPlane.bytesPerRow + column * vPixelStride;
        final outputIndex =
            ySize + (row * chromaWidth + column) * 2;
        output[outputIndex] = vPlane.bytes[vIndex];
        output[outputIndex + 1] = uPlane.bytes[uIndex];
      }
    }
    return output;
  }

  @override
  void dispose() {
    _disposed = true;
    _wantsCamera = false;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_shutdown());
    super.dispose();
  }

  Future<void> _shutdown() async {
    await _releaseCamera();
    try {
      await _poseDetector.close();
    } catch (_) {}
    try {
      await _faceDetector.close();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    return Scaffold(
      appBar: AppBar(title: const Text('Motion & Expression')),
      body: Stack(
        children: [
          Positioned.fill(
            child: BatikKawungPattern(color: const Color(0x117A2635)),
          ),
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _introCard(),
              const SizedBox(height: 14),
              _cameraCard(camera),
              const SizedBox(height: 14),
              _movementCard(),
              const SizedBox(height: 14),
              _expressionCard(),
              const SizedBox(height: 14),
              _privacyCard(),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Card(
                  color: const Color(0xFFFFE9E5),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(_error!,
                      style: const TextStyle(color: Color(0xFF8C241A))),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _introCard() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF762434), Color(0xFF310F1A)],
      ),
      borderRadius: BorderRadius.circular(20),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('PADMA PROJECT • AI VISION',
          style: TextStyle(color: Color(0xFFEFD69A), fontSize: 10, letterSpacing: 1.3)),
        SizedBox(height: 8),
        Text('Motion Detector',
          style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
        SizedBox(height: 6),
        Text(
          'Deteksi postur, gerakan tubuh, gestur lengan, dan isyarat ekspresi wajah melalui kamera depan.',
          style: TextStyle(color: Color(0xFFF3E8D7), fontSize: 12, height: 1.45),
        ),
      ],
    ),
  );

  Widget _cameraCard(CameraController? camera) => Card(
    color: const Color(0xFFFFFCF5),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('KAMERA DEPAN',
            style: TextStyle(color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1.1)),
          const SizedBox(height: 10),
          if (camera != null && camera.value.isInitialized && _running)
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: camera.value.aspectRatio,
                child: CameraPreview(camera),
              ),
            )
          else
            Container(
              height: 190,
              decoration: BoxDecoration(
                color: const Color(0xFFF1E6D2),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.camera_alt_outlined,
                    size: 44, color: Color(0xFF762434)),
                  const SizedBox(height: 8),
                  Text(
                    _starting ? 'Menyiapkan kamera…' : 'Kamera belum dinyalakan',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _running ? const Color(0xFF8F2E34) : const Color(0xFF792637),
              foregroundColor: const Color(0xFFFFE8B1),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _starting ? null : (_running ? _stopCamera : () {
              _wantsCamera = true;
              _startCamera();
            }),
            icon: Icon(_running ? Icons.stop_circle_outlined : Icons.play_circle_outline),
            label: Text(_running ? 'Hentikan deteksi' : 'Izinkan & mulai kamera'),
          ),
          const SizedBox(height: 6),
          Text(
            _running
              ? 'Kamera aktif • $_framesAnalysed frame dianalisis'
              : 'Kamera hanya aktif setelah Anda menekan tombol.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: Color(0xFF806F5C)),
          ),
        ],
      ),
    ),
  );

  Widget _movementCard() => Card(
    color: const Color(0xFFF2E7D2),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('GERAK TUBUH',
            style: TextStyle(color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1.1)),
          const SizedBox(height: 9),
          Text(_gesture,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFF4A2025))),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Perubahan gerak antar-frame',
                style: TextStyle(fontSize: 11, color: Color(0xFF806F5C))),
              Text(_movement,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: _movementIntensity,
            minHeight: 8,
            color: const Color(0xFF762434),
            backgroundColor: const Color(0xFFE2D2B7),
          ),
          const SizedBox(height: 8),
          const Text(
            'Gestur yang dikenali saat ini: lengan kiri/kanan terangkat, kedua lengan terangkat, atau kedua lengan terbuka. Gerakan dihitung sebagai perubahan posisi titik tubuh antar-frame.',
            style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
          ),
        ],
      ),
    ),
  );

  Widget _expressionCard() => Card(
    color: const Color(0xFFFFFCF5),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('ISYARAT EKSPRESI WAJAH',
            style: TextStyle(color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1.1)),
          const SizedBox(height: 10),
          _signalRow('Senyum', _smileCue),
          if (_smileProbability != null)
            Padding(
              padding: const EdgeInsets.only(left: 2, top: 3, bottom: 8),
              child: Text(
                'Indikator model: \${(_smileProbability! * 100).round()}%',
                style: const TextStyle(fontSize: 10, color: Color(0xFF806F5C)),
              ),
            ),
          const Divider(height: 18),
          _signalRow('Mata', _eyeCue),
          const SizedBox(height: 8),
          const Text(
            'Ini hanya indikator visual seperti senyum dan keterbukaan mata. Aplikasi tidak dapat memastikan seseorang sedang bahagia, sedih, marah, takut, atau mengetahui perasaan sebenarnya dari wajah.',
            style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
          ),
        ],
      ),
    ),
  );

  Widget _signalRow(String label, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 66,
        child: Text(label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
      ),
      Expanded(child: Text(value,
        style: const TextStyle(fontSize: 12, color: Color(0xFF4A2025)))),
    ],
  );

  Widget _privacyCard() => const Card(
    color: Color(0xFFFFF2D9),
    child: Padding(
      padding: EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.privacy_tip_outlined, color: Color(0xFF762434)),
            SizedBox(width: 8),
            Text('PRIVASI & BATAS DETEKSI',
              style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF742737))),
          ]),
          SizedBox(height: 8),
          Text(
            'Pemrosesan dilakukan di perangkat. Aplikasi tidak merekam video, tidak menyimpan foto, dan tidak mengunggah frame kamera. Kamera berhenti ketika Anda menekan Hentikan atau meninggalkan layar.',
            style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
          ),
          SizedBox(height: 6),
          Text(
            'Untuk hasil terbaik: satu orang berada di depan kamera, seluruh badan masuk bingkai, pencahayaan cukup, dan jarak tidak terlalu jauh. Model pose ML Kit masih berstatus beta.',
            style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
          ),
        ],
      ),
    ),
  );
}
