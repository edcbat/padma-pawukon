import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'package:tflite_flutter_gdx_plus/tflite_flutter_gdx_plus.dart';

/// Classifies visible facial-expression patterns only. This is not a mood,
/// personality, intent, health, identity, or paranormal detector.
class ExpressionScore {
  const ExpressionScore({
    required this.label,
    required this.displayName,
    required this.emoji,
    required this.probability,
  });

  final String label;
  final String displayName;
  final String emoji;
  final double probability;
}

class ExpressionPrediction {
  const ExpressionPrediction({
    required this.scores,
    required this.top,
    required this.isLowConfidence,
  });

  final List<ExpressionScore> scores;
  final ExpressionScore top;
  final bool isLowConfidence;
}

class ExpressionClassifier {
  static const String assetPath =
      'assets/models/emotiefflib_mobilenet_7.tflite';
  static const int inputSize = 224;
  static const List<String> labels = <String>[
    'angry', 'disgust', 'fear', 'happy', 'neutral', 'sad', 'surprise',
  ];
  static const Map<String, String> displayNames = <String, String>{
    'angry': 'Marah',
    'disgust': 'Jijik',
    'fear': 'Takut',
    'happy': 'Senang / Senyum',
    'neutral': 'Netral',
    'sad': 'Sedih',
    'surprise': 'Terkejut',
  };
  static const Map<String, String> emojis = <String, String>{
    'angry': '😠',
    'disgust': '🤢',
    'fear': '😨',
    'happy': '😊',
    'neutral': '😐',
    'sad': '😢',
    'surprise': '😲',
  };

  Interpreter? _interpreter;
  IsolateInterpreter? _worker;
  final List<List<double>> _recent = <List<double>>[];

  bool get isReady => _worker != null;

  Future<void> load() async {
    if (isReady) return;

    final interpreter = await Interpreter.fromAsset(
      assetPath,
      options: InterpreterOptions()..threads = 2,
    );
    interpreter.allocateTensors();

    final inputShape = interpreter.getInputTensors().first.shape;
    final outputShape = interpreter.getOutputTensors().first.shape;
    if (inputShape.length != 4 ||
        inputShape[0] != 1 ||
        inputShape[1] != inputSize ||
        inputShape[2] != inputSize ||
        inputShape[3] != 3 ||
        outputShape.isEmpty ||
        outputShape.last != labels.length) {
      interpreter.close();
      throw StateError(
        'Bentuk tensor model tidak sesuai. Input: $inputShape; output: $outputShape',
      );
    }

    try {
      final worker =
          await IsolateInterpreter.create(address: interpreter.address);
      _interpreter = interpreter;
      _worker = worker;
    } catch (_) {
      interpreter.close();
      rethrow;
    }
  }

  Future<ExpressionPrediction> predict({
    required CameraImage image,
    required Rect faceBounds,
    required InputImageRotation rotation,
  }) async {
    final worker = _worker;
    if (worker == null) {
      throw StateError('Model ekspresi belum dimuat.');
    }

    final input = _buildInput(image, faceBounds, rotation);
    final output = <List<double>>[
      List<double>.filled(labels.length, 0.0),
    ];
    await worker.run(input, output);

    final probabilities = _asProbabilities(output.first);
    _recent.add(probabilities);
    if (_recent.length > 3) _recent.removeAt(0);

    final smoothed = List<double>.filled(labels.length, 0.0);
    for (final frame in _recent) {
      for (var i = 0; i < labels.length; i++) {
        smoothed[i] += frame[i] / _recent.length;
      }
    }

    final scores = <ExpressionScore>[
      for (var i = 0; i < labels.length; i++)
        ExpressionScore(
          label: labels[i],
          displayName: displayNames[labels[i]]!,
          emoji: emojis[labels[i]]!,
          probability: smoothed[i],
        ),
    ]..sort((a, b) => b.probability.compareTo(a.probability));

    return ExpressionPrediction(
      scores: List<ExpressionScore>.unmodifiable(scores),
      top: scores.first,
      isLowConfidence: scores.first.probability < 0.35,
    );
  }

  void resetSmoothing() => _recent.clear();

  Future<void> close() async {
    final worker = _worker;
    _worker = null;
    if (worker != null) await worker.close();
    _interpreter?.close();
    _interpreter = null;
    _recent.clear();
  }

  List<double> _asProbabilities(List<double> raw) {
    final values = raw
        .take(labels.length)
        .map((value) => value.isFinite ? value : 0.0)
        .toList(growable: false);
    if (values.length != labels.length) {
      throw StateError('Model tidak mengembalikan tujuh kelas ekspresi.');
    }

    final sum = values.fold<double>(0.0, (a, b) => a + b);
    final hasNegative = values.any((value) => value < 0);
    if (hasNegative || sum <= 0 || (sum - 1.0).abs() > 0.08) {
      final maxValue = values.reduce((a, b) => a > b ? a : b);
      final exps = values.map((value) => math.exp(value - maxValue)).toList();
      final expSum = exps.fold<double>(0.0, (a, b) => a + b);
      if (!expSum.isFinite || expSum <= 0) {
        return List<double>.filled(labels.length, 1.0 / labels.length);
      }
      return exps.map((value) => value / expSum).toList(growable: false);
    }
    return values.map((value) => value / sum).toList(growable: false);
  }

  /// ML Kit reports face bounds in the rotation-corrected image coordinate
  /// space. CameraImage planes remain in sensor/native orientation, so map
  /// the rectangle back before sampling YUV pixels.
  static Rect mapFaceBoundsToRawImage({
    required Rect faceBounds,
    required int imageWidth,
    required int imageHeight,
    required InputImageRotation rotation,
  }) {
    final Rect mapped;
    switch (rotation) {
      case InputImageRotation.rotation0deg:
        mapped = faceBounds;
        break;
      case InputImageRotation.rotation90deg:
        mapped = Rect.fromLTRB(
          faceBounds.top,
          imageHeight - faceBounds.right,
          faceBounds.bottom,
          imageHeight - faceBounds.left,
        );
        break;
      case InputImageRotation.rotation180deg:
        mapped = Rect.fromLTRB(
          imageWidth - faceBounds.right,
          imageHeight - faceBounds.bottom,
          imageWidth - faceBounds.left,
          imageHeight - faceBounds.top,
        );
        break;
      case InputImageRotation.rotation270deg:
        mapped = Rect.fromLTRB(
          imageWidth - faceBounds.bottom,
          faceBounds.left,
          imageWidth - faceBounds.top,
          faceBounds.right,
        );
        break;
    }
    final left = mapped.left.clamp(0.0, imageWidth.toDouble()).toDouble();
    final top = mapped.top.clamp(0.0, imageHeight.toDouble()).toDouble();
    final right = mapped.right.clamp(0.0, imageWidth.toDouble()).toDouble();
    final bottom = mapped.bottom.clamp(0.0, imageHeight.toDouble()).toDouble();
    if (right <= left || bottom <= top) {
      throw StateError('Area wajah berada di luar frame kamera.');
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  List<List<List<List<double>>>> _buildInput(
    CameraImage image,
    Rect faceBounds,
    InputImageRotation rotation,
  ) {
    if (image.planes.length < 3) {
      throw StateError('Format kamera bukan YUV420 tiga-plane.');
    }

    final width = image.width;
    final height = image.height;
    final rawFaceBounds = mapFaceBoundsToRawImage(
      faceBounds: faceBounds,
      imageWidth: width,
      imageHeight: height,
      rotation: rotation,
    );
    // Match the upstream model's face crop policy: trim about 10% from each
    // edge so background pixels do not dominate the face input.
    final insetX = rawFaceBounds.width * 0.10;
    final insetY = rawFaceBounds.height * 0.10;
    final left = (rawFaceBounds.left + insetX).floor().clamp(0, width - 1).toInt();
    final top = (rawFaceBounds.top + insetY).floor().clamp(0, height - 1).toInt();
    final right =
        (rawFaceBounds.right - insetX).ceil().clamp(left + 1, width).toInt();
    final bottom =
        (rawFaceBounds.bottom - insetY).ceil().clamp(top + 1, height).toInt();
    final cropWidth = math.max(1, right - left);
    final cropHeight = math.max(1, bottom - top);

    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    final pixels = List<List<List<double>>>.generate(
      inputSize,
      (targetY) => List<List<double>>.generate(inputSize, (targetX) {
        final sourceX =
            (left + targetX * cropWidth ~/ inputSize).clamp(0, width - 1).toInt();
        final sourceY =
            (top + targetY * cropHeight ~/ inputSize).clamp(0, height - 1).toInt();

        final yIndex = sourceY * yPlane.bytesPerRow +
            sourceX * (yPlane.bytesPerPixel ?? 1);
        final chromaX = sourceX ~/ 2;
        final chromaY = sourceY ~/ 2;
        final uIndex = chromaY * uPlane.bytesPerRow +
            chromaX * (uPlane.bytesPerPixel ?? 1);
        final vIndex = chromaY * vPlane.bytesPerRow +
            chromaX * (vPlane.bytesPerPixel ?? 1);

        final yValue = yPlane.bytes[yIndex].toDouble();
        final uValue = uPlane.bytes[uIndex].toDouble() - 128.0;
        final vValue = vPlane.bytes[vIndex].toDouble() - 128.0;
        final c = math.max(0.0, yValue - 16.0);

        final red = (1.164 * c + 1.596 * vValue).clamp(0.0, 255.0).toDouble();
        final green = (1.164 * c - 0.392 * uValue - 0.813 * vValue)
            .clamp(0.0, 255.0).toDouble();
        final blue = (1.164 * c + 2.017 * uValue).clamp(0.0, 255.0).toDouble();
        return <double>[red, green, blue];
      }),
    );

    // The upstream model uses [1, 224, 224, 3] RGB float values in 0..255.
    return <List<List<List<double>>>>[pixels];
  }
}
