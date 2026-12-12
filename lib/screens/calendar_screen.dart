import 'package:flutter/material.dart';
import '../data/reference_data.dart';
import '../widgets/batik_pattern.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  int position = 1;
  int get wukuIndex => (position - 1) ~/ 7;
  int get dayIndex => (position - 1) % 7;

  void move(int delta) =>
      setState(() => position = ((position - 1 + delta) % 210) + 1);

  @override
  Widget build(BuildContext context) {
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
              const Text('PENJELAJAH SIKLUS 210 HARI',
                style: TextStyle(color: Color(0xFFEFD69A), fontSize: 10, letterSpacing: 1.5)),
              const SizedBox(height: 10),
              Text('Posisi $position dari 210', style: const TextStyle(
                color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
              const SizedBox(height: 14),
              Text(wukuNames[wukuIndex], style: const TextStyle(
                color: Color(0xFFFFE7B0), fontSize: 30, fontWeight: FontWeight.bold)),
              Text(weekdays[dayIndex], style: const TextStyle(color: Colors.white, fontSize: 17)),
              const SizedBox(height: 8),
              Text('Wuku ke-${wukuIndex + 1} • Hari ke-${dayIndex + 1} dalam wuku',
                style: const TextStyle(color: Color(0xFFE8D9C2), fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 16),
          Card(color: const Color(0xFFFFFCF5), child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('PILIH POSISI SIKLUS', style: TextStyle(
                color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1.2)),
              Slider(
                min: 1, max: 210, divisions: 209, value: position.toDouble(),
                label: '$position', activeColor: const Color(0xFF792637),
                onChanged: (v) => setState(() => position = v.round())),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                OutlinedButton.icon(onPressed: position > 1 ? () => move(-1) : null,
                  icon: const Icon(Icons.chevron_left), label: const Text('Sebelumnya')),
                FilledButton.icon(onPressed: position < 210 ? () => move(1) : null,
                  icon: const Icon(Icons.chevron_right), label: const Text('Berikutnya')),
              ]),
              Wrap(spacing: 8, children: [
                OutlinedButton(onPressed: () => setState(() => position = 1), child: const Text('Awal')),
                OutlinedButton(onPressed: () => setState(() => position = 105), child: const Text('Tengah')),
                OutlinedButton(onPressed: () => setState(() => position = 210), child: const Text('Akhir')),
              ]),
            ]),
          )),
          const SizedBox(height: 12),
          const Card(color: Color(0xFFF4EAD8), child: Padding(
            padding: EdgeInsets.all(14),
            child: Text(
              'Penjelajah ini menampilkan struktur 30 wuku × 7 hari = 210 posisi. '
              'Konversi tanggal Masehi ke posisi Pawukon belum diaktifkan karena memerlukan '
              'titik acuan kalender dan tabel pakem yang sudah diverifikasi. Pasaran tidak ditebak.',
              style: TextStyle(fontSize: 12, height: 1.45, color: Color(0xFF68543F)),
            ),
          )),
          const SizedBox(height: 12),
          const Text('PILIH WUKU', style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF702536))),
          ...List.generate(wukuNames.length, (i) {
            final first = i * 7 + 1;
            final selected = i == wukuIndex;
            return Card(
              color: selected ? const Color(0xFFF0DFBE) : const Color(0xFFFFFCF5),
              child: ListTile(
                leading: CircleAvatar(backgroundColor: const Color(0xFF762434),
                  foregroundColor: const Color(0xFFFFE6B2), child: Text('${i + 1}')),
                title: Text(wukuNames[i], style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('Posisi $first–${first + 6}'),
                trailing: selected ? const Icon(Icons.check_circle, color: Color(0xFF762434)) : const Icon(Icons.chevron_right),
                onTap: () => setState(() => position = first),
              ),
            );
          }),
        ]),
      ]),
    );
  }
}
