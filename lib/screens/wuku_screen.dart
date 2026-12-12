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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('WUKU PADA TANGGAL INI',
                    style: TextStyle(
                      color: Color(0xFF742737),
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1,
                    )),
                  const SizedBox(height: 6),
                  Text('${current.wuku} • ${current.weekday} ${current.pasaran}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF4A2025),
                    )),
                  Text('Wuku ke-${current.wukuNumber} • hari ke-${current.dayWithinWuku}/7'),
                  Text('Posisi siklus ${current.position210}/210'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ...List.generate(wukuNames.length, (index) {
            final number = index + 1;
            final examples = profilesForWuku(number).length;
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
                  color: Color(0xFF4A2025),
                  fontWeight: FontWeight.w900,
                )),
                subtitle: Text(
                  '${active ? 'Sedang berlangsung' : 'Periode berikutnya'} • ${_format(start)} – ${_format(end)}\n'
                  'Contoh entri primbon 1988: $examples',
                ),
                trailing: active
                    ? const Icon(Icons.check_circle, color: Color(0xFF762434))
                    : const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => WukuDetailScreen(index: index, fromDate: now),
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 10),
          const Card(
            color: Color(0xFFFFF2D9),
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Struktur Pawukon: 30 wuku × 7 hari = 210 hari. Setiap wuku dimulai Minggu dan berakhir Sabtu. '
                'Keterangan primbon pada detail merupakan contoh weton tertentu dari naskah, bukan sifat universal '
                'orang yang lahir pada wuku tersebut.',
                style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class WukuDetailScreen extends StatelessWidget {
  final int index;
  final DateTime fromDate;

  const WukuDetailScreen({
    super.key,
    required this.index,
    required this.fromDate,
  });

  @override
  Widget build(BuildContext context) {
    final number = index + 1;
    final name = wukuNames[index];
    final start = PawukonDateEngine.occurrenceStart(number, fromDate);
    final end = start.add(const Duration(days: 6));
    final profiles = profilesForWuku(number);
    final days = List.generate(
      7,
      (i) => PawukonDateEngine.calculate(start.add(Duration(days: i))),
    );

    return Scaffold(
      appBar: AppBar(title: Text('Wuku $name')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF762434), Color(0xFF310F1A)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('WUKU $number DARI 30',
                  style: const TextStyle(color: Color(0xFFEFD69A), letterSpacing: 1.4)),
                const SizedBox(height: 8),
                Text(name, style: const TextStyle(
                  color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
                Text('${_format(start)} – ${_format(end)}',
                  style: const TextStyle(color: Color(0xFFFFE8B1))),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text('KETERANGAN WUKU DARI NASKAH',
            style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF702536), fontSize: 15)),
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFFFFFCF5),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: profiles.isEmpty
                  ? const Text(
                      'Belum ada contoh weton untuk wuku ini pada bagian naskah Depdikbud 1988 yang sudah ditranskripsi. '
                      'Nama dan siklus kalender tetap ditampilkan; tafsir tidak dibuat-buat.',
                      style: TextStyle(fontSize: 13, height: 1.5),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Berikut contoh entri yang ditranskripsikan dalam sumber. Keterangan terkait dengan weton yang disebut, bukan watak universal semua orang dalam wuku ini.',
                          style: TextStyle(fontSize: 12, height: 1.45),
                        ),
                        const SizedBox(height: 12),
                        ...profiles.map((p) => Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${p.exampleWeton} • sumber menulis “${p.sourceWukuName}”',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF742737),
                                )),
                              const SizedBox(height: 5),
                              Text(p.note, style: const TextStyle(fontSize: 12, height: 1.45)),
                              const SizedBox(height: 5),
                              Text('Dewa: ${p.deity}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                              Text('Burung: ${p.bird} • Pohon: ${p.tree}',
                                style: const TextStyle(fontSize: 11)),
                              Text('Depdikbud 1988, hlm. ${p.sourcePage}.',
                                style: const TextStyle(fontSize: 10, color: Color(0xFF806F5C))),
                            ],
                          ),
                        )),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),
          const Text('RINCIAN TUJUH HARI',
            style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF702536), fontSize: 15)),
          const SizedBox(height: 8),
          ...days.map((d) => Card(
            color: const Color(0xFFFFFCF5),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: const Color(0xFFF0E2C7),
                foregroundColor: const Color(0xFF762434),
                child: Text('${d.dayWithinWuku}'),
              ),
              title: Text('${d.weekday} ${d.pasaran}',
                style: const TextStyle(fontWeight: FontWeight.w900)),
              subtitle: Text(
                '${_format(d.date)} • neptu ${d.neptuTotal} • posisi ${d.position210}/210',
              ),
            ),
          )),
          const SizedBox(height: 10),
          const Card(
            color: Color(0xFFF4EAD8),
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Tanggal dihitung dari anchor BMKG 7 Desember 2025 = hari pertama Mandasia. '
                'Pasaran dan posisi wuku bergerak pada siklus 5 dan 210 hari. Ejaan sumber lama dapat berbeda dari ejaan BMKG.',
                style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _format(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';
