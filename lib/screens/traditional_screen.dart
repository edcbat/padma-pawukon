import 'package:flutter/material.dart';
import '../services/traditional_calculator.dart';
import '../services/cycle_math.dart';
import '../data/database_helper.dart';

class TraditionalScreen extends StatefulWidget {
  const TraditionalScreen({super.key});
  @override
  State<TraditionalScreen> createState() => _TraditionalScreenState();
}

class _TraditionalScreenState extends State<TraditionalScreen> {
  final day = TextEditingController(text: '17');
  final month = TextEditingController(text: '151');
  final century = TextEditingController(text: '180');
  final year = TextEditingController(text: '33');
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
    child: TextField(controller: controller, keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder())),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Petungan Wuku Tradisional')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Metode penelitian: tanggal + neptu bulan + neptu abad + neptu tahun.',
        style: TextStyle(fontSize: 15)),
      const SizedBox(height: 8),
      const Text('Masukkan nilai dari tabel neptu dan pakem yang dipilih. Nilai contoh terisi untuk mereproduksi contoh uji 17-11-1981.',
        style: TextStyle(color: Colors.black54)),
      const SizedBox(height: 16),
      field('Tanggal lahir (1–31)', day),
      field('Neptu bulan', month),
      field('Neptu abad', century),
      field('Neptu tahun', year),
      FilledButton(onPressed: saving ? null : calculate, child: Text(saving ? 'Menyimpan…' : 'Hitung & simpan')),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: Colors.red))),
      if (result != null) Card(margin: const EdgeInsets.only(top: 18), child: Padding(
        padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('HASIL PERHITUNGAN', style: TextStyle(fontWeight: FontWeight.bold)),
          Text('${result!.rawTotal}', style: const TextStyle(fontSize: 32)),
          Text('Indeks Pawukon: ${result!.pawukonIndex}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          Text('Kelompok wuku ke-${CycleMath.wukuNumberFromIndex(result!.pawukonIndex)}'),
          const SizedBox(height: 8),
          const Text('Nama wuku, hari, dan pasaran belum ditampilkan karena tabel 210 posisi beserta sumber primer belum seluruhnya diverifikasi.'),
        ]),
      )),
    ]),
  );
}
