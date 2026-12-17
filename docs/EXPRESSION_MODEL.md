# PADMA PAWUKON — expression model

PADMA PAWUKON 0.7.0+9 adds an on-device seven-class facial-expression model
for visible expression patterns: angry, disgust, fear, happy, neutral, sad,
and surprise.

## Model source and license

Model file: `emotiefflib_mobilenet_7.tflite`  
Upstream: https://github.com/Salman-Arabi/facial-expression-recognition  
The upstream project identifies the EmotiEffLib MobileNet model as Apache-2.0.
The LiteRT/TFLite Flutter runtime dependency is separately licensed Apache-2.0.

The CI workflow downloads the model from the upstream repository and bundles it
into the APK. Once installed, expression inference does not require internet.

## Important limitations

The model classifies visible facial-expression patterns. It does not establish
a person's actual mood, intent, truthfulness, health, identity, or paranormal
state. Probability scores are model outputs, not calibrated clinical measures.
Lighting, face angle, occlusion, camera quality, demographic representation,
and motion blur may affect results.

The upstream calibration file is not included in this mobile build, so scores
are labelled as model probabilities and must not be presented as calibrated
confidence or ground-truth emotion.
