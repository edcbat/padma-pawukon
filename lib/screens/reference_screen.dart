import 'package:flutter/material.dart';
import '../data/reference_data.dart';

class ReferenceScreen extends StatelessWidget {
  const ReferenceScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sumber & Pakem')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      _section('METODE PERHITUNGAN YANG DIMODELKAN',
        'Rumus penelitian yang disediakan: tanggal + neptu bulan + neptu abad + neptu tahun. '
        'Hasil dinormalisasi ke indeks 1–210. Rumus ini dicatat sebagai salah satu metode penelitian, bukan satu-satunya pakem universal.'),
      _section('RUJUKAN AWAL UNTUK DITELAAH',
        'Wisnu Adisukma, “Hermeneutika Pawukon Jawa” (rujukan penelitian yang disebut dalam catatan proyek). '
        'Edisi lengkap, halaman, tabel, dan data bibliografis final masih harus diperiksa sebelum dijadikan sumber final aplikasi.'),
      _section('NEPTU SAPTAWARA', weekdays.map((d) => '$d: ${weekdayNeptu[d]}').join('\n')),
      _section('NEPTU PANCawARA', pasarans.map((p) => '$p: ${pasaranNeptu[p]}').join('\n')),
      _section('DAFTAR 30 WUKU', wukuNames.asMap().entries.map((e) => '${e.key + 1}. ${e.value}').join('\n')),
      const Card(color: Color(0xFFFFF2D9), child: Padding(
        padding: EdgeInsets.all(15),
        child: Text(
          'STATUS AUDIT DATA: belum final. Tabel neptu bulan/abad/tahun, titik acuan historis, '
          'serta susunan 210 posisi lengkap harus dilengkapi kutipan halaman dan diuji silang. '
          'Data yang belum diverifikasi tidak disajikan sebagai fakta pasti.',
          style: TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF68543F)),
        ),
      )),
    ]),
  );

  Widget _section(String title, String body) => Card(
    color: const Color(0xFFFFFCF5), margin: const EdgeInsets.only(bottom: 12),
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: Color(0xFF742737),
          fontWeight: FontWeight.w900, letterSpacing: 1.0, fontSize: 11)),
        const SizedBox(height: 9),
        Text(body, style: const TextStyle(height: 1.5, fontSize: 13)),
      ],
    )),
  );
}
