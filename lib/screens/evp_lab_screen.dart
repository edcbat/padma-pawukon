import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/evp_session_log.dart';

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
  String _spiritStatus = 'Bank audio lokal belum dimuat';
  bool _spiritPlaying = false;
  bool _spiritBusy = false;
  String _spiritOutputMode = 'speaker';
  String _spiritNoiseMode = 'off';
  double _spiritVolume = 0.35;
  bool _spiritReverse = true;
  bool _spiritPitch = true;
  bool _spiritReverb = true;
  int _spiritClipCount = 0;
  int _spiritGeneration = 0;
  String _spiritRoutedDevice = 'system-default';
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshSpiritStatus());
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
    unawaited(_cleanup());
    super.dispose();
  }

  Future<void> _cleanup() async {
    await _cancelSensors();
    await _stopSpiritBox(silent: true);
    try {
      if (_recording) {
        await evpChannel.invokeMethod<String>('stopMicrophoneRecording');
      }
    } catch (_) {}
  }

  Future<void> _refreshSpiritStatus() async {
    try {
      final status = await evpChannel.invokeMapMethod<String, dynamic>(
        'getSpiritBoxStatus',
      );
      if (!mounted || status == null) return;
      setState(() {
        _spiritPlaying = status['running'] == true;
        _spiritClipCount = (status['clipCount'] as num?)?.toInt() ?? 0;
        _spiritRoutedDevice = (status['routedDevice'] ?? 'system-default').toString();
        _spiritOutputMode = (status['outputMode'] ?? _spiritOutputMode).toString();
        _spiritNoiseMode = (status['noiseMode'] ?? _spiritNoiseMode).toString();
        _spiritVolume = ((status['volume'] as num?)?.toDouble() ?? _spiritVolume)
            .clamp(0.0, 1.0).toDouble();
      });
    } catch (error) {
      if (mounted) setState(() => _spiritStatus = 'Status engine belum tersedia: $error');
    }
  }

  Future<void> _startSpiritBox() async {
    if (_spiritPlaying || _spiritBusy || !Platform.isAndroid) return;
    final generation = ++_spiritGeneration;
    setState(() {
      _spiritBusy = true;
      _error = null;
      _spiritStatus = 'Memuat bank audio lokal dan menyiapkan AudioTrack…';
    });
    try {
      await evpChannel.invokeMapMethod<String, dynamic>(
        'setSpiritBoxVolume', <String, Object>{'volume': _spiritVolume},
      );
      await evpChannel.invokeMapMethod<String, dynamic>(
        'setSpiritBoxNoise', <String, Object>{'mode': _spiritNoiseMode},
      );
      await evpChannel.invokeMethod<void>(
        'setSpiritBoxEffects',
        <String, Object>{
          'reverse': _spiritReverse,
          'pitch': _spiritPitch,
          'reverb': _spiritReverb,
        },
      );
      final result = await evpChannel.invokeMapMethod<String, dynamic>('startSpiritBox');
      if (result == null || result['running'] != true) {
        throw StateError('Audio engine tidak mengonfirmasi status berjalan.');
      }
      if (!mounted || generation != _spiritGeneration) {
        await evpChannel.invokeMethod<Map>('stopSpiritBox');
        return;
      }
      setState(() {
        _spiritPlaying = true;
        _spiritClipCount = (result['clipCount'] as num?)?.toInt() ?? 0;
        _spiritRoutedDevice = (result['routedDevice'] ?? 'system-default').toString();
        _spiritStatus = 'Sweep offline aktif • $_spiritClipCount sample lokal • $_spiritRoutedDevice';
      });
      _log.addMarker('SPIRIT_BOX_START_OFFLINE');
    } catch (error) {
      if (mounted) {
        setState(() {
          _spiritPlaying = false;
          _spiritStatus = 'Gagal memulai audio bank lokal.';
          _error = 'Spirit Box: $error';
        });
      }
    } finally {
      if (mounted) setState(() => _spiritBusy = false);
    }
  }

  Future<void> _stopSpiritBox({bool silent = false}) async {
    _spiritGeneration++;
    try {
      await evpChannel.invokeMethod<Map>('stopSpiritBox');
      if (mounted) {
        setState(() {
          _spiritPlaying = false;
          _spiritStatus = 'Sweep audio lokal dihentikan';
        });
      }
      if (!silent) _log.addMarker('SPIRIT_BOX_STOP_OFFLINE');
    } catch (error) {
      if (mounted && !silent) {
        setState(() => _spiritStatus = 'Gagal menghentikan audio: $error');
      }
    }
  }

  Future<void> _setSpiritOutput(String mode) async {
    setState(() => _spiritOutputMode = mode);
    try {
      final result = await evpChannel.invokeMapMethod<String, dynamic>(
        'setSpiritBoxOutput', <String, Object>{'mode': mode},
      );
      if (result == null) throw StateError('Tidak ada respons output audio.');
      final success = result['success'] != false;
      final route = (result['routedDevice'] ?? 'system-default').toString();
      if (mounted) {
        setState(() {
          _spiritRoutedDevice = route;
          _spiritStatus = success
              ? 'Output aktual: $route'
              : (result['message'] ?? 'Rute output tidak tersedia.').toString();
          if (!success) _spiritOutputMode = 'speaker';
        });
      }
      if (!success) _showMessage(_spiritStatus);
    } catch (error) {
      if (mounted) setState(() => _spiritStatus = 'Perubahan output gagal: $error');
    }
  }

  Future<void> _setSpiritVolume(double value) async {
    setState(() => _spiritVolume = value);
    try {
      await evpChannel.invokeMapMethod<String, dynamic>(
        'setSpiritBoxVolume', <String, Object>{'volume': value},
      );
    } catch (error) {
      if (mounted) setState(() => _spiritStatus = 'Volume gagal diubah: $error');
    }
  }

  Future<void> _setSpiritNoise(String mode) async {
    setState(() => _spiritNoiseMode = mode);
    try {
      await evpChannel.invokeMapMethod<String, dynamic>(
        'setSpiritBoxNoise', <String, Object>{'mode': mode},
      );
    } catch (error) {
      if (mounted) setState(() => _spiritStatus = 'Noise gagal diubah: $error');
    }
  }

  Future<void> _setSpiritEffects() async {
    try {
      await evpChannel.invokeMethod<void>(
        'setSpiritBoxEffects',
        <String, Object>{
          'reverse': _spiritReverse,
          'pitch': _spiritPitch,
          'reverb': _spiritReverb,
        },
      );
    } catch (error) {
      if (mounted) setState(() => _spiritStatus = 'DSP gagal diubah: $error');
    }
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
      final microphonePermission = await Permission.microphone.request();
      if (!microphonePermission.isGranted) {
        throw StateError('Izin mikrofon belum diberikan.');
      }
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
                Expanded(
                  child: Text(
                    'SPIRIT BOX • AUDIO BANK OFFLINE',
                    style: TextStyle(
                      color: Color(0xFF8DE0A5),
                      fontWeight: FontWeight.w900,
                      letterSpacing: .5,
                    ),
                  ),
                ),
                Icon(Icons.wifi_off, color: Color(0xFF8DE0A5), size: 17),
              ]),
              const SizedBox(height: 8),
              Text(_spiritStatus,
                  style: const TextStyle(color: Colors.white70, fontSize: 11)),
              const SizedBox(height: 4),
              Text(
                'Sample: $_spiritClipCount • Rute aktual: $_spiritRoutedDevice',
                style: const TextStyle(color: Colors.white54, fontSize: 10),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _spiritBusy
                      ? null
                      : (_spiritPlaying ? _stopSpiritBox : _startSpiritBox),
                  icon: Icon(_spiritPlaying
                      ? Icons.stop_circle_outlined
                      : Icons.play_circle_outline),
                  label: Text(_spiritBusy
                      ? 'Menyiapkan audio…'
                      : (_spiritPlaying
                          ? 'Hentikan Spirit Box'
                          : 'Mulai sweep offline')),
                  style: FilledButton.styleFrom(
                    backgroundColor: _spiritPlaying
                        ? const Color(0xFF9B3030)
                        : const Color(0xFF287448),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text('OUTPUT AUDIO',
                  style: TextStyle(
                    color: Color(0xFF8DE0A5),
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  )),
              const SizedBox(height: 5),
              DropdownButtonFormField<String>(
                value: _spiritOutputMode,
                dropdownColor: const Color(0xFF20352B),
                style: const TextStyle(color: Colors.white, fontSize: 12),
                decoration: const InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: Color(0xFF20352B),
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'speaker', child: Text('Speaker ponsel')),
                  DropdownMenuItem(value: 'wired', child: Text('Headphone kabel 3,5 mm')),
                ],
                onChanged: (value) {
                  if (value != null) _setSpiritOutput(value);
                },
              ),
              const SizedBox(height: 10),
              Row(children: [
                const Expanded(
                  child: Text('Volume',
                      style: TextStyle(color: Colors.white70, fontSize: 11)),
                ),
                Text(
                  '${(_spiritVolume * 100).round()}%',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ]),
              Slider(
                value: _spiritVolume,
                min: 0,
                max: 0.8,
                divisions: 16,
                onChanged: _setSpiritVolume,
                activeColor: const Color(0xFF8DE0A5),
              ),
              const Text('NOISE GENERATOR',
                  style: TextStyle(
                    color: Color(0xFF8DE0A5),
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  )),
              const SizedBox(height: 5),
              DropdownButtonFormField<String>(
                value: _spiritNoiseMode,
                dropdownColor: const Color(0xFF20352B),
                style: const TextStyle(color: Colors.white, fontSize: 12),
                decoration: const InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: Color(0xFF20352B),
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'off', child: Text('Off')),
                  DropdownMenuItem(value: 'white', child: Text('White noise')),
                  DropdownMenuItem(value: 'pink', child: Text('Pink noise')),
                ],
                onChanged: (value) {
                  if (value != null) _setSpiritNoise(value);
                },
              ),
              const SizedBox(height: 8),
              const Text('DSP EFFECTS',
                  style: TextStyle(
                    color: Color(0xFF8DE0A5),
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  )),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _spiritReverse,
                onChanged: (value) {
                  setState(() => _spiritReverse = value);
                  _setSpiritEffects();
                },
                title: const Text('Random reverse',
                    style: TextStyle(color: Colors.white70, fontSize: 11)),
                activeThumbColor: const Color(0xFF8DE0A5),
              ),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _spiritPitch,
                onChanged: (value) {
                  setState(() => _spiritPitch = value);
                  _setSpiritEffects();
                },
                title: const Text('Pitch variation',
                    style: TextStyle(color: Colors.white70, fontSize: 11)),
                activeThumbColor: const Color(0xFF8DE0A5),
              ),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _spiritReverb,
                onChanged: (value) {
                  setState(() => _spiritReverb = value);
                  _setSpiritEffects();
                },
                title: const Text('Delay / reverb ringan',
                    style: TextStyle(color: Colors.white70, fontSize: 11)),
                activeThumbColor: const Color(0xFF8DE0A5),
              ),
              const SizedBox(height: 6),
              const Text(
                'Seluruh sample dibaca dari assets/audio_bank di APK. Engine tidak memakai internet, tuner FM, atau audio dari aplikasi radio. Sample bawaan adalah tekstur sintetis untuk menguji pipeline, bukan rekaman manusia atau bukti EVP. Tambahkan WAV PCM16 atau OGG yang memiliki izin dan sumber jelas ke bank audio.',
                style: TextStyle(color: Colors.white60, fontSize: 10, height: 1.5),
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
                'Perekaman WAV memakai mikrofon perangkat dan merekam suara akustik yang sampai ke mikrofon. Radio FM diakses melalui aplikasi Radio Samsung; PADMA tidak mengambil audio tuner secara digital. Pengoperasian inti sesi, sensor, dan penyimpanan berjalan lokal tanpa radio internet. S Pen Air Actions belum terhubung; gunakan MARK pada layar.',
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
