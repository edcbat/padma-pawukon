#!/usr/bin/env python3
"""Add throttled ARCore preview/GL diagnostics to the resolved Stera plugin."""
from pathlib import Path
import os

root = Path(os.environ.get("PUB_CACHE", Path.home() / ".pub-cache"))
relative = Path("android/src/main/kotlin/open/fpvlabs/stera/ar_recorder")
egl_candidates = list(root.glob(f"hosted/pub.dev/stera_recorder-*/{relative.as_posix()}/encoding/EglManagerImpl.kt"))
rec_candidates = list(root.glob(f"hosted/pub.dev/stera_recorder-*/{relative.as_posix()}/ArRecorderImpl.kt"))
if len(egl_candidates) != 1 or len(rec_candidates) != 1:
    raise SystemExit(
        "Expected exactly one resolved Stera EglManagerImpl.kt and ArRecorderImpl.kt; "
        f"found EGL={len(egl_candidates)}, recorder={len(rec_candidates)}. Refusing to guess."
    )

egl_path, recorder_path = egl_candidates[0], rec_candidates[0]
egl = egl_path.read_text(encoding="utf-8")
if "PADMA_PREVIEW_EGL" not in egl:
    current = "        // Make window surface current\n        EGL14.eglMakeCurrent(eglDisplay, windowSurface, windowSurface, eglContext)"
    replacement = '''        // PADMA_PREVIEW_EGL: validate the producer surface before drawing.
        if (viewportWidth <= 0 || viewportHeight <= 0 || cameraTextureId == 0 || program == 0) {
            return
        }
        val currentOk = EGL14.eglMakeCurrent(eglDisplay, windowSurface, windowSurface, eglContext)
        if (!currentOk) {
            val error = EGL14.eglGetError()
            println("❌ PADMA_PREVIEW_EGL makeCurrent failed: 0x${Integer.toHexString(error)}")
            return
        }'''
    if current not in egl:
        raise SystemExit(f"Could not locate EGL makeCurrent block in {egl_path}")
    egl = egl.replace(current, replacement, 1)

    swap = "        // Swap buffers - this makes the frame available to Flutter's SurfaceTexture\n        EGL14.eglSwapBuffers(eglDisplay, windowSurface)"
    swap_replacement = '''        // Swap buffers - this makes the frame available to Flutter's SurfaceTexture
        if (!EGL14.eglSwapBuffers(eglDisplay, windowSurface)) {
            val error = EGL14.eglGetError()
            println("❌ PADMA_PREVIEW_EGL swapBuffers failed: 0x${Integer.toHexString(error)}")
        }'''
    if swap not in egl:
        raise SystemExit(f"Could not locate EGL swapBuffers block in {egl_path}")
    egl = egl.replace(swap, swap_replacement, 1)
    egl_path.write_text(egl, encoding="utf-8")
    print(f"Patched EGL preview diagnostics in {egl_path}")
else:
    print(f"EGL preview diagnostics already present in {egl_path}")

recorder = recorder_path.read_text(encoding="utf-8")
if "PADMA_ARCORE_FRAME_HEARTBEAT" not in recorder:
    anchor = "                renderFrame(frame, camera)\n"
    replacement = '''                renderFrame(frame, camera)
                // Throttled heartbeat: distinguishes camera/render flow from recording frame count.
                val heartbeatNow = SystemClock.elapsedRealtime()
                if (heartbeatNow - padmaLastPreviewHeartbeatMs >= 1000L) {
                    val elapsed = (heartbeatNow - padmaLastPreviewHeartbeatMs).coerceAtLeast(1L)
                    val fps = (padmaPreviewFramesSinceHeartbeat * 1000L) / elapsed
                    println(
                        "PADMA_ARCORE_FRAME_HEARTBEAT fps=$fps " +
                            "tracking=${camera.trackingState} " +
                            "depthSupported=${sessionManager.isDepthSupported} " +
                            "textureId=${flutterTexture?.id()} " +
                            "preview=${previewWidth}x${previewHeight}"
                    )
                    padmaPreviewFramesSinceHeartbeat = 0L
                    padmaLastPreviewHeartbeatMs = heartbeatNow
                }
                padmaPreviewFramesSinceHeartbeat++
'''
    # Place the counters on the recorder class, immediately before the frame loop.
    field_anchor = "    private fun runFrameLoop() {\n"
    fields = '''    // PADMA_ARCORE_FRAME_HEARTBEAT: live camera frame cadence, independent of recording.
    private var padmaPreviewFramesSinceHeartbeat: Long = 0L
    private var padmaLastPreviewHeartbeatMs: Long = SystemClock.elapsedRealtime()

'''
    if field_anchor not in recorder:
        raise SystemExit(f"Could not find runFrameLoop in {recorder_path}")
    recorder = recorder.replace(field_anchor, fields + field_anchor, 1)
    if anchor not in recorder:
        raise SystemExit(f"Could not locate renderFrame call in {recorder_path}")
    recorder = recorder.replace(anchor, replacement, 1)
    recorder_path.write_text(recorder, encoding="utf-8")
    print(f"Patched ARCore frame heartbeat in {recorder_path}")
else:
    print(f"ARCore frame heartbeat already present in {recorder_path}")
