import 'package:flutter/material.dart';
import '../services/pawukon_date_engine.dart';
import '../widgets/batik_pattern.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime selectedDate = DateTime.now();
  PawukonDateResult get result => PawukonDateEngine.calculate(selectedDate);

  String formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';

  Future<void> chooseDate() async {
    final picked = await showDatePicker(
      context: context, initialDate: selectedDate,
      firstDate: DateTime(1800), lastDate: DateTime(2200),
      helpText: 'Pilih tanggal Masehi',
    );
    if (picked != null) setState(() => selectedDate = picked);
  }

  void shift(int days) =>
      setState(() => selectedDate = selectedDate.add(Duration(days: days)));

  @override
  Widget build(BuildContext context) {
    final r = result;
    return Scaffold(
      appBar: AppBar(title: const Text('Kalender Pawukon')),
      body: Stack(children: [
        Positioned.fill(child: BatikKawungPattern(color: const Color(0x127A2635))),
        ListView(padding: const EdgeInsets.all(18), children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF762434), Color(0xFF310F1A)]),
              borderRadius: BorderRadius.circular(20)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('KALENDER PAWUKON BERDASARKAN TANGGAL',
                style: TextStyle(color: Color(0xFFEFD69A), fontSize: 10, letterSpacing: 1.4)),
              const SizedBox(height: 10),
              Text(formatDate(r.date), style: const TextStyle(
                color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text('${r.weekday} ${r.pasaran}', style: const TextStyle(
                color: Color(0xFFFFE7B0), fontSize: 21, fontWeight: FontWeight.bold)),
              Text('Wuku ${r.wuku} • hari ke-${r.dayWithinWuku}/7',
                style: const TextStyle(color: Colors.white, fontSize: 17)),
              Text('Posisi ${r.position210}/210 • neptu ${r.neptuTotal}',
                style: const TextStyle(color: Color(0xFFE8D9C2), fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 16),
          Card(color: const Color(0xFFFFFCF5), child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('PILIH TANGGAL', style: TextStyle(
                color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1.2)),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: chooseDate,
                icon: const Icon(Icons.calendar_month),
                label: Text('Pilih tanggal • ${formatDate(selectedDate)}')),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                OutlinedButton.icon(onPressed: () => shift(-1),
                  icon: const Icon(Icons.chevron_left), label: const Text('Sehari sebelumnya')),
                FilledButton.icon(onPressed: () => shift(1),
                  icon: const Icon(Icons.chevron_right), label: const Text('Sehari berikutnya')),
              ]),
              OutlinedButton(onPressed: () => setState(() => selectedDate = DateTime.now()),
                child: const Text('Kembali ke hari ini')),
            ]),
          )),
          const SizedBox(height: 12),
          Card(color: const Color(0xFFF4EAD8), child: Padding(
            padding: const EdgeInsets.all(15),
            child: Text(
              'Wuku ${r.wuku} berlangsung ${formatDate(r.wukuStartDate)} sampai ${formatDate(r.wukuEndDate)}. '
              'Tanggal ini hari ke-${r.dayWithinWuku} dalam wuku dan posisi ${r.position210} dari 210.',
              style: const TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF68543F)),
            ),
          )),
        ]),
      ]),
    );
  }
}
