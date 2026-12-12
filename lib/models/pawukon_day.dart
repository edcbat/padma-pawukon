class PawukonDay {
  final int index;
  final String wuku;
  final String weekday;
  final String pasaran;
  final String source;
  final String? sourcePage;

  const PawukonDay({
    required this.index,
    required this.wuku,
    required this.weekday,
    required this.pasaran,
    required this.source,
    this.sourcePage,
  });

  factory PawukonDay.fromJson(Map<String, dynamic> json) => PawukonDay(
    index: json['index'] as int,
    wuku: json['wuku'] as String,
    weekday: json['weekday'] as String,
    pasaran: json['pasaran'] as String,
    source: json['source'] as String,
    sourcePage: json['sourcePage'] as String?,
  );
}
