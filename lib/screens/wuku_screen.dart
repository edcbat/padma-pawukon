import 'package:flutter/material.dart';
import '../data/reference_data.dart';
import '../services/pawukon_date_engine.dart';
import '../data/wuku_profiles.dart';

class WukuScreen extends StatelessWidget {
  const WukuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final current = PawukonDateEngine.calculate(now);
    return Scaffold(
      appBar: AppBar(title: const Text('Ensiklopedia 30 Wuku')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            color: const Color(0xFFF2E7D2),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('WUKU PADA TANGGAL INI',
                  style: TextStyle(color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1.1)),
                const SizedBox(height: 6),
                Text('${current.wuku} • ${current.weekday} ${current.pasaran}',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF4A2025))),
                Text('Wuku ke-${current.wukuNumber} • hari ke-${current.dayWithinWuku}/7'),
                Text('Posisi siklus ${current.position210}/210'),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          ...List.generate(wukuNames.length, (index) {
            final number = index + 1;
            final profile = wukuProfiles[number];
            final start = PawukonDateEngine.occurrenceStart(number, now);
            final end = start.add(const Duration(days: 6));
            final active = number == current.wukuNumber;
            return Card(
              color: active ? const Color(0xFFF0DFBE) : const Color(0xFFFFFCF5),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFF762434),
                  foregroundColor: const Color(0xFFFFE8B1),
                  child: Text('$number'),
                ),
                title: Text(wukuNames[index], style: const TextStyle(
                  color: Color(0xFF4A2025), fontWeight: FontWeight.w900)),
                subtitle: Text(active
                  ? 'Sedang berlangsung • ${_format(start)} – ${_format(end)}'
                  : 'Periode berikutnya • ${_format(start)} – ${_format(end)}'),
                trailing: active
                  ? const Icon(Icons.check_circle, color: Color(0xFF762434))
                  : const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => WukuDetailScreen(index: index, fromDate: now))),
              ),
            );
          }),
          const SizedBox(height: 10),
          const Card(color: Color(0xFFFFF2D9), child: Padding(
            padding: EdgeInsets.all(14),
            child: Text(
              'Struktur Pawukon: 30 wuku × 7 hari = 210 hari. Setiap wuku dimulai Minggu dan berakhir Sabtu. '
              'Uraian watak merupakan contoh tafsir naskah/primbon yang dapat berbeda antar-pakem; '
              'bukan sifat ilmiah atau kepastian nasib seseorang.',
              style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
            ),
          )),
        ],
      ),
    );
  }
}

class WukuDetailScreen extends StatelessWidget {
  final int index;
  final DateTime fromDate;
  const WukuDetailScreen({super.key, required this.index, required this.fromDate});

  @override
  Widget build(BuildContext context) {
    final number = index + 1;
    final name = wukuNames[index];
    final start = PawukonDateEngine.occurrenceStart(number, fromDate);
    final end = start.add(const Duration(days: 6));
    final profile = wukuProfiles[number];
    final days = List.generate(7, (i) =>
      PawukonDateEngine.calculate(start.add(Duration(days: i))));
    return Scaffold(
      appBar: AppBar(title: Text('Wuku $name')),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF762434), Color(0xFF310F1A)]),
            borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('WUKU $number DARI 30',
              style: const TextStyle(color: Color(0xFFEFD69A), letterSpacing: 1.4)),
            const SizedBox(height: 8),
            Text(name, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
            Text('${_format(start)} – ${_format(end)}',
              style: const TextStyle(color: Color(0xFFFFE8B1))),
          ]),
        ),
        const SizedBox(height: 16),
        const Text('KETERANGAN WUKU',
          style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF702536), fontSize: 15)),
        const SizedBox(height: 8),
        Card(color: const Color(0xFFFFFCF5), child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(profile?.summary ??
              'Sumber yang berhasil diverifikasi menetapkan nama dan urutan struktural wuku ini, tetapi belum menyediakan uraian watak khusus yang cukup untuk ditampilkan. Aplikasi tidak mengisi bagian ini dengan tafsir rekaan.',
              style: const TextStyle(fontSize: 13, height: 1.5)),
            if (profile != null) ...[
              const SizedBox(height: 8),
              Text('Contoh weton pada sumber: ${profile.exampleWetonn}.',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF806F5C))),
              Text(profile.sourceNote,
                style: const TextStyle(fontSize: 11, color: Color(0xFF806F5C), height: 1.4)),
              const Text('Sumber: Primbon Pawukon Bayi Lahir, Depdikbud, 1988.',
                style: TextStyle(fontSize: 10, color: Color(0xFF806F5C))),
            ],
          ]),
        )),
        const SizedBox(height: 12),
        const Text('RINCIAN TUJUH HARI',
          style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF702536), fontSize: 15)),
        const SizedBox(height: 8),
        ...days.map((d) => Card(
          color: const Color(0xFFFFFCF5),
          child: ListTile(
            leading: CircleAvatar(backgroundColor: const Color(0xFFF0E2C7),
              foregroundColor: const Color(0xFF762434), child: Text('${d.dayWithinWuku}')),
            title: Text('${d.weekday} ${d.pasaran}',
              style: const TextStyle(fontWeight: FontWeight.w900)),
            subtitle: Text('${_format(d.date)} • neptu ${d.neptuTotal} • posisi ${d.position210}/210'),
          ),
        )),
        const SizedBox(height: 10),
        const Card(color: Color(0xFFF4EAD8), child: Padding(
          padding: EdgeInsets.all(14),
          child: Text(
            'Tanggal dihitung dari anchor BMKG 7 Desember 2025 = hari pertama Mandasia. '
            'Pasaran dan posisi wuku bergerak pada siklus 5 dan 210 hari. Variasi ejaan nama wuku dapat ditemukan pada naskah lain.',
            style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
          ),
        )),
      ]),
    );
  }
}

String _format(DateTime d) =>
  '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';
