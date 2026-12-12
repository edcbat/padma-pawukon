import 'package:flutter/material.dart';
import '../data/reference_data.dart';

class WukuScreen extends StatelessWidget {
  const WukuScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ensiklopedia 30 Wuku')),
    body: ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: wukuNames.length,
      itemBuilder: (context, index) {
        final first = index * 7 + 1;
        return Card(
          color: const Color(0xFFFFFCF5),
          child: ListTile(
            leading: CircleAvatar(backgroundColor: const Color(0xFF762434),
              foregroundColor: const Color(0xFFFFE8B1), child: Text('${index + 1}')),
            title: Text(wukuNames[index], style: const TextStyle(
              color: Color(0xFF4A2025), fontWeight: FontWeight.w900)),
            subtitle: Text('Bagian ke-${index + 1} • Posisi $first–${first + 6}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => WukuDetailScreen(index: index))),
          ),
        );
      },
    ),
  );
}

class WukuDetailScreen extends StatelessWidget {
  final int index;
  const WukuDetailScreen({super.key, required this.index});

  @override
  Widget build(BuildContext context) {
    final first = index * 7 + 1;
    return Scaffold(
      appBar: AppBar(title: Text('Wuku ${wukuNames[index]}')),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF762434), Color(0xFF310F1A)]),
            borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('WUKU ${index + 1}', style: const TextStyle(color: Color(0xFFEFD69A), letterSpacing: 1.4)),
            const SizedBox(height: 8),
            Text(wukuNames[index], style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
            Text('Posisi siklus $first–${first + 6}', style: const TextStyle(color: Color(0xFFFFE8B1))),
          ]),
        ),
        const SizedBox(height: 16),
        const Text('Tujuh hari dalam bagian wuku',
          style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF702536), fontSize: 16)),
        const SizedBox(height: 8),
        ...List.generate(7, (d) => Card(
          color: const Color(0xFFFFFCF5),
          child: ListTile(
            leading: CircleAvatar(backgroundColor: const Color(0xFFF0E2C7),
              foregroundColor: const Color(0xFF762434), child: Text('${d + 1}')),
            title: Text(weekdays[d], style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('Posisi Pawukon ${first + d}'),
          ),
        )),
        const SizedBox(height: 10),
        const Card(color: Color(0xFFF4EAD8), child: Padding(
          padding: EdgeInsets.all(14),
          child: Text(
            'Entri ini memuat nama dan urutan struktural wuku. Uraian watak, dewa pelindung, '
            'ramalan, dan tafsir primbon belum ditambahkan karena memerlukan rujukan tertulis '
            'yang jelas dan dapat dibandingkan antar-pakem.',
            style: TextStyle(fontSize: 12, height: 1.45, color: Color(0xFF68543F)),
          ),
        )),
      ]),
    );
  }
}
