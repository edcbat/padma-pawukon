import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../services/evp_session_log.dart';
import '../services/radio_browser_service.dart';
import '../services/white_noise_generator.dart';

const MethodChannel evpChannel =
    MethodChannel('id.padmaproject.padma_pawukon/evp');

class EvpLabScreen extends StatefulWidget {
  const EvpLabScreen({super.key});

  @override
  State<EvpLabScreen> createState() => _EvpLabScreenState();
}

class _EvpLabScreenState extends State<EvpLabScreen>
    with WidgetsBindingObserver {
  final EvpSessionLog _log = EvpSessionLog();

  StreamSubscription<AccelerometerEvent>? _accelerometerSub;
  StreamSubscription<GyroscopeEvent>? _gyroscopeSub;
  StreamSubscription<MagnetometerEvent>? _magnetometerSub;
  Timer? _timer;

  AccelerometerEvent? _accelerometer;
  GyroscopeEvent? _gyroscope;
  MagnetometerEvent? _magnetometer;
  final Map<String, DateTime> _lastLogged = <String, DateTime>{};

  DateTime? _sessionStartedAt;
  Duration _elapsed = Duration.zero;
  String? _audioPath;
  String? _csvPath;
  String? _error;
  bool _sessionActive = false;
  bool _recording = false;
  bool _recordingBusy = false;
  final RadioBrowserService _radioBrowser = RadioBrowserService();
  final AudioPlayer _spiritPlayer = AudioPlayer();
  final AudioPlayer _spiritNoisePlayer = AudioPlayer();
  late final Uint8List _spiritNoiseBytes =
      WhiteNoiseGenerator.createWav(durationSeconds: 3);
  final List<RadioStation> _spiritStations = <RadioStation>[];
  final List<String> _spiritHistory = <String>[];
  Timer? _spiritScanTimer;
  int _spiritStationIndex = -1;
  double _spiritIntervalSeconds = 4.0;
  double _spiritVolume = 0.75;
  double _spiritNoiseVolume = 0.04;
  RadioStation? _currentSpiritStation;
  String _spiritStatus = 'Belum memuat stasiun internet radio';
  bool _spiritLoading = false;
  bool _spiritScanning = false;
  bool _spiritNoiseEnabled = false;
  bool _spiritSwitching = false;
  int _spiritScanGeneration = 0;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A system permission sheet can briefly make an Activity inactive. Do not
    // terminate the session until Android actually backgrounds the app.
    final isBackgrounded = state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached;
    if (isBackgrounded) {
      unawaited(_stopSpiritBox());
      if (_sessionActive) unawaited(_stopSession());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _spiritScanTimer?.cancel();
    unawaited(_cleanup());
    unawaited(_spiritPlayer.dispose());
    unawaited(_spiritNoisePlayer.dispose());
    super.dispose();
  }

  Future<void> _cleanup() async {
    await _cancelSensors();
    try {
      if (_recording) {
        await evpChannel.invokeMethod<String>('stopMicrophoneRecording');
      }
    } catch (_) {}
  }


  Future<void> _openSamsungRadio() async {
    if (!Platform.isAndroid) {
      _showMessage('Radio Samsung hanya tersedia pada Android.');
      return;
    }
    try {
      final installed =
          await evpChannel.invokeMethod<bool>('isSamsungRadioInstalled') ??
              false;
      if (!installed) {
        _showMessage('Aplikasi Radio Samsung tidak ditemukan pada perangkat.');
        return;
      }
      final opened =
          await evpChannel.invokeMethod<bool>('openSamsungRadio') ?? false;
      if (!opened) _showMessage('Radio Samsung tidak dapat dibuka.');
    } catch (error) {
      _showMessage('Gagal membuka Radio Samsung: $error');
    }
  }

  Future<void> _loadSpiritStations() async {
    if (_spiritLoading) return;
    setState(() {
      _spiritLoading = true;
      _spiritStatus = 'Mengambil daftar live internet radio…';
    });
    try {
      final loaded = await _radioBrowser.searchStations(limit: 80);
      loaded.shuffle();
      if (!mounted) return;
      setState(() {
        _spiritStations
          ..clear()
          ..addAll(loaded);
        _spiritStationIndex = -1;
        _spiritStatus = '${loaded.length} stream HTTPS siap dipindai';
      });
    } catch (error) {
      if (mounted) {
        setState(() => _spiritStatus = 'Gagal memuat radio: $error');
      }
    } finally {
      if (mounted) setState(() => _spiritLoading = false);
    }
  }

  Future<void> _startSpiritBox() async {
    if (_spiritScanning) return;
    // Capture the request before loading the directory so Stop also cancels
    // a start operation that is still waiting for the station catalogue.
    final generation = ++_spiritScanGeneration;
    if (_spiritStations.length < 3) {
      await _loadSpiritStations();
    }
    if (!mounted ||
        generation != _spiritScanGeneration ||
        _spiritStations.isEmpty) return;

    setState(() {
      _spiritScanning = true;
      _spiritStatus = 'Memulai pemindaian stream…';
    });
    try {
      await _spiritPlayer.setReleaseMode(ReleaseMode.stop);
      if (!_spiritScanning || generation != _spiritScanGeneration) return;
      await _spiritPlayer.setVolume(_spiritVolume);
      if (_spiritNoiseEnabled) await _startSpiritNoise();
      if (!_spiritScanning || generation != _spiritScanGeneration) return;
      await _nextSpiritStation(generation: generation);
      if (!_spiritScanning || generation != _spiritScanGeneration) return;
      _spiritScanTimer?.cancel();
      _spiritScanTimer = Timer.periodic(
        Duration(milliseconds: (_spiritIntervalSeconds * 1000).round()),
        (_) => unawaited(_nextSpiritStation(generation: generation)),
      );
    } catch (error) {
      if (mounted && generation == _spiritScanGeneration) {
        setState(() {
          _spiritScanning = false;
          _spiritStatus = 'Gagal memulai Spirit Box: $error';
        });
      }
    }
  }

  Future<void> _stopSpiritBox() async {
    // Invalidate any in-flight directory lookup before stopping the players.
    _spiritScanGeneration++;
    _spiritScanTimer?.cancel();
    _spiritScanTimer = null;
    _spiritScanning = false;
    _spiritSwitching = false;
    try { await _spiritPlayer.stop(); } catch (_) {}
    try { await _spiritNoisePlayer.stop(); } catch (_) {}
    if (mounted) {
      setState(() {
        _spiritStatus = 'Pemindaian dihentikan';
        _spiritNoiseEnabled = false;
      });
    }
  }

  Future<void> _nextSpiritStation({int? generation}) async {
    final scanGeneration = generation ?? _spiritScanGeneration;
    if (!_spiritScanning ||
        scanGeneration != _spiritScanGeneration ||
        _spiritSwitching ||
        _spiritStations.isEmpty) return;
    _spiritSwitching = true;
    try {
      final next = (_spiritStationIndex + 1) % _spiritStations.length;
      if (next == 0 && _spiritStationIndex >= 0) {
        _spiritStations.shuffle();
      }
      final index = next;
      final station = _spiritStations[index];
      if (mounted) {
        setState(() {
          _spiritStationIndex = index;
          _currentSpiritStation = station;
          _spiritStatus = 'Menghubungkan CH ${index + 1}…';
        });
      }
      // Register a play with Radio Browser and use its returned stream URL.
      // If the directory mirror is unavailable, retain the validated resolved URL.
      final streamUrl = await _radioBrowser.resolveAndCount(station);
      // Stop may have been pressed while the directory request was in flight.
      if (!mounted ||
          !_spiritScanning ||
          scanGeneration != _spiritScanGeneration) return;
      await _spiritPlayer.stop();
      if (!_spiritScanning || scanGeneration != _spiritScanGeneration) return;
      await _spiritPlayer.play(
        UrlSource(streamUrl),
        volume: _spiritVolume,
      );
      if (!_spiritScanning || scanGeneration != _spiritScanGeneration) {
        await _spiritPlayer.stop();
        return;
      }
      final stamp = DateTime.now().toIso8601String();
      final historyLine = '${stamp.substring(11, 19)} • CH ${index + 1} • ${station.name}';
      _spiritHistory.insert(0, historyLine);
      if (_spiritHistory.length > 8) _spiritHistory.removeLast();
      _log.addMarker('SPIRITBOX_CH_${index + 1}:${station.name}');
      if (mounted && _spiritScanning) {
        setState(() => _spiritStatus = 'Memutar stream CH ${index + 1}');
      }
    } catch (error) {
      if (mounted && scanGeneration == _spiritScanGeneration) {
        setState(() => _spiritStatus = 'Stream gagal diputar: $error');
      }
    } finally {
      if (scanGeneration == _spiritScanGeneration) {
        _spiritSwitching = false;
      }
    }
  }

  Future<void> _startSpiritNoise() async {
    try {
      await _spiritNoisePlayer.setReleaseMode(ReleaseMode.loop);
      await _spiritNoisePlayer.setVolume(_spiritNoiseVolume);
      await _spiritNoisePlayer.play(
        BytesSource(_spiritNoiseBytes, mimeType: 'audio/wav'),
      );
    } catch (error) {
      if (mounted) setState(() => _spiritStatus = 'White noise gagal diputar: $error');
    }
  }

  Future<void> _toggleSpiritNoise(bool enabled) async {
    setState(() => _spiritNoiseEnabled = enabled);
    if (enabled && _spiritScanning) {
      await _startSpiritNoise();
    } else if (!enabled) {
      await _spiritNoisePlayer.stop();
    }
  }

  void _setSpiritInterval(double value) {
    setState(() => _spiritIntervalSeconds = value);
    if (_spiritScanning) {
      _spiritScanTimer?.cancel();
      _spiritScanTimer = Timer.periodic(
        Duration(milliseconds: (value * 1000).round()),
        (_) => unawaited(_nextSpiritStation(generation: _spiritScanGeneration)),
      );
    }
  }

  void _setSpiritVolume(double value) {
    setState(() => _spiritVolume = value);
    if (_spiritScanning) unawaited(_spiritPlayer.setVolume(value));
  }

  void _setSpiritNoiseVolume(double value) {
    setState(() => _spiritNoiseVolume = value);
    if (_spiritNoiseEnabled) unawaited(_spiritNoisePlayer.setVolume(value));
  }

  Future<void> _startSession() async {
    if (_sessionActive) return;
    await _cancelSensors();
    _log.clear();
    _lastLogged.clear();
    _accelerometer = null;
    _gyroscope = null;
    _magnetometer = null;
    _sessionStartedAt = DateTime.now();
    _elapsed = Duration.zero;
    _audioPath = null;
    _csvPath = null;
    _error = null;
    _log.addMarker('SESSION_START', timestamp: _sessionStartedAt);

    setState(() => _sessionActive = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final start = _sessionStartedAt;
      if (mounted && _sessionActive && start != null) {
        setState(() => _elapsed = DateTime.now().difference(start));
      }
    });

    try {
      _accelerometerSub = accelerometerEventStream(
        samplingPeriod: const Duration(milliseconds: 250),
      ).listen((event) {
        _accelerometer = event;
        _addSample('ACCELEROMETER', event.x, event.y, event.z);
        if (mounted) setState(() {});
      }, onError: _onSensorError);

      _gyroscopeSub = gyroscopeEventStream(
        samplingPeriod: const Duration(milliseconds: 250),
      ).listen((event) {
        _gyroscope = event;
        _addSample('GYROSCOPE', event.x, event.y, event.z);
        if (mounted) setState(() {});
      }, onError: _onSensorError);

      _magnetometerSub = magnetometerEventStream(
        samplingPeriod: const Duration(milliseconds: 250),
      ).listen((event) {
        _magnetometer = event;
        _addSample('MAGNETOMETER', event.x, event.y, event.z);
        if (mounted) setState(() {});
      }, onError: _onSensorError);
    } catch (error) {
      _onSensorError(error);
    }
  }

  void _onSensorError(Object error) {
    if (!mounted) return;
    setState(() => _error = 'Sensor tidak tersedia: ' + error.toString());
    _log.addMarker('SENSOR_ERROR: ' + error.toString());
  }

  void _addSample(String kind, double x, double y, double z) {
    if (!_sessionActive) return;
    final now = DateTime.now();
    final previous = _lastLogged[kind];
    if (previous != null &&
        now.difference(previous) < const Duration(seconds: 1)) {
      return;
    }
    _lastLogged[kind] = now;
    _log.addMeasurement(kind, x: x, y: y, z: z, timestamp: now);
  }

  Future<void> _cancelSensors() async {
    await _accelerometerSub?.cancel();
    await _gyroscopeSub?.cancel();
    await _magnetometerSub?.cancel();
    _accelerometerSub = null;
    _gyroscopeSub = null;
    _magnetometerSub = null;
  }

  Future<void> _stopSession() async {
    if (!_sessionActive) return;
    if (_recording) await _stopRecording(silent: true);
    _timer?.cancel();
    _timer = null;
    await _cancelSensors();
    final stoppedAt = DateTime.now();
    _log.addMarker('SESSION_STOP', timestamp: stoppedAt);
    _sessionActive = false;
    if (_sessionStartedAt != null) {
      _elapsed = stoppedAt.difference(_sessionStartedAt!);
    }
    await _saveLog();
    if (mounted && !_disposed) setState(() {});
  }

  void _mark() {
    if (!_sessionActive) return;
    _log.addMarker('MANUAL_MARK');
    setState(() {});
    _showMessage('Penanda MARK dicatat ke sesi.');
  }

  Future<Directory> _evidenceDirectory() async {
    final root = await getApplicationDocumentsDirectory();
    final directory = Directory(root.path + '/PADMA_EVP_LAB');
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  String _fileStamp() => DateTime.now()
      .toIso8601String()
      .replaceAll(':', '-')
      .replaceAll('.', '-');

  Future<void> _startRecording() async {
    if (!_sessionActive || _recording || _recordingBusy) return;
    setState(() {
      _recordingBusy = true;
      _error = null;
    });
    try {
      final directory = await _evidenceDirectory();
      final file = File(directory.path + '/PADMA_EVP_' + _fileStamp() + '.wav');
      final startedPath = await evpChannel.invokeMethod<String>(
        'startMicrophoneRecording',
        <String, Object>{'path': file.path},
      );
      if (startedPath == null) {
        throw StateError('Izin mikrofon ditolak atau perekaman tidak dapat dimulai.');
      }
      if (!mounted) {
        await evpChannel.invokeMethod<String>('stopMicrophoneRecording');
        return;
      }
      _audioPath = startedPath;
      _log.addMarker('MIC_RECORDING_START');
      setState(() => _recording = true);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Rekaman gagal dimulai: ' + error.toString());
      }
    } finally {
      if (mounted) setState(() => _recordingBusy = false);
    }
  }

  Future<void> _stopRecording({bool silent = false}) async {
    if (!_recording || _recordingBusy) return;
    setState(() => _recordingBusy = true);
    try {
      final path =
          await evpChannel.invokeMethod<String>('stopMicrophoneRecording');
      if (path != null && path.isNotEmpty) _audioPath = path;
      _log.addMarker('MIC_RECORDING_STOP');
      if (mounted) {
        setState(() => _recording = false);
        if (!silent) _showMessage('File WAV PCM selesai disimpan.');
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Gagal menghentikan rekaman: ' + error.toString());
      }
    } finally {
      if (mounted) setState(() => _recordingBusy = false);
    }
  }

  Future<void> _saveLog() async {
    final directory = await _evidenceDirectory();
    final file = File(directory.path + '/PADMA_EVP_LOG_' + _fileStamp() + '.csv');
    await file.writeAsString(_log.toCsv(), flush: true);
    _csvPath = file.path;
  }

  Future<void> _shareEvidence() async {
    try {
      if (_sessionStartedAt == null || _log.length == 0) {
        _showMessage('Belum ada data sesi untuk diekspor.');
        return;
      }
      await _saveLog();
      final files = <XFile>[XFile(_csvPath!)];
      final audio = _audioPath;
      if (audio != null && await File(audio).exists()) {
        files.add(XFile(audio));
      }
      await Share.shareXFiles(
        files,
        subject: 'PADMA EVP LAB - Catatan sesi',
        text: 'Log dan/atau rekaman eksperimen audio. Data sensor bukan bukti komunikasi paranormal.',
      );
    } catch (error) {
      _showMessage('Ekspor gagal: ' + error.toString());
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _elapsedText() {
    final hours = _elapsed.inHours.toString().padLeft(2, '0');
    final minutes =
        _elapsed.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds =
        _elapsed.inSeconds.remainder(60).toString().padLeft(2, '0');
    return hours + ':' + minutes + ':' + seconds;
  }

  String _vector(double? x, double? y, double? z) {
    if (x == null || y == null || z == null) return 'Menunggu data sensor';
    return 'X ' + x.toStringAsFixed(2) +
        ' • Y ' + y.toStringAsFixed(2) +
        ' • Z ' + z.toStringAsFixed(2);
  }

  String _magnitude(double? x, double? y, double? z) {
    if (x == null || y == null || z == null) return '—';
    return math.sqrt(x * x + y * y + z * z).toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('PADMA EVP LAB'),
          backgroundColor: const Color(0xFF321C24),
          foregroundColor: const Color(0xFFF1D99F),
        ),
        backgroundColor: const Color(0xFFFAF5EA),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            _introCard(),
            const SizedBox(height: 14),
            _spiritBoxCard(),
            const SizedBox(height: 10),
            _fmHardwareInfoCard(),
            const SizedBox(height: 14),
            _sensorCard(),
            const SizedBox(height: 14),
            _recordingCard(),
            const SizedBox(height: 14),
            _exportCard(),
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
            const SizedBox(height: 14),
            _limitsCard(),
          ],
        ),
      );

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
            Text('PADMA PROJECT • RESEARCH TOOLKIT',
                style: TextStyle(
                    color: Color(0xFFEFD69A),
                    fontSize: 10,
                    letterSpacing: 1.2)),
            SizedBox(height: 8),
            Text('Audio • Sensor • Evidence Log',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900)),
            SizedBox(height: 8),
            Text(
              'Catat medan magnet, gerak perangkat, rekaman suara, dan penanda waktu dalam satu sesi.',
              style: TextStyle(
                  color: Color(0xFFF3E8D7), fontSize: 12, height: 1.45),
            ),
          ],
        ),
      );


  Widget _spiritBoxCard() => Card(
        color: const Color(0xFF111A17),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(children: [
                Icon(Icons.graphic_eq, color: Color(0xFF8DE0A5)),
                SizedBox(width: 8),
                Text('SPIRIT BOX • LIVE INTERNET RADIO',
                    style: TextStyle(
                      color: Color(0xFF8DE0A5),
                      fontWeight: FontWeight.w900,
                      letterSpacing: .7,
                    )),
              ]),
              const SizedBox(height: 8),
              Text(
                _spiritStatus,
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: const Color(0xFF20352B),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF54765F)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _currentSpiritStation == null
                          ? 'CH -- / --'
                          : 'CH ${_spiritStationIndex + 1} / ${_spiritStations.length}',
                      style: const TextStyle(
                        color: Color(0xFF9BE8AF),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _currentSpiritStation?.name ?? 'Belum ada stream dipilih',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _currentSpiritStation?.description ??
                          'Pilih Mulai untuk memuat stasiun radio HTTPS.',
                      style: const TextStyle(color: Colors.white60, fontSize: 10),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _spiritLoading
                        ? null
                        : (_spiritScanning ? _stopSpiritBox : _startSpiritBox),
                    icon: Icon(_spiritScanning
                        ? Icons.stop_circle_outlined
                        : Icons.play_arrow),
                    label: Text(_spiritLoading
                        ? 'Memuat…'
                        : (_spiritScanning ? 'Stop Scan' : 'Start Spirit Box')),
                    style: FilledButton.styleFrom(
                      backgroundColor: _spiritScanning
                          ? const Color(0xFF8C3030)
                          : const Color(0xFF38764A),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Lewati ke stream berikutnya',
                  onPressed: _spiritScanning ? () => _nextSpiritStation() : null,
                  icon: const Icon(Icons.skip_next, color: Color(0xFF9BE8AF)),
                ),
                IconButton(
                  tooltip: 'Muat ulang daftar stream',
                  onPressed: _spiritScanning || _spiritLoading
                      ? null
                      : _loadSpiritStations,
                  icon: const Icon(Icons.refresh, color: Color(0xFF9BE8AF)),
                ),
              ]),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Expanded(
                    child: Text('Durasi setiap kanal',
                        style: TextStyle(color: Colors.white70, fontSize: 11)),
                  ),
                  Text('${_spiritIntervalSeconds.toStringAsFixed(1)} dtk',
                      style: const TextStyle(
                          color: Color(0xFF9BE8AF),
                          fontWeight: FontWeight.w800,
                          fontSize: 11)),
                ],
              ),
              Slider(
                value: _spiritIntervalSeconds,
                min: 2,
                max: 10,
                divisions: 16,
                onChanged: _setSpiritInterval,
                activeColor: const Color(0xFF8DE0A5),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: _spiritNoiseEnabled,
                onChanged: _toggleSpiritNoise,
                title: const Text('Campur white noise',
                    style: TextStyle(color: Colors.white, fontSize: 12)),
                subtitle: const Text('Noise sintetis lokal, bukan audio FM',
                    style: TextStyle(color: Colors.white54, fontSize: 10)),
                activeColor: const Color(0xFF8DE0A5),
              ),
              if (_spiritNoiseEnabled) ...[
                Row(children: [
                  const Expanded(
                    child: Text('Volume white noise',
                        style: TextStyle(color: Colors.white70, fontSize: 11)),
                  ),
                  Text('${(_spiritNoiseVolume * 100).round()}%',
                      style: const TextStyle(color: Colors.white70, fontSize: 11)),
                ]),
                Slider(
                  value: _spiritNoiseVolume,
                  min: 0,
                  max: 0.12,
                  divisions: 12,
                  onChanged: _setSpiritNoiseVolume,
                  activeColor: const Color(0xFF8DE0A5),
                ),
              ],
              Row(children: [
                const Expanded(
                  child: Text('Volume radio',
                      style: TextStyle(color: Colors.white70, fontSize: 11)),
                ),
                Text('${(_spiritVolume * 100).round()}%',
                    style: const TextStyle(color: Colors.white70, fontSize: 11)),
              ]),
              Slider(
                value: _spiritVolume,
                min: 0,
                max: 1,
                divisions: 20,
                onChanged: _setSpiritVolume,
                activeColor: const Color(0xFF8DE0A5),
              ),
              if (_spiritHistory.isNotEmpty) ...[
                const Divider(color: Color(0xFF395346)),
                const Text('RIWAYAT KANAL',
                    style: TextStyle(
                      color: Color(0xFF8DE0A5),
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    )),
                const SizedBox(height: 5),
                for (final line in _spiritHistory.take(5))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(line,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 10)),
                  ),
              ],
              const SizedBox(height: 8),
              const Text(
                'Spirit Box PADMA memindai potongan live stream radio internet melalui jaringan data/Wi-Fi. Ini bukan tuning frekuensi FM antena dan bukan pengambilan audio dari aplikasi Radio Samsung. Fragmen yang terdengar berasal dari siaran radio biasa; hasilnya bukan bukti komunikasi paranormal.',
                style: TextStyle(color: Colors.white60, fontSize: 10, height: 1.45),
              ),
            ],
          ),
        ),
      );

  Widget _fmHardwareInfoCard() => Card(
        color: const Color(0xFFFFF2D9),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(children: [
                Icon(Icons.radio, color: Color(0xFF762434)),
                SizedBox(width: 8),
                Text('FM RADIO FISIK • SAMSUNG',
                    style: TextStyle(
                      color: Color(0xFF742737),
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                    )),
              ]),
              const SizedBox(height: 7),
              const Text(
                'Koreksi: buku panduan Galaxy Note10 Lite SM-N770F memang mencantumkan aplikasi Radio FM, antena earphone kabel, pemindaian frekuensi, input frekuensi manual, dan rekam siaran. Tombol di bawah membuka tuner Samsung asli agar Anda dapat melakukan scan/tune di sana. PADMA belum mengendalikan tuner secara langsung atau mengambil stream audio digital dari aplikasi Radio.',
                style: TextStyle(fontSize: 10, height: 1.45, color: Color(0xFF68543F)),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: Platform.isAndroid ? _openSamsungRadio : null,
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Buka Radio FM Samsung'),
                ),
              ),
              const Text(
                'Sambungkan earphone kabel sebagai antena FM. Untuk scan dan pilih frekuensi gunakan kontrol di aplikasi Radio Samsung. Samsung Galaxy FM SDK memerlukan akses kemitraan resmi dan daftar model yang didukung; integrasi PADMA belum terdaftar/terotorisasi.',
                style: TextStyle(fontSize: 10, height: 1.45, color: Color(0xFF806F5C)),
              ),
            ],
          ),
        ),
      );

  Widget _sensorCard() => Card(
        color: const Color(0xFFF2E7D2),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('MONITOR SENSOR PERANGKAT',
                  style: TextStyle(
                      color: Color(0xFF742737),
                      fontWeight: FontWeight.w900,
                      letterSpacing: .8)),
              const SizedBox(height: 7),
              Text(
                _sessionActive
                    ? 'SESI AKTIF • ' + _elapsedText()
                    : 'SESI BELUM DIMULAI',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF4A2025)),
              ),
              const SizedBox(height: 10),
              _sensorTile(
                'MAGNETOMETER',
                'Medan magnet sekitar (µT)',
                _vector(_magnetometer?.x, _magnetometer?.y, _magnetometer?.z),
                'Magnitudo: ' +
                    _magnitude(_magnetometer?.x, _magnetometer?.y, _magnetometer?.z) +
                    ' µT',
                Icons.explore_outlined,
              ),
              _sensorTile(
                'ACCELEROMETER',
                'Akselerasi termasuk gravitasi (m/s²)',
                _vector(_accelerometer?.x, _accelerometer?.y, _accelerometer?.z),
                'Magnitudo: ' +
                    _magnitude(_accelerometer?.x, _accelerometer?.y, _accelerometer?.z) +
                    ' m/s²',
                Icons.screen_rotation_alt_outlined,
              ),
              _sensorTile(
                'GYROSCOPE',
                'Kecepatan rotasi (rad/s)',
                _vector(_gyroscope?.x, _gyroscope?.y, _gyroscope?.z),
                'Magnitudo: ' +
                    _magnitude(_gyroscope?.x, _gyroscope?.y, _gyroscope?.z) +
                    ' rad/s',
                Icons.threed_rotation,
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _sessionActive ? _stopSession : _startSession,
                    icon: Icon(_sessionActive
                        ? Icons.stop_circle_outlined
                        : Icons.play_circle_outline),
                    label: Text(_sessionActive ? 'Akhiri sesi' : 'Mulai sesi'),
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF792637),
                        foregroundColor: const Color(0xFFFFE8B1)),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: _sessionActive ? _mark : null,
                  tooltip: 'MARK / penanda waktu',
                  icon: const Icon(Icons.bookmark_add_outlined),
                ),
              ]),
              const SizedBox(height: 4),
              Text('Entri log: ' + _log.length.toString(),
                  style: const TextStyle(
                      fontSize: 10, color: Color(0xFF806F5C))),
            ],
          ),
        ),
      );

  Widget _sensorTile(String title, String subtitle, String vector,
          String magnitude, IconData icon) =>
      Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFCF5),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: const Color(0xFFE2D3B6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, color: const Color(0xFF762434), size: 18),
              const SizedBox(width: 7),
              Text(title,
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF4A2025))),
            ]),
            const SizedBox(height: 4),
            Text(subtitle,
                style: const TextStyle(
                    fontSize: 9, color: Color(0xFF806F5C))),
            const SizedBox(height: 5),
            Text(vector,
                style: const TextStyle(
                    fontSize: 10, color: Color(0xFF4A2025))),
            const SizedBox(height: 3),
            Text(magnitude,
                style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF742737))),
          ],
        ),
      );

  Widget _recordingCard() => Card(
        color: const Color(0xFFFFFCF5),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('EVP AUDIO RECORDER',
                  style: TextStyle(
                      color: Color(0xFF742737),
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1)),
              const SizedBox(height: 8),
              const Text(
                'Mikrofon hanya aktif setelah Anda menekan tombol dan memberi izin Android. PADMA menyimpan audio sebagai WAV PCM 16-bit, mono 44,1 kHz tanpa menambahkan white noise buatan. Pemrosesan internal mikrofon oleh sistem Android/perangkat tetap dapat berlaku.',
                style: TextStyle(
                    fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: !_sessionActive || _recordingBusy
                      ? null
                      : (_recording ? _stopRecording : _startRecording),
                  icon: Icon(_recording
                      ? Icons.stop_circle_outlined
                      : Icons.mic_none_outlined),
                  label: Text(_recording
                      ? 'Hentikan rekaman'
                      : _recordingBusy
                          ? 'Menyiapkan rekaman…'
                          : 'Mulai rekam EVP'),
                  style: FilledButton.styleFrom(
                      backgroundColor: _recording
                          ? const Color(0xFF9B2E2E)
                          : const Color(0xFF792637),
                      foregroundColor: const Color(0xFFFFE8B1)),
                ),
              ),
              if (_audioPath != null) ...[
                const SizedBox(height: 7),
                Text(
                  'File terakhir: ' +
                      _audioPath!.split(Platform.pathSeparator).last,
                  style: const TextStyle(
                      fontSize: 10, color: Color(0xFF806F5C)),
                ),
              ],
            ],
          ),
        ),
      );

  Widget _exportCard() => Card(
        color: const Color(0xFFF2E7D2),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('LOG & EKSPOR BUKTI',
                  style: TextStyle(
                      color: Color(0xFF742737),
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1)),
              const SizedBox(height: 7),
              const Text(
                'CSV menyimpan waktu, jenis sensor, nilai sumbu X/Y/Z, dan penanda manual. File berada di penyimpanan privat aplikasi sampai Anda memilih untuk membagikannya.',
                style: TextStyle(
                    fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _sessionStartedAt == null || _log.length == 0
                      ? null
                      : _shareEvidence,
                  icon: const Icon(Icons.ios_share),
                  label: const Text('Ekspor / bagikan CSV dan WAV'),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _limitsCard() => const Card(
        color: Color(0xFFFFF2D9),
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(Icons.info_outline, color: Color(0xFF762434)),
                SizedBox(width: 8),
                Text('BATAS PENGUKURAN & PRIVASI',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF742737))),
              ]),
              SizedBox(height: 8),
              Text(
                'Magnetometer dapat bereaksi pada magnet, casing, speaker, kabel listrik, logam, dan perangkat elektronik. Accelerometer dan gyroscope mengukur gerak/orientasi ponsel. Nilai sensor bukan detektor entitas atau bukti paranormal.',
                style: TextStyle(
                    fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
              ),
              SizedBox(height: 7),
              Text(
                'Perekaman WAV menggunakan mikrofon perangkat dan merekam suara yang terdengar di ruangan; ini bukan capture digital langsung dari stream radio. Spirit Box memakai live internet radio, bukan tuner FM fisik. S Pen Air Actions belum terhubung; gunakan MARK pada layar.',
                style: TextStyle(
                    fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
              ),
              SizedBox(height: 7),
              Text(
                'Rekaman tidak diunggah otomatis. Anda memilih sendiri file yang akan dibagikan. Mulai dengan volume rendah dan hentikan bila tidak nyaman.',
                style: TextStyle(
                    fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
              ),
            ],
          ),
        ),
      );
}
