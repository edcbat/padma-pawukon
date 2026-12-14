class EvpLogEntry {
  const EvpLogEntry({
    required this.timestamp,
    required this.kind,
    this.x,
    this.y,
    this.z,
    this.note = '',
  });

  final DateTime timestamp;
  final String kind;
  final double? x;
  final double? y;
  final double? z;
  final String note;
}

class EvpSessionLog {
  final List<EvpLogEntry> _entries = <EvpLogEntry>[];

  List<EvpLogEntry> get entries => List<EvpLogEntry>.unmodifiable(_entries);
  int get length => _entries.length;

  void clear() => _entries.clear();

  void addMeasurement(
    String sensor, {
    required double x,
    required double y,
    required double z,
    DateTime? timestamp,
  }) {
    _entries.add(EvpLogEntry(
      timestamp: timestamp ?? DateTime.now(),
      kind: sensor,
      x: x,
      y: y,
      z: z,
    ));
  }

  void addMarker(String note, {DateTime? timestamp}) {
    _entries.add(EvpLogEntry(
      timestamp: timestamp ?? DateTime.now(),
      kind: 'MARK',
      note: note,
    ));
  }

  String toCsv() {
    final rows = <String>[
      'timestamp,kind,x,y,z,note',
      for (final entry in _entries) entryToCsv(entry),
    ];
    return rows.join('\n') + '\n';
  }

  static String entryToCsv(EvpLogEntry entry) {
    String number(double? value) =>
        value == null ? '' : value.toStringAsFixed(3);
    final note = entry.note.replaceAll('"', '""');
    return <String>[
      entry.timestamp.toIso8601String(),
      entry.kind,
      number(entry.x),
      number(entry.y),
      number(entry.z),
      '"' + note + '"',
    ].join(',');
  }
}
