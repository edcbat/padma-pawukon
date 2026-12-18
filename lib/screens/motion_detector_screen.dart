import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:path_provider/path_provider.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../services/camera_resource_lock.dart';
import '../services/motion_classifier.dart';
import '../services/expression_classifier.dart';
import '../services/white_noise_generator.dart';
import 'spatial_matrix_screen.dart';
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
  final ExpressionClassifier _expressionClassifier = ExpressionClassifier();

  CameraController? _camera;
  final AudioPlayer _whiteNoisePlayer = AudioPlayer();
  late final Uint8List _whiteNoiseBytes = WhiteNoiseGenerator.createWav();
  Future<void>? _processing;
  Future<void>? _pendingCameraRelease;
  Completer<void>? _cameraStartCompleter;
  Future<void>? _cameraReleaseOperation;
  CameraResourceLease? _cameraLease;
  bool _isFrameBusy = false;
  int _invalidFrameCount = 0;
  int _analysisErrorCount = 0;
  bool _cameraFrameDiagnosticShown = false;
  String _cameraFrameDiagnostics = 'Menunggu frame NV21 dari Camera2…';
  CameraLensDirection _preferredLensDirection = CameraLensDirection.front;
  bool _canSwitchCamera = false;
  bool _switchingCamera = false;
  bool _resumeAfterInitialization = false;
  bool _whiteNoisePlaying = false;
  double _whiteNoiseVolume = 0.08;
  Rect? _faceBounds;
  Map<String, ui.Offset> _overlayPoints = const {};
  ui.Size? _overlayImageSize;
  InputImageRotation? _overlayRotation;
  CameraLensDirection? _overlayLensDirection;
  double? _leftEyeProbability;
  double? _rightEyeProbability;
  bool _wantsCamera = false;
  bool _appResumed = true;
  bool _starting = false;
  bool _running = false;
  bool _disposed = false;

  String? _error;
  bool _loadingExpressionModel = false;
  String _expressionModelStatus = 'Model ekspresi akan dimuat saat kamera dimulai';
  ExpressionPrediction? _expressionPrediction;
  DateTime? _lastExpressionInference;
  String _gesture = 'Belum dianalisis';
  String _movement = 'Belum dianalisis';
  String _smileCue = 'Belum dianalisis';
  double _movementIntensity = 0;
  Map<String, ui.Offset>? _previousPoints;
  int _framesAnalysed = 0;
  double _minExposureOffset = 0;
  double _maxExposureOffset = 0;
  double _exposureOffset = 0;
  bool _nightMode = false;
  bool _videoRecording = false;
  bool _videoBusy = false;
  String? _lastVideoPath;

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
      _pendingCameraRelease = _releaseCamera();
      unawaited(_stopWhiteNoise());
    } else if (_appResumed && _wantsCamera && !_running) {
      if (_starting) {
        _resumeAfterInitialization = true;
      } else {
        final pending = _pendingCameraRelease;
        if (pending == null) {
          unawaited(_startCamera());
        } else {
          unawaited(pending.whenComplete(() {
            _pendingCameraRelease = null;
            if (_appResumed && _wantsCamera && mounted && !_disposed) {
              _startCamera();
            }
          }));
        }
      }
    }
  }

  Future<void> _ensureExpressionModel() async {
    if (_expressionClassifier.isReady || _loadingExpressionModel) return;
    _loadingExpressionModel = true;
    if (mounted) {
      setState(() {
        _expressionModelStatus = 'Memuat model ekspresi 7 kategori…';
      });
    }
    try {
      await _expressionClassifier.load();
      if (mounted && !_disposed) {
        setState(() {
          _expressionModelStatus =
              'Model siap • 7 pola ekspresi • pemrosesan offline';
          _error = null;
        });
      }
    } catch (e) {
      if (mounted && !_disposed) {
        setState(() {
          _expressionModelStatus = 'Model ekspresi tidak tersedia';
          _error = 'Model ekspresi gagal dimuat: $e';
        });
      }
      // Keep camera, face box, pose and motion analysis available.
    } finally {
      _loadingExpressionModel = false;
    }
  }

  Future<void> _startCamera() async {
    if (_starting || _running || !_appResumed || !_wantsCamera) return;
    _starting = true;
    _cameraStartCompleter = Completer<void>();
    if (mounted) {
      setState(() {
        _error = null;
        _gesture = 'Menyiapkan kamera…';
        _movement = 'Menunggu data gerakan';
      });
    }

    CameraController? candidate;
    try {
      _cameraLease ??= await CameraResourceLock.instance.acquire('Motion & Expression');
      if (!mounted || !_wantsCamera || !_appResumed || _disposed) return;
      if (!Platform.isAndroid) {
        throw UnsupportedError(
          'Detektor kamera saat ini disiapkan untuk Android.',
        );
      }

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw StateError('Kamera tidak ditemukan pada perangkat ini.');
      }
      _canSwitchCamera = cameras.any((camera) =>
              camera.lensDirection == CameraLensDirection.front) &&
          cameras.any((camera) =>
              camera.lensDirection == CameraLensDirection.back);
      final selected = cameras.firstWhere(
        (camera) => camera.lensDirection == _preferredLensDirection,
        orElse: () => cameras.first,
      );
      _preferredLensDirection = selected.lensDirection;

      candidate = CameraController(
        selected,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );
      await candidate.initialize();
      try {
        _minExposureOffset = await candidate.getMinExposureOffset();
        _maxExposureOffset = await candidate.getMaxExposureOffset();
        _exposureOffset = 0;
      } catch (_) {
        _minExposureOffset = 0;
        _maxExposureOffset = 0;
        _exposureOffset = 0;
      }
      await _ensureExpressionModel();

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
      if (!_running || _disposed) {
        final lease = _cameraLease;
        _cameraLease = null;
        await lease?.release();
      }
      _cameraStartCompleter?.complete();
      _cameraStartCompleter = null;
      final shouldResume = _resumeAfterInitialization;
      _resumeAfterInitialization = false;
      if (mounted && !_disposed) setState(() {});
      if (shouldResume &&
          _appResumed &&
          _wantsCamera &&
          !_running &&
          _error == null &&
          !_disposed) {
        unawaited(_startCamera());
      }
    }
  }

  Future<void> _stopCamera() async {
    _wantsCamera = false;
    if (_videoRecording) await _finishVideoRecording(restartImageStream: false);
    await _releaseCamera();
    if (mounted) {
      setState(() {
        _gesture = 'Deteksi dihentikan';
        _movement = 'Tidak ada pemindaian kamera';
        _smileCue = 'Tidak dianalisis';
        _expressionPrediction = null;
        _expressionClassifier.resetSmoothing();
        _lastExpressionInference = null;
        _movementIntensity = 0;
        _previousPoints = null;
        _overlayPoints = const {};
        _faceBounds = null;
        _overlayImageSize = null;
        _overlayRotation = null;
        _overlayLensDirection = null;
        _leftEyeProbability = null;
        _rightEyeProbability = null;
      });
    }
  }

  Future<void> _switchCamera() async {
    if (!_running || _starting || _switchingCamera || _wantsCamera == false ||
        !_canSwitchCamera || _videoRecording) return;
    setState(() => _switchingCamera = true);
    try {
      final nextDirection =
          _preferredLensDirection == CameraLensDirection.front
              ? CameraLensDirection.back
              : CameraLensDirection.front;
      _wantsCamera = false;
      await _releaseCamera();
      _previousPoints = null;
      _overlayPoints = const {};
      _faceBounds = null;
      _expressionPrediction = null;
      _expressionClassifier.resetSmoothing();
      _lastExpressionInference = null;
      _overlayImageSize = null;
      _overlayRotation = null;
      _overlayLensDirection = null;
      _preferredLensDirection = nextDirection;
      _wantsCamera = true;
      if (_appResumed && mounted && !_disposed) await _startCamera();
    } finally {
      if (mounted) setState(() => _switchingCamera = false);
    }
  }

  Future<void> _releaseCamera() async {
    final existing = _cameraReleaseOperation;
    if (existing != null) {
      await existing;
      return;
    }

    final operation = _releaseCameraImpl();
    _cameraReleaseOperation = operation;
    try {
      await operation;
    } finally {
      if (identical(_cameraReleaseOperation, operation)) {
        _cameraReleaseOperation = null;
      }
    }
  }

  Future<void> _releaseCameraImpl() async {
    // Do not release the shared lease while initialization still owns a local
    // CameraController that has not yet been transferred to _camera.
    final startDone = _cameraStartCompleter?.future;
    if (startDone != null) {
      try {
        await startDone;
      } catch (_) {}
    }

    final controller = _camera;
    _camera = null;
    _running = false;

    if (controller != null) {
      try {
        if (controller.value.isRecordingVideo) {
          final clip = await controller.stopVideoRecording();
          final directory = await getApplicationDocumentsDirectory();
          final targetDirectory = Directory('${directory.path}/PADMA_CAMERA');
          if (!await targetDirectory.exists()) {
            await targetDirectory.create(recursive: true);
          }
          final stamp = DateTime.now()
              .toIso8601String()
              .replaceAll(':', '-')
              .replaceAll('.', '-');
          final destination = File(
            '${targetDirectory.path}/PADMA_CAMERA_$stamp.mp4',
          );
          await File(clip.path).copy(destination.path);
          _lastVideoPath = destination.path;
        }
      } catch (_) {}
      _videoRecording = false;
      try {
        if (controller.value.isStreamingImages) {
          await controller.stopImageStream();
        }
      } catch (_) {}
    }

    final pending = _processing;
    if (pending != null) {
      try {
        await pending;
      } catch (_) {}
    }
    _isFrameBusy = false;

    if (controller != null) {
      try {
        await controller.dispose();
      } catch (_) {}
    }

    // Release only after the camera stream, in-flight ML Kit work and
    // controller have all been shut down.
    final lease = _cameraLease;
    _cameraLease = null;
    await lease?.release();
  }

  Future<void> _setCameraExposure(double value) async {
    final camera = _camera;
    if (camera == null || !_running || _videoRecording) return;
    try {
      await camera.setExposureOffset(value);
      if (mounted) setState(() => _exposureOffset = value);
    } catch (error) {
      if (mounted) setState(() => _error = 'Exposure kamera tidak didukung: $error');
    }
  }

  Future<void> _toggleNightMode(bool enabled) async {
    if (_minExposureOffset == _maxExposureOffset) {
      _showCameraMessage('Perangkat tidak menyediakan kontrol exposure melalui API kamera.');
      return;
    }
    setState(() => _nightMode = enabled);
    final target = enabled
        ? (1.5.clamp(_minExposureOffset, _maxExposureOffset)).toDouble()
        : 0.0.clamp(_minExposureOffset, _maxExposureOffset).toDouble();
    await _setCameraExposure(target);
  }

  Future<void> _startVideoRecording() async {
    final camera = _camera;
    if (camera == null || !_running || _videoBusy || _videoRecording) return;
    setState(() => _videoBusy = true);
    try {
      if (camera.value.isStreamingImages) {
        await camera.stopImageStream();
      }
      await camera.startVideoRecording();
      if (mounted) setState(() => _videoRecording = true);
      _showCameraMessage('Perekaman video dimulai (tanpa audio).');
    } catch (error) {
      if (mounted) setState(() => _error = 'Rekam video gagal: $error');
      try {
        if (_running && !camera.value.isStreamingImages) {
          await camera.startImageStream(_onCameraImage);
        }
      } catch (_) {}
    } finally {
      if (mounted) setState(() => _videoBusy = false);
    }
  }

  Future<void> _finishVideoRecording({bool restartImageStream = true}) async {
    final camera = _camera;
    if (camera == null || !_videoRecording || _videoBusy) return;
    setState(() => _videoBusy = true);
    try {
      final clip = await camera.stopVideoRecording();
      // The camera has stopped recording even if the later file copy fails.
      if (mounted) setState(() => _videoRecording = false);
      final directory = await getApplicationDocumentsDirectory();
      final targetDirectory = Directory('${directory.path}/PADMA_CAMERA');
      if (!await targetDirectory.exists()) {
        await targetDirectory.create(recursive: true);
      }
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .replaceAll('.', '-');
      final destination = File('${targetDirectory.path}/PADMA_CAMERA_$stamp.mp4');
      await File(clip.path).copy(destination.path);
      _lastVideoPath = destination.path;
      if (restartImageStream && _running && !camera.value.isStreamingImages) {
        await camera.startImageStream(_onCameraImage);
      }
      if (mounted) {
        setState(() => _videoRecording = false);
        _showCameraMessage('Video tersimpan: ${destination.uri.pathSegments.last}');
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _videoRecording = false;
          _error = 'Gagal menyimpan video: $error';
        });
      }
      // Restore live analysis when recording has ended but saving failed.
      if (restartImageStream &&
          _running &&
          camera.value.isInitialized &&
          !camera.value.isStreamingImages &&
          !camera.value.isRecordingVideo) {
        try {
          await camera.startImageStream(_onCameraImage);
        } catch (_) {}
      }
    } finally {
      if (mounted) setState(() => _videoBusy = false);
    }
  }

  void _showCameraMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openSpatialMatrix() async {
    final shouldResume = _running;
    if (_videoRecording) await _finishVideoRecording(restartImageStream: false);
    if (shouldResume) await _stopCamera();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SpatialMatrixScreen(),
      ),
    );
    if (!mounted || !shouldResume) return;
    _wantsCamera = true;
    await _startCamera();
  }

  void _onCameraImage(CameraImage image) {
    if (!_running || _disposed || !mounted || _isFrameBusy) return;

    _isFrameBusy = true;
    final task = _analyseFrame(image);
    _processing = task;
    task.whenComplete(() {
      if (identical(_processing, task)) _processing = null;
      _isFrameBusy = false;
    });
  }

  void _logInvalidFrame(CameraImage image, String reason) {
    _invalidFrameCount++;
    final details =
        'Frame invalid: $reason • ${image.width}×${image.height} • '
        'raw=${image.format.raw} ${image.format.group} • '
        'planes=${image.planes.length} • '
        'bytes=${image.planes.map((p) => p.bytes.length).join("/")} • '
        'stride=${image.planes.map((p) => p.bytesPerRow).join("/")}';
    if (_invalidFrameCount == 1 || _invalidFrameCount % 60 == 0) {
      debugPrint('[PADMA_CAMERA_FRAME] $details');
      if (mounted && !_disposed) {
        setState(() => _cameraFrameDiagnostics = details);
      }
    }
  }

  Future<void> _analyseFrame(CameraImage image) async {
    try {
      final camera = _camera;
      if (camera == null) return;
      final rotation = _inputImageRotation(camera);
      if (rotation == null) return;
      final inputImage = _inputImageFromCameraImage(image, camera, rotation);
      if (inputImage == null) return;

      final List<Pose> poses;
      try {
        poses = await _poseDetector.processImage(inputImage);
      } catch (error, stack) {
        debugPrint('[PADMA_MLKIT_POSE_ERROR] $error\\n$stack');
        throw StateError('MLKIT_POSE_ERROR: $error');
      }

      final List<Face> faces;
      try {
        faces = await _faceDetector.processImage(inputImage);
      } catch (error, stack) {
        debugPrint('[PADMA_MLKIT_FACE_ERROR] $error\\n$stack');
        throw StateError('MLKIT_FACE_ERROR: $error');
      }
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

      final face = faces.isEmpty
          ? null
          : faces.reduce((a, b) =>
              a.boundingBox.width * a.boundingBox.height >=
                      b.boundingBox.width * b.boundingBox.height ? a : b);
      final smile = face?.smilingProbability;
      final leftEye = face?.leftEyeOpenProbability;
      final rightEye = face?.rightEyeOpenProbability;
      final box = face?.boundingBox;
      ExpressionPrediction? expression = _expressionPrediction;
      if (face == null) {
        _expressionClassifier.resetSmoothing();
        _lastExpressionInference = null;
        expression = null;
      } else if (_expressionClassifier.isReady) {
        final now = DateTime.now();
        final last = _lastExpressionInference;
        if (last == null ||
            now.difference(last) >= const Duration(milliseconds: 550)) {
          _lastExpressionInference = now;
          try {
            expression = await _expressionClassifier.predict(
              image: image,
              faceBounds: face.boundingBox,
              rotation: rotation,
            );
          } catch (e) {
            if (mounted && !_disposed) {
              _error = 'Analisis ekspresi gagal: $e';
            }
          }
        }
      }

      if (!mounted || !_running || _disposed) return;
      setState(() {
        _framesAnalysed++;
        _overlayPoints = Map.unmodifiable({
          for (final entry in points.entries)
            entry.key: ui.Offset(
              entry.value.dx * image.width,
              entry.value.dy * image.height,
            ),
        });
        _faceBounds = box;
        _overlayImageSize =
            ui.Size(image.width.toDouble(), image.height.toDouble());
        _overlayRotation = rotation;
        _overlayLensDirection = camera.description.lensDirection;
        _leftEyeProbability = leftEye;
        _rightEyeProbability = rightEye;
        _expressionPrediction = expression;
        _gesture = analysis.gesture;
        _movement = analysis.movement;
        _movementIntensity = analysis.intensity;
        _smileCue = _smileLabel(smile);
      });
    } catch (error, stack) {
      _analysisErrorCount++;
      debugPrint('[PADMA_MLKIT_FRAME_ERROR] $error\\n$stack');
      if (mounted &&
          !_disposed &&
          (_analysisErrorCount == 1 || _analysisErrorCount % 30 == 0)) {
        setState(() => _error =
            'Analisis frame gagal (#$_analysisErrorCount): $error');
      }
    }
  }

  String _smileLabel(double? probability) => probability == null
      ? 'Belum tersedia'
      : '${(probability * 100).round()}% sinyal senyum dari ML Kit (indikator terpisah)';

  String _eyeLabel(double? probability) => probability == null
      ? 'Belum tersedia'
      : '${(probability * 100).round()}% kemungkinan terbuka menurut model';

  Map<String, ui.Offset> _extractKeyPoints(
    Pose pose,
    int width,
    int height,
  ) {
    const requested = <String, PoseLandmarkType>{
      'nose': PoseLandmarkType.nose,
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
      'leftFoot': PoseLandmarkType.leftFootIndex,
      'rightFoot': PoseLandmarkType.rightFootIndex,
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

  InputImageRotation? _inputImageRotation(CameraController camera) {
    final orientation = _orientationDegrees[camera.value.deviceOrientation];
    if (orientation == null) return null;

    final sensorOrientation = camera.description.sensorOrientation;
    final rotationDegrees =
        camera.description.lensDirection == CameraLensDirection.front
            ? (sensorOrientation + orientation) % 360
            : (sensorOrientation - orientation + 360) % 360;

    switch (rotationDegrees) {
      case 0:
        return InputImageRotation.rotation0deg;
      case 90:
        return InputImageRotation.rotation90deg;
      case 180:
        return InputImageRotation.rotation180deg;
      case 270:
        return InputImageRotation.rotation270deg;
      default:
        return null;
    }
  }

  InputImage? _inputImageFromCameraImage(
    CameraImage? image,
    CameraController? camera,
    InputImageRotation? rotation,
  ) {
    if (!Platform.isAndroid || image == null || camera == null || rotation == null) {
      return null;
    }
    if (image.width <= 0 || image.height <= 0) {
      _logInvalidFrame(image, 'non-positive dimensions');
      return null;
    }
    if (image.planes.length != 1) {
      _logInvalidFrame(image, 'Camera2 NV21 stream must contain exactly one plane');
      return null;
    }

    // Use the Camera2 backend explicitly. ML Kit Android byte input must be a
    // packed NV21 buffer; never reinterpret a CameraX YUV_420_888 plane as
    // planar YUV or concatenate planes without converting their pixel strides.
    if (image.format.raw != 17 || image.format.group != ImageFormatGroup.nv21) {
      _logInvalidFrame(image, 'expected Android ImageFormat.NV21 (17)');
      return null;
    }

    final plane = image.planes.first;
    if (plane.bytes.isEmpty || plane.bytesPerRow <= 0) {
      _logInvalidFrame(image, 'empty bytes or invalid row stride');
      return null;
    }

    final expectedBytes = image.width * image.height * 3 ~/ 2;
    if (plane.bytes.length < expectedBytes) {
      _logInvalidFrame(image, 'NV21 buffer shorter than width*height*1.5');
      return null;
    }

    try {
      final converted = InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: ui.Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: InputImageFormat.nv21,
          // Required by the Dart API; Android's ML Kit converter does not
          // use bytesPerRow for NV21 byte arrays.
          bytesPerRow: plane.bytesPerRow,
        ),
      );
      if (!_cameraFrameDiagnosticShown && mounted && !_disposed) {
        _cameraFrameDiagnosticShown = true;
        _cameraFrameDiagnostics =
            'Camera2 NV21 valid • ${image.width}×${image.height} • '
            '1 plane • ${plane.bytes.length} bytes • stride ${plane.bytesPerRow} • rotation $rotation';
        setState(() {});
      }
      return converted;
    } catch (error, stack) {
      debugPrint('[PADMA_INPUT_IMAGE_CREATE] $error\\n$stack');
      rethrow;
    }
  }

  Future<void> _startWhiteNoise() async {
    if (_whiteNoisePlaying || _disposed) return;
    try {
      await _whiteNoisePlayer.setReleaseMode(ReleaseMode.loop);
      await _whiteNoisePlayer.setVolume(_whiteNoiseVolume);
      await _whiteNoisePlayer.play(
        BytesSource(_whiteNoiseBytes, mimeType: 'audio/wav'),
      );
      if (mounted && !_disposed) setState(() => _whiteNoisePlaying = true);
    } catch (e) {
      if (mounted && !_disposed) {
        setState(() => _error = 'White noise tidak dapat diputar: $e');
      }
    }
  }

  Future<void> _stopWhiteNoise() async {
    try { await _whiteNoisePlayer.stop(); } catch (_) {}
    if (mounted) {
      setState(() => _whiteNoisePlaying = false);
    } else {
      _whiteNoisePlaying = false;
    }
  }

  void _changeWhiteNoiseVolume(double value) {
    setState(() => _whiteNoiseVolume = value);
    if (_whiteNoisePlaying) unawaited(_whiteNoisePlayer.setVolume(value));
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
    await _stopWhiteNoise();
    await _whiteNoisePlayer.dispose();
    await _expressionClassifier.close();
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
          const Positioned.fill(
            child: BatikKawungPattern(color: Color(0x117A2635)),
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
              _whiteNoiseCard(),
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
          'Deteksi visual melalui kamera depan atau belakang, dengan kotak wajah dan kerangka stikman.',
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
          Text(_preferredLensDirection == CameraLensDirection.front ? 'KAMERA DEPAN' : 'KAMERA BELAKANG',
            style: const TextStyle(color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1.1)),
          const SizedBox(height: 10),
          if (camera != null && camera.value.isInitialized && _running)
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: CameraPreview(
                camera,
                child: CustomPaint(
                  painter: _DetectionOverlayPainter(
                    points: _overlayPoints,
                    faceBounds: _faceBounds,
                    imageSize: _overlayImageSize,
                    rotation: _overlayRotation,
                    cameraLensDirection: _overlayLensDirection,
                  ),
                ),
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
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _starting || _switchingCamera || _videoRecording
                ? null
                : _openSpatialMatrix,
            icon: const Icon(Icons.view_in_ar),
            label: const Text('Buka SPATIAL MATRIX • DEPTH • POINT CLOUD'),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: !_running || _videoBusy
                    ? null
                    : (_videoRecording
                        ? () => _finishVideoRecording()
                        : _startVideoRecording),
                icon: Icon(_videoRecording
                    ? Icons.stop_circle_outlined
                    : Icons.fiber_manual_record),
                label: Text(_videoBusy
                    ? 'Memproses…'
                    : (_videoRecording ? 'Stop Record' : 'Record Video')),
                style: FilledButton.styleFrom(
                  backgroundColor: _videoRecording
                      ? const Color(0xFF9B3030)
                      : const Color(0xFF792637),
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              onPressed: !_running || _videoRecording
                  ? null
                  : () => _toggleNightMode(!_nightMode),
              icon: Icon(_nightMode ? Icons.nightlight : Icons.nightlight_outlined),
              tooltip: 'Night exposure mode',
            ),
          ]),
          if (_running && !_videoRecording && _maxExposureOffset > _minExposureOffset) ...[
            Row(children: [
              const Expanded(
                child: Text('NIGHT / EXPOSURE',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
              ),
              Text(_exposureOffset.toStringAsFixed(1) + ' EV',
                  style: const TextStyle(fontSize: 10)),
            ]),
            Slider(
              value: _exposureOffset.clamp(_minExposureOffset, _maxExposureOffset).toDouble(),
              min: _minExposureOffset,
              max: _maxExposureOffset,
              onChanged: _setCameraExposure,
            ),
          ],
          if (_lastVideoPath != null)
            Text(
              'Video terakhir: ${_lastVideoPath!.split(Platform.pathSeparator).last}',
              style: const TextStyle(fontSize: 10, color: Color(0xFF806F5C)),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _running && !_starting && !_switchingCamera && _canSwitchCamera && !_videoRecording
                ? _switchCamera
                : null,
            icon: const Icon(Icons.flip_camera_android),
            label: Text(_switchingCamera
                ? 'Mengganti kamera…'
                : _canSwitchCamera
                    ? 'Ganti kamera depan / belakang'
                    : 'Perangkat hanya menyediakan satu kamera'),
          ),
          const SizedBox(height: 6),
          Text(
            _running
              ? 'Kamera aktif • $_framesAnalysed frame dianalisis'
              : 'Kamera hanya aktif setelah Anda menekan tombol.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: Color(0xFF806F5C)),
          ),
          const SizedBox(height: 5),
          Text(
            _cameraFrameDiagnostics,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 9, color: Color(0xFF806F5C)),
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

  Widget _expressionCard() {
    final prediction = _expressionPrediction;
    return Card(
      color: const Color(0xFFFFFCF5),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('ANALISIS EKSPRESI WAJAH',
              style: TextStyle(color: Color(0xFF742737),
                  fontWeight: FontWeight.w900, letterSpacing: 1.0)),
            const SizedBox(height: 8),
            Text(_expressionModelStatus,
              style: const TextStyle(fontSize: 11, color: Color(0xFF806F5C))),
            const SizedBox(height: 12),
            if (prediction == null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2E7D2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _running
                      ? (_expressionClassifier.isReady
                          ? 'Wajah belum terdeteksi. Posisikan wajah di dalam bingkai kamera.'
                          : 'Kamera tetap berjalan. Klasifikasi ekspresi aktif setelah model berhasil dimuat.')
                      : 'Jalankan kamera untuk menganalisis ekspresi wajah.',
                  style: const TextStyle(fontSize: 12, height: 1.4),
                ),
              )
            else ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(prediction.top.emoji,
                    style: const TextStyle(fontSize: 38)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(prediction.top.displayName,
                          style: const TextStyle(fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF4A2025))),
                        Text(
                          'Probabilitas model: ${(prediction.top.probability * 100).round()}%',
                          style: const TextStyle(fontSize: 12,
                              color: Color(0xFF806F5C)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (prediction.isLowConfidence) ...[
                const SizedBox(height: 8),
                const Text(
                  'Hasil belum meyakinkan. Perbaiki pencahayaan, arahkan wajah ke kamera, dan kurangi gerakan.',
                  style: TextStyle(fontSize: 11, color: Color(0xFF8A5A16),
                      height: 1.4),
                ),
              ],
              const SizedBox(height: 14),
              for (final score in prediction.scores)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          SizedBox(width: 25,
                            child: Text(score.emoji,
                              style: const TextStyle(fontSize: 16))),
                          Expanded(
                            child: Text(score.displayName,
                              style: const TextStyle(fontSize: 11,
                                  fontWeight: FontWeight.w700)),
                          ),
                          Text('${(score.probability * 100).round()}%',
                            style: const TextStyle(fontSize: 11,
                                fontWeight: FontWeight.w800)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: score.probability.clamp(0.0, 1.0).toDouble(),
                          minHeight: 6,
                          color: const Color(0xFF762434),
                          backgroundColor: const Color(0xFFE2D2B7),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            const Divider(height: 20),
            const Text('INDIKATOR TAMBAHAN ML KIT',
              style: TextStyle(color: Color(0xFF742737),
                  fontSize: 10, fontWeight: FontWeight.w900,
                  letterSpacing: 0.8)),
            const SizedBox(height: 8),
            _signalRow('Sinyal senyum', _smileCue),
            const SizedBox(height: 6),
            _signalRow('Mata kiri', _eyeLabel(_leftEyeProbability)),
            const SizedBox(height: 6),
            _signalRow('Mata kanan', _eyeLabel(_rightEyeProbability)),
            const SizedBox(height: 10),
            const Text(
              'Model mengklasifikasikan pola ekspresi visual, bukan memastikan perasaan, niat, atau kondisi psikologis seseorang. Angka adalah probabilitas keluaran model dan belum dikalibrasi khusus untuk perangkat ini. Cahaya, sudut wajah, kacamata, oklusi, dan kualitas kamera dapat memengaruhi hasil.',
              style: TextStyle(fontSize: 10, height: 1.45,
                  color: Color(0xFF68543F)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _signalRow(String label, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 104,
        child: Text(label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
      ),
      Expanded(child: Text(value,
        style: const TextStyle(fontSize: 12, color: Color(0xFF4A2025)))),
    ],
  );


  Widget _whiteNoiseCard() => Card(
    color: const Color(0xFFF2E7D2),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('WHITE NOISE • AUDIO EKSPERIMEN',
            style: TextStyle(color: Color(0xFF742737),
              fontWeight: FontWeight.w900, letterSpacing: 0.6)),
          const SizedBox(height: 8),
          const Text(
            'Derau putih dibuat secara lokal untuk eksperimen audio. Pemutaran tidak memakai mikrofon, tidak merekam suara sekitar, tidak mendeteksi ucapan, dan tidak dapat memastikan adanya komunikasi atau kehadiran pihak lain.',
            style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Text(
              'Volume keluaran: ${(_whiteNoiseVolume * 100).round()}%',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
            Text(_whiteNoisePlaying ? 'Diputar' : 'Berhenti',
              style: const TextStyle(fontSize: 11, color: Color(0xFF806F5C))),
          ]),
          Slider(
            value: _whiteNoiseVolume, min: 0.02, max: 0.20, divisions: 18,
            label: '${(_whiteNoiseVolume * 100).round()}%',
            activeColor: const Color(0xFF762434),
            onChanged: _changeWhiteNoiseVolume,
          ),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _whiteNoisePlaying ? _stopWhiteNoise : _startWhiteNoise,
              icon: Icon(_whiteNoisePlaying
                  ? Icons.stop_circle_outlined : Icons.play_circle_outline),
              label: Text(_whiteNoisePlaying
                  ? 'Hentikan white noise' : 'Putar white noise'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF792637),
                foregroundColor: const Color(0xFFFFE8B1)),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Mulai dari volume rendah dan hentikan bila telinga tidak nyaman. Suara acak dapat terdengar seperti kata atau pola akibat persepsi pendengar; hal itu bukan bukti komunikasi.',
            style: TextStyle(fontSize: 10, height: 1.4, color: Color(0xFF806F5C)),
          ),
        ],
      ),
    ),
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
            'Analisis wajah dan pose berjalan di perangkat; frame analisis tidak diunggah otomatis. Kamera hanya menyimpan video ketika Anda menekan Record Video. Video disimpan lokal di folder privat PADMA_CAMERA, tanpa audio mikrofon. Hentikan kamera untuk mengakhiri sesi.',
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


class _DetectionOverlayPainter extends CustomPainter {
  const _DetectionOverlayPainter({
    required this.points,
    required this.faceBounds,
    required this.imageSize,
    required this.rotation,
    required this.cameraLensDirection,
  });
  final Map<String, ui.Offset> points;
  final Rect? faceBounds;
  final ui.Size? imageSize;
  final InputImageRotation? rotation;
  final CameraLensDirection? cameraLensDirection;

  static const List<(String, String)> bones = [
    ('nose', 'leftShoulder'), ('nose', 'rightShoulder'),
    ('leftShoulder', 'rightShoulder'),
    ('leftShoulder', 'leftElbow'), ('leftElbow', 'leftWrist'),
    ('rightShoulder', 'rightElbow'), ('rightElbow', 'rightWrist'),
    ('leftShoulder', 'leftHip'), ('rightShoulder', 'rightHip'),
    ('leftHip', 'rightHip'),
    ('leftHip', 'leftKnee'), ('leftKnee', 'leftAnkle'),
    ('leftAnkle', 'leftFoot'),
    ('rightHip', 'rightKnee'), ('rightKnee', 'rightAnkle'),
    ('rightAnkle', 'rightFoot'),
  ];

  ui.Offset? _map(ui.Offset point, Size canvasSize) {
    final sourceSize = imageSize;
    final sourceRotation = rotation;
    final lens = cameraLensDirection;
    if (sourceSize == null || sourceRotation == null || lens == null) {
      return null;
    }

    final double x;
    switch (sourceRotation) {
      case InputImageRotation.rotation90deg:
        x = point.dx * canvasSize.width / sourceSize.height;
        break;
      case InputImageRotation.rotation270deg:
        x = canvasSize.width -
            point.dx * canvasSize.width / sourceSize.height;
        break;
      case InputImageRotation.rotation0deg:
      case InputImageRotation.rotation180deg:
        x = lens == CameraLensDirection.back
            ? point.dx * canvasSize.width / sourceSize.width
            : canvasSize.width -
                point.dx * canvasSize.width / sourceSize.width;
        break;
    }

    final double y;
    switch (sourceRotation) {
      case InputImageRotation.rotation90deg:
      case InputImageRotation.rotation270deg:
        y = point.dy * canvasSize.height / sourceSize.width;
        break;
      case InputImageRotation.rotation0deg:
      case InputImageRotation.rotation180deg:
        y = point.dy * canvasSize.height / sourceSize.height;
        break;
    }
    return ui.Offset(x, y);
  }

  Rect? _mapFaceRect(Rect box, Size canvasSize) {
    final corners = [
      ui.Offset(box.left, box.top),
      ui.Offset(box.right, box.top),
      ui.Offset(box.left, box.bottom),
      ui.Offset(box.right, box.bottom),
    ].map((point) => _map(point, canvasSize)).whereType<ui.Offset>().toList();
    if (corners.length != 4) return null;
    final xs = corners.map((point) => point.dx);
    final ys = corners.map((point) => point.dy);
    return Rect.fromLTRB(
      xs.reduce((a, b) => a < b ? a : b),
      ys.reduce((a, b) => a < b ? a : b),
      xs.reduce((a, b) => a > b ? a : b),
      ys.reduce((a, b) => a > b ? a : b),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0xFFFFD36E)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final joint = Paint()..color = const Color(0xFFFFF2C6);
    for (final bone in bones) {
      final a = points[bone.$1];
      final b = points[bone.$2];
      final mappedA = a == null ? null : _map(a, size);
      final mappedB = b == null ? null : _map(b, size);
      if (mappedA != null && mappedB != null) {
        canvas.drawLine(mappedA, mappedB, line);
      }
    }
    for (final point in points.values) {
      final mapped = _map(point, size);
      if (mapped != null) canvas.drawCircle(mapped, 4, joint);
    }
    final nose = points['nose'];
    if (nose != null) {
      final mappedNose = _map(nose, size);
      if (mappedNose != null) canvas.drawCircle(mappedNose, 9, line);
    }
    final box = faceBounds;
    final rect = box == null ? null : _mapFaceRect(box, size);
    if (rect != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(8)),
        Paint()
          ..color = const Color(0xFF65E6A5)
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke,
      );
      final tag = Rect.fromLTWH(
          rect.left,
          (rect.top - 22).clamp(0.0, size.height - 20).toDouble(),
          52,
          20,
        );
      canvas.drawRRect(RRect.fromRectAndRadius(tag, const Radius.circular(4)),
          Paint()..color = const Color(0xCC153B2B));
      final label = TextPainter(
        text: const TextSpan(text: 'WAJAH', style: TextStyle(
          color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 48);
      label.paint(canvas, Offset(tag.left + 4, tag.top + 3));
    }
  }

  @override
  bool shouldRepaint(covariant _DetectionOverlayPainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.faceBounds != faceBounds ||
      oldDelegate.imageSize != imageSize ||
      oldDelegate.rotation != rotation ||
      oldDelegate.cameraLensDirection != cameraLensDirection;
}
