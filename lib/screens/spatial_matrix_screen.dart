import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:stera_recorder/stera_recorder.dart';

import '../services/camera_resource_lock.dart';

class _PadmaRecorderPermissions implements RecorderPermissions {
  const _PadmaRecorderPermissions();

  @override
  Future<bool> isCameraPermissionGranted() async =>
      (await Permission.camera.status).isGranted;

  @override
  Future<bool> openSettings() => openAppSettings();
}

/// Real ARCore capture screen. The native recorder writes RGB, depth,
/// point-cloud and IMU data into an MCAP dataset. The preview remains
/// the camera texture; no synthetic LiDAR/point-cloud overlay is drawn here.
class SpatialMatrixScreen extends StatefulWidget {
  const SpatialMatrixScreen({super.key});

  @override
  State<SpatialMatrixScreen> createState() => _SpatialMatrixScreenState();
}

class _SpatialMatrixScreenState extends State<SpatialMatrixScreen>
    with WidgetsBindingObserver {
  late final ArRecorderProvider _recorder = ArRecorderProvider(
    preferences: InMemoryRecorderPreferences(),
    permissions: const _PadmaRecorderPermissions(),
  );

  bool _initializing = true;
  bool _initializationRunning = false;
  bool _busy = false;
  bool _closing = false;
  bool _allowPop = false;
  Future<void>? _initializationOperation;
  Future<void>? _shutdownOperation;
  CameraResourceLease? _cameraLease;
  String? _error;
  String? _lastOutputDirectory;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _recorder.addListener(_refresh);
    _initializationOperation = _initialize();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // Do not leave ARCore holding the camera while PADMA is backgrounded.
      unawaited(_closeAndPop());
    }
  }

  Future<void> _initialize() async {
    if (_initializationRunning) return;
    _initializationRunning = true;
    if (mounted) {
      setState(() {
        _initializing = true;
        _error = null;
      });
    }
    try {
      _cameraLease ??= await CameraResourceLock.instance.acquire('PADMA Spatial Matrix / ARCore');
      if (!mounted || _closing) return;
      final permission = await Permission.camera.request();
      if (!permission.isGranted) {
        throw StateError('Izin kamera diperlukan untuk memulai ARCore.');
      }
      _recorder.loadPersistedToggles();
      // Record real AR sensor channels. This is ARCore depth-from-motion,
      // not a hardware LiDAR claim.
      _recorder.recordRgb = true;
      _recorder.recordDepth = true;
      _recorder.recordPointCloud = true;
      // The current Android ARCore plugin records depth and point cloud, but
      // does not implement reconstructed mesh output on Android.
      _recorder.recordMesh = false;
      _recorder.recordImu = true;
      _recorder.enableInertialDerived = true;
      _recorder.enableVoiceCommands = false;
      _recorder.enableAudioCues = false;
      _recorder.rgbHz = 15;
      _recorder.depthHz = 15;
      _recorder.pointCloudHz = 15;
      _recorder.imuHz = 50;
      await _recorder.initializeSession();
      if (!mounted) return;
      // Depth capability is refreshed asynchronously by the native status
      // poll; final capture-channel selection happens when recording starts.
      if (_recorder.state.name == 'error') {
        throw StateError(_recorder.errorMessage ?? 'ARCore gagal dimulai.');
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      _initializationRunning = false;
      if (mounted) setState(() => _initializing = false);
    }
  }

  Future<void> _startRecording() async {
    if (_busy || _closing || _recorder.isRecording) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Read depth support after the native session poll reaches READY.
      // Enable Depth only when this actual selected ARCore camera config supports it.
      _recorder.recordDepth = _recorder.depthSupported;
      _recorder.recordPointCloud = true;
      _recorder.recordRgb = true;
      _recorder.recordImu = true;
      // No depth capability must not block RGB + point-cloud + IMU fallback.
      await _recorder.startRecording();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stopRecording() async {
    if (_busy || !_recorder.isRecording) return;
    setState(() => _busy = true);
    try {
      await _recorder.stopRecording();
      _lastOutputDirectory = _recorder.outputDirectory;
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareDataset() async {
    final path = _lastOutputDirectory;
    if (path == null) return;
    try {
      final directory = Directory(path);
      if (!await directory.exists()) {
        throw StateError('Folder hasil pemindaian tidak ditemukan.');
      }
      final files = <XFile>[];
      await for (final entity in directory.list(recursive: true)) {
        if (entity is File) files.add(XFile(entity.path));
      }
      if (files.isEmpty) throw StateError('Tidak ada file dataset untuk dibagikan.');
      await Share.shareXFiles(
        files,
        subject: 'PADMA Spatial Matrix dataset',
        text: 'Dataset RGB, depth, point cloud dan IMU dari sesi ARCore.',
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Ekspor dataset gagal: $error');
      }
    }
  }

  Future<void> _shutdown() {
    return _shutdownOperation ??= _shutdownImpl();
  }

  Future<void> _shutdownImpl() async {
    // Wait for any in-flight initialization before disposing native resources.
    final initialization = _initializationOperation;
    if (initialization != null) {
      try {
        await initialization;
      } catch (_) {}
    }
    try {
      await _recorder.shutdownSessionForPageExit();
    } catch (error) {
      debugPrint('[PADMA_ARCORE_SHUTDOWN] $error');
    } finally {
      _recorder.dispose();
      final lease = _cameraLease;
      _cameraLease = null;
      await lease?.release();
    }
  }

  Future<void> _closeAndPop() async {
    if (_closing) return;
    setState(() => _closing = true);
    try {
      if (_recorder.isRecording) await _stopRecording();
      await _shutdown();
    } finally {
      if (mounted) {
        setState(() => _allowPop = true);
        Navigator.of(context).pop();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recorder.removeListener(_refresh);
    unawaited(_shutdown());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textureId = _recorder.textureId;
    final width = _recorder.previewWidth;
    final height = _recorder.previewHeight;
    final ratio = width != null && height != null && height > 0
        ? width / height
        : 16 / 9;

    return PopScope<void>(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_closeAndPop());
      },
      child: Scaffold(
      backgroundColor: const Color(0xFF07110D),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Tutup Spatial Matrix dan lepaskan kamera',
          onPressed: _closing ? null : _closeAndPop,
        ),
        title: const Text('PADMA SPATIAL MATRIX'),
        backgroundColor: const Color(0xFF101D17),
        foregroundColor: const Color(0xFFB5F0C2),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF11251B),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF315D43)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ARCORE • DEPTH FROM MOTION',
                    style: TextStyle(
                      color: Color(0xFF9BE8AF),
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    )),
                const SizedBox(height: 6),
                Text(
                  _initializing
                      ? 'Menyiapkan sesi kamera dan pemetaan kedalaman…'
                      : 'Status: ${_recorder.state.name} • tracking: ${_recorder.trackingState.label}',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
                const SizedBox(height: 5),
                Text(
                  _recorder.depthSupported
                      ? 'Mode: RGB + DEPTH + POINT CLOUD + IMU'
                      : 'Mode fallback: RGB + POINT CLOUD + IMU • tanpa Depth',
                  style: TextStyle(
                    color: _recorder.depthSupported
                        ? const Color(0xFF9BE8AF)
                        : const Color(0xFFFFC078),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Texture: ${textureId ?? "belum tersedia"} • Preview: ${width ?? 0}×${height ?? 0}',
                  style: const TextStyle(color: Colors.white54, fontSize: 10),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: ratio,
              child: Container(
                color: const Color(0xFF101A14),
                alignment: Alignment.center,
                child: textureId == null
                    ? Text(
                        _error ?? (_initializing
                            ? 'Menginisialisasi ARCore…'
                            : 'Preview ARCore belum tersedia'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70),
                      )
                    : Texture(textureId: textureId),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: const [
              _DataChip(label: 'RGB', detail: '15 Hz'),
              _DataChip(label: 'DEPTH', detail: '15 Hz'),
              _DataChip(label: 'POINT CLOUD', detail: '15 Hz'),
              _DataChip(label: 'IMU', detail: '50 Hz'),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF102017),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF315D43)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('REKAM DATA SPASIAL',
                    style: TextStyle(
                      color: Color(0xFF9BE8AF),
                      fontWeight: FontWeight.w900,
                    )),
                const SizedBox(height: 9),
                Text(
                  'Durasi: ${_recorder.recordingDuration.inSeconds} dtk'
                  '   •   Frame terekam: ${_recorder.frameCount ?? 0}',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _initializing || _busy || _closing ||
                            _recorder.state.name == 'error'
                        ? null
                        : (_recorder.isRecording
                            ? _stopRecording
                            : _startRecording),
                    icon: Icon(_recorder.isRecording
                        ? Icons.stop_circle_outlined
                        : Icons.fiber_manual_record),
                    label: Text(_busy
                        ? 'Memproses…'
                        : (_recorder.isRecording
                            ? 'Hentikan & simpan dataset'
                            : 'Mulai rekam MATRIX / DEPTH')),
                    style: FilledButton.styleFrom(
                      backgroundColor: _recorder.isRecording
                          ? const Color(0xFF9B3030)
                          : const Color(0xFF287448),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                if (_lastOutputDirectory != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Dataset tersimpan di: $_lastOutputDirectory',
                    style: const TextStyle(color: Colors.white60, fontSize: 10),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: _shareDataset,
                    icon: const Icon(Icons.ios_share),
                    label: const Text('Bagikan dataset spasial'),
                  ),
                ],
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF402020),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_error!,
                      style: const TextStyle(color: Color(0xFFFFC3B5))),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _initializing ? null : _initialize,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba lagi inisialisasi ARCore'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          const Text(
            'Catatan: Google Play Services for AR perlu tersedia/terpasang. Bila Android meminta pemasangan atau pembaruan layanan AR, selesaikan sekali lalu tekan Coba lagi. Setelah siap, pemetaan berjalan di perangkat. Petunjuk: gerakkan ponsel perlahan ke kiri/kanan dan mendekat/menjauh. ARCore menghitung kedalaman dari beberapa sudut kamera; data terbaik biasanya diperoleh pada jarak sekitar 0,5–5 meter dan pada permukaan yang memiliki tekstur. Layar preview ini menampilkan kamera asli, bukan overlay titik/mesh. Android plugin merekam depth, point cloud dan IMU; rekonstruksi mesh tidak didukung pada build Android ini. Data direkam untuk analisis lanjutan.',
            style: TextStyle(color: Colors.white60, fontSize: 10, height: 1.45),
          ),
        ],
      ),
      ),
    );
  }
}

class _DataChip extends StatelessWidget {
  const _DataChip({required this.label, required this.detail});

  final String label;
  final String detail;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF1A3325),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF426B50)),
        ),
        child: Text('$label • $detail',
            style: const TextStyle(
                color: Color(0xFFB5F0C2),
                fontSize: 9,
                fontWeight: FontWeight.w800)),
      );
}
