import 'package:flutter/material.dart';
import '../data/reference_data.dart';
import '../services/neptu_service.dart';

class WetonScreen extends StatefulWidget {
  const WetonScreen({super.key});
  @override
  State<WetonScreen> createState() => _WetonScreenState();
}

class _WetonScreenState extends State<WetonScreen> {
  DateTime selectedDate = DateTime.now();
  String selectedPasaran = pasarans.first;
  String get weekdayName => weekdays[selectedDate.weekday % 7];
  int get weekdayValue => weekdayNeptu[weekdayName]!;
  int get pasaranValue => pasaranNeptu[selectedPasaran]!;
  int get total => NeptuService.weton(weekdayName, selectedPasaran);

  Future<void> chooseDate() async {
    final picked = await showDatePicker(
      context: context, initialDate: selectedDate,
      firstDate: DateTime(1900), lastDate: DateTime(2100),
      helpText: 'Pilih tanggal untuk menghitung saptawara');
    if (picked != null) setState(() => selectedDate = picked);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Weton & Neptu')),
    body: ListView(padding: const EdgeInsets.all(18), children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF762434), Color(0xFF310F1A)]),
          borderRadius: BorderRadius.circular(20)),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('KALKULATOR WETON', style: TextStyle(color: Color(0xFFEFD69A), letterSpacing: 1.4, fontSize: 10)),
          SizedBox(height: 8),
          Text('Saptawara + Pancawara', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
          SizedBox(height: 6),
          Text('Hari Masehi dihitung otomatis. Pilih pasaran sesuai kalender atau sumber yang Anda gunakan.',
            style: TextStyle(color: Color(0xFFF3E8D7), fontSize: 12, height: 1.4)),
        ]),
      ),
      const SizedBox(height: 16),
      Card(color: const Color(0xFFFFFCF5), child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('TANGGAL', style: TextStyle(color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1.2)),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_month, color: Color(0xFF762434)),
            title: Text('${selectedDate.day.toString().padLeft(2, '0')}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.year}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            subtitle: Text('Saptawara: $weekdayName'),
            trailing: OutlinedButton(onPressed: chooseDate, child: const Text('Ubah')),
          ),
          const Divider(),
          const Text('PILIH PASARAN', style: TextStyle(color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1.2)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: selectedPasaran,
            decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Pasaran'),
            items: pasarans.map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
            onChanged: (v) { if (v != null) setState(() => selectedPasaran = v); },
          ),
        ]),
      )),
      const SizedBox(height: 14),
      Card(color: const Color(0xFFF2E7D2), child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('HASIL NEPTU', style: TextStyle(color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1.2)),
          const SizedBox(height: 12),
          _valueRow('Saptawara • $weekdayName', weekdayValue),
          _valueRow('Pancawara • $selectedPasaran', pasaranValue),
          const Divider(height: 24),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Jumlah neptu', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            Text('$total', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Color(0xFF762434))),
          ]),
        ]),
      )),
      const SizedBox(height: 12),
      const Card(color: Color(0xFFFFF5E5), child: Padding(
        padding: EdgeInsets.all(14),
        child: Text(
          'Pasaran pada versi ini dipilih manual, bukan dihitung otomatis. Saptawara dihitung '
          'dari tanggal Masehi. Konversi tanggal ke Pancawara menunggu titik acuan yang '
          'terverifikasi. Pastikan pilihan pasaran sesuai kalender rujukan Anda.',
          style: TextStyle(fontSize: 12, height: 1.45, color: Color(0xFF68543F)),
        ),
      )),
    ]),
  );

  Widget _valueRow(String label, int value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Expanded(child: Text(label)),
      Text('$value', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
    ]),
  );
}
