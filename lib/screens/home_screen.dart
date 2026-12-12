import 'package:flutter/material.dart';
import '../data/reference_data.dart';
import 'traditional_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('PADMA PAWUKON')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFF321C24),
            borderRadius: BorderRadius.circular(22),
          ),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('KALENDER KOSMOLOGI JAWA',
              style: TextStyle(color: Color(0xFFE9C982), letterSpacing: 1.2)),
            SizedBox(height: 12),
            Text('Pawukon • Weton • Primbon',
              style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Text('Kalkulasi offline dengan jejak sumber dan audit.',
              style: TextStyle(color: Color(0xFFE8DCC8))),
          ]),
        ),
        const SizedBox(height: 18),
        _tile(context, Icons.calculate_outlined, 'Kalkulator Wuku Tradisional',
          'Metode neptu terdokumentasi; tabel dapat diaudit.'),
        _tile(context, Icons.calendar_month, 'Kalender Pawukon',
          '210 posisi • 30 wuku • 7 hari. Memerlukan tabel sumber terverifikasi.'),
        _tile(context, Icons.auto_stories, 'Ensiklopedia 30 Wuku',
          wukuNames.join(' • ')),
        _tile(context, Icons.numbers, 'Neptu Weton',
          'Saptawara + Pancawara. Contoh nilai tersedia offline.'),
        _tile(context, Icons.menu_book, 'Referensi & Pakem',
          'Pisahkan sumber penelitian, variasi daerah, dan interpretasi.'),
      ],
    ),
  );

  Widget _tile(BuildContext context, IconData icon, String title, String subtitle) =>
    Card(
      child: ListTile(
        leading: Icon(icon, color: const Color(0xFF8B2635)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          if (title.startsWith('Kalkulator')) {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const TraditionalScreen()));
          }
        },
      ),
    );
}
