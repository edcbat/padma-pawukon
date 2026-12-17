import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'package:padma_pawukon/services/expression_classifier.dart';

void main() {
  group('ExpressionClassifier face crop coordinates', () {
    test('keeps bounds unchanged at zero-degree rotation', () {
      final result = ExpressionClassifier.mapFaceBoundsToRawImage(
        faceBounds: const Rect.fromLTRB(40, 50, 140, 170),
        imageWidth: 640,
        imageHeight: 480,
        rotation: InputImageRotation.rotation0deg,
      );
      expect(result, const Rect.fromLTRB(40, 50, 140, 170));
    });

    test('maps upright bounds back to raw sensor coordinates at 90 degrees', () {
      final result = ExpressionClassifier.mapFaceBoundsToRawImage(
        faceBounds: const Rect.fromLTRB(100, 200, 200, 400),
        imageWidth: 640,
        imageHeight: 480,
        rotation: InputImageRotation.rotation90deg,
      );
      expect(result, const Rect.fromLTRB(200, 280, 400, 380));
    });

    test('maps upright bounds back to raw sensor coordinates at 180 degrees', () {
      final result = ExpressionClassifier.mapFaceBoundsToRawImage(
        faceBounds: const Rect.fromLTRB(100, 100, 220, 260),
        imageWidth: 640,
        imageHeight: 480,
        rotation: InputImageRotation.rotation180deg,
      );
      expect(result, const Rect.fromLTRB(420, 220, 540, 380));
    });

    test('maps upright bounds back to raw sensor coordinates at 270 degrees', () {
      final result = ExpressionClassifier.mapFaceBoundsToRawImage(
        faceBounds: const Rect.fromLTRB(100, 200, 200, 400),
        imageWidth: 640,
        imageHeight: 480,
        rotation: InputImageRotation.rotation270deg,
      );
      expect(result, const Rect.fromLTRB(240, 100, 440, 200));
    });

    test('rejects a face box outside the camera frame', () {
      expect(
        () => ExpressionClassifier.mapFaceBoundsToRawImage(
          faceBounds: const Rect.fromLTRB(800, 800, 900, 900),
          imageWidth: 640,
          imageHeight: 480,
          rotation: InputImageRotation.rotation0deg,
        ),
        throwsStateError,
      );
    });
  });
}
