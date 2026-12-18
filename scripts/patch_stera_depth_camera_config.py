#!/usr/bin/env python3
"""Prefer a 30 FPS ARCore camera configuration that actually supports Depth.

The published stera_recorder package chooses the resolution closest to 1080p
before checking Depth. ARCore documents Depth support as dependent on the
selected camera configuration. This build-time patch tests every 30 FPS
candidate while the newly-created session is still paused, then selects the
best-resolution Depth-capable candidate. If none supports Depth, the package
keeps its normal RGB/IMU fallback path.
"""
from pathlib import Path
import os
import sys

RELATIVE = Path(
    "android/src/main/kotlin/open/fpvlabs/stera/ar_recorder/session/ArSessionManagerImpl.kt"
)
PUB_CACHE = Path(os.environ.get("PUB_CACHE", Path.home() / ".pub-cache"))
candidates = list(PUB_CACHE.glob(f"hosted/pub.dev/stera_recorder-*/{RELATIVE.as_posix()}"))
if not candidates:
    candidates = list(PUB_CACHE.glob(f"git/*/packages/stera_recorder/{RELATIVE.as_posix()}"))
if len(candidates) != 1:
    raise SystemExit(
        "Expected exactly one resolved stera_recorder ArSessionManagerImpl.kt; "
        f"found {len(candidates)} under {PUB_CACHE}. Refusing to guess."
    )

path = candidates[0]
source = path.read_text(encoding="utf-8")
old = '''val supportedConfigs = sessionInstance.getSupportedCameraConfigs(fpsFilter)
            if (supportedConfigs.isNotEmpty()) {
                val bestConfig = supportedConfigs.minWithOrNull(
                    compareBy<CameraConfig> {
                        val size = it.imageSize
                        kotlin.math.abs(size.width - TARGET_SENSOR_WIDTH) +
                            kotlin.math.abs(size.height - TARGET_SENSOR_HEIGHT)
                    }.thenByDescending { config ->
                        val size = config.imageSize
                        size.width * size.height
                    }
                ) ?: supportedConfigs.first()
                sessionInstance.cameraConfig = bestConfig
                val imageSize = sessionInstance.cameraConfig.imageSize
                selectedCameraResolution = "${imageSize.width}x${imageSize.height}"
                println("✅ Selected 30 FPS camera config: ${imageSize.width}x${imageSize.height}")
            } else {
                val fallbackConfig = sessionInstance.cameraConfig
                val fallbackSize = fallbackConfig.imageSize
                selectedCameraResolution = "${fallbackSize.width}x${fallbackSize.height}"
                println("⚠️ 30 FPS camera config unavailable, using fallback: ${fallbackSize.width}x${fallbackSize.height}")
            }'''
new = '''val supportedConfigs = sessionInstance.getSupportedCameraConfigs(fpsFilter)
            if (supportedConfigs.isNotEmpty()) {
                val cameraConfigPreference = compareBy<CameraConfig> {
                    val size = it.imageSize
                    kotlin.math.abs(size.width - TARGET_SENSOR_WIDTH) +
                        kotlin.math.abs(size.height - TARGET_SENSOR_HEIGHT)
                }.thenByDescending { config ->
                    val size = config.imageSize
                    size.width * size.height
                }

                // Session is still paused here, so ARCore permits trying each
                // supported camera configuration before choosing the final one.
                val depthCapableConfigs = supportedConfigs.filter { candidate ->
                    try {
                        sessionInstance.cameraConfig = candidate
                        sessionInstance.isDepthModeSupported(Config.DepthMode.AUTOMATIC)
                    } catch (error: Exception) {
                        println("⚠️ Depth capability check failed for ${candidate.imageSize}: ${error.message}")
                        false
                    }
                }

                val bestConfig = (
                    depthCapableConfigs.minWithOrNull(cameraConfigPreference)
                        ?: supportedConfigs.minWithOrNull(cameraConfigPreference)
                        ?: supportedConfigs.first()
                    )
                sessionInstance.cameraConfig = bestConfig
                val selectedDepthSupported =
                    sessionInstance.isDepthModeSupported(Config.DepthMode.AUTOMATIC)
                val imageSize = sessionInstance.cameraConfig.imageSize
                selectedCameraResolution = "${imageSize.width}x${imageSize.height}"
                println(
                    "✅ Selected 30 FPS camera config: ${imageSize.width}x${imageSize.height}; " +
                        "depthSupported=$selectedDepthSupported; " +
                        "depthCapableConfigs=${depthCapableConfigs.size}/${supportedConfigs.size}"
                )
            } else {
                val fallbackConfig = sessionInstance.cameraConfig
                val fallbackSize = fallbackConfig.imageSize
                selectedCameraResolution = "${fallbackSize.width}x${fallbackSize.height}"
                println("⚠️ 30 FPS camera config unavailable, using fallback: ${fallbackSize.width}x${fallbackSize.height}")
            }'''
if old not in source:
    if "depthCapableConfigs" in source:
        print(f"Depth-aware camera selection already present in {path}")
        sys.exit(0)
    raise SystemExit(
        f"Could not find the expected stera_recorder 30 FPS selection block in {path}. "
        "The package changed; refusing to apply a speculative patch."
    )

path.write_text(source.replace(old, new, 1), encoding="utf-8")
print(f"Patched {path}: Depth-capable 30 FPS camera configs are preferred.")
