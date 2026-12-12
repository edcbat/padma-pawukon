import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../services/traditional_calculator.dart';
import '../services/cycle_math.dart';
import '../data/database_helper.dart';
import '../widgets/batik_pattern.dart';

class TraditionalScreen extends StatefulWidget {
  const TraditionalScreen({super.key});
  @override
  State<TraditionalScreen> createState() => _TraditionalScreenState();
}

class _TraditionalScreenState extends State<TraditionalScreen> {
  final day = TextEditingController();
  final month = TextEditingController();
  final century = TextEditingController();
  final year = TextEditingController();
  TraditionalResult? result;
  String? error;
  bool saving = false;

  @override
  void dispose() {
    day.dispose();
    month.dispose();
    century.dispose();
    year.dispose();
    super.dispose();
  }

  int? parse(TextEditingController c) => int.tryParse(c.text.trim());

  Future<void> calculate() async {
    try {
      final d = parse(day), m = parse(month), c = parse(century), y = parse(year);
      if (d == null || m == null || c == null || y == null) {
        throw const FormatException('Isi semua nilai dengan angka.');
      }
      final r = TraditionalCalculator.calculate(
        dayOfMonth: d, monthNeptu: m, centuryNeptu: c, yearNeptu: y);
      setState(() { result = r; error = null; saving = true; });
      await DatabaseHelper.instance.saveCalculation(
        inputDate: 'tanggal=$d',
        methodId: 'hermeneutika_pawukon_research_formula',
        rawTotal: r.rawTotal,
        pawukonIndex: r.pawukonIndex,
        resultJson: '{"index":${r.pawukonIndex},"wukuNumber":${CycleMath.wukuNumberFromIndex(r.pawukonIndex)},"status":"index_only_unverified_mapping"}',
      );
      if (mounted) setState(() => saving = false);
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); result = null; saving = false; });
    }
  }

  Widget field(String label, TextEditingController controller) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: const Color(0xFFFFFCF5),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFDCCBAA))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFDCCBAA))),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Petungan Wuku'),
      actions: [Padding(padding: const EdgeInsets.only(right: 14),
        child: SvgPicture.asset('assets/branding/gunungan.svg', width: 38, height: 38))],
    ),
    body: Stack(children: [
      Positioned.fill(child: BatikKawungPattern(
        color: const Color(0x147A2635))),
      ListView(padding: const EdgeInsets.all(18), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF762434), Color(0xFF3D131E)]),
            borderRadius: BorderRadius.circular(20)),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('PETUNGAN TRADISIONAL',
              style: TextStyle(color: Color(0xFFEFD69A), letterSpacing: 1.7,
                fontSize: 10, fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Text('Hitung indeks Pawukon',
              style: TextStyle(color: Colors.white, fontSize: 22,
                fontWeight: FontWeight.w900)),
            SizedBox(height: 6),
            Text('Masukkan nilai sesuai tabel neptu dan pakem rujukan yang digunakan.',
              style: TextStyle(color: Color(0xFFF3E8D7), fontSize: 12, height: 1.4)),
          ]),
        ),
        const SizedBox(height: 16),
        Card(
          color: const Color(0xFFF8F0E0),
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE0D0B3))),
          child: Padding(padding: const EdgeInsets.all(16), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('DATA PERHITUNGAN',
                style: TextStyle(letterSpacing: 1.4, fontSize: 10,
                  color: Color(0xFF742737), fontWeight: FontWeight.w900)),
              const SizedBox(height: 14),
              field('Tanggal (1–31)', day),
              field('Neptu bulan', month),
              field('Neptu abad', century),
              field('Neptu tahun', year),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF792637),
                  foregroundColor: const Color(0xFFFFE8B1),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                onPressed: saving ? null : calculate,
                icon: const Icon(Icons.auto_awesome),
                label: Text(saving ? 'Menyimpan…' : 'Hitung & simpan'),
              ),
            ],
          )),
        ),
        if (error != null) Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(error!, style: const TextStyle(color: Colors.red))),
        if (result != null) Card(
          margin: const EdgeInsets.only(top: 16),
          color: const Color(0xFFFFFCF5),
          child: Padding(padding: const EdgeInsets.all(18), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('HASIL PERHITUNGAN',
                style: TextStyle(letterSpacing: 1.3, color: Color(0xFF7A2635),
                  fontSize: 10, fontWeight: FontWeight.w900)),
              Text('${result!.rawTotal}',
                style: const TextStyle(fontSize: 32, color: Color(0xFF4A2025),
                  fontWeight: FontWeight.w900)),
              Text('Indeks Pawukon: ${result!.pawukonIndex}',
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              Text('Kelompok wuku ke-${CycleMath.wukuNumberFromIndex(result!.pawukonIndex)}'),
              const SizedBox(height: 10),
              const Text('Hasil ini adalah indeks siklus. Nama wuku, hari, dan pasaran belum dipetakan karena tabel 210 posisi beserta sumber primer masih dalam tahap verifikasi.',
                style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF7A6856))),
            ],
          )),
        ),
      ]),
    ]),
  );
}
