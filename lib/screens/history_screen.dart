import 'dart:convert';
import 'package:flutter/material.dart';
import '../data/database_helper.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<Map<String, Object?>>> records;
  @override
  void initState() { super.initState(); records = DatabaseHelper.instance.history(); }
  void refresh() => setState(() => records = DatabaseHelper.instance.history());

  Future<void> clearHistory() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus semua riwayat?'),
        content: const Text('Catatan perhitungan pada perangkat ini akan dihapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok == true) { await DatabaseHelper.instance.clearHistory(); refresh(); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Riwayat Hitung'), actions: [
      IconButton(tooltip: 'Hapus semua riwayat', onPressed: clearHistory, icon: const Icon(Icons.delete_outline)),
    ]),
    body: FutureBuilder<List<Map<String, Object?>>>(
      future: records,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('Gagal membaca riwayat: ${snapshot.error}'));
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) {
          return const Center(child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.history, size: 52, color: Color(0xFF9B8064)),
            SizedBox(height: 12),
            Text('Belum ada riwayat perhitungan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            SizedBox(height: 6),
            Text('Hasil dari Petungan Wuku akan tersimpan di sini.',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
          ]),
        ));
        }
        return RefreshIndicator(
          onRefresh: () async => refresh(),
          child: ListView.builder(
            padding: const EdgeInsets.all(14), itemCount: rows.length,
            itemBuilder: (context, index) {
              final row = rows[index];
              final created = DateTime.tryParse(row['created_at']?.toString() ?? '');
              final raw = row['result_json']?.toString() ?? '{}';
              Map<String, dynamic> result;
              try { result = jsonDecode(raw) as Map<String, dynamic>; } catch (_) { result = {}; }
              return Card(color: const Color(0xFFFFFCF5), child: ListTile(
                leading: const CircleAvatar(backgroundColor: Color(0xFFF0E2C7),
                  child: Icon(Icons.calculate, color: Color(0xFF762434))),
                title: Text('Indeks Pawukon: ${row['pawukon_index'] ?? '-'}',
                  style: const TextStyle(fontWeight: FontWeight.w900)),
                subtitle: Text('Metode: ${row['method_id']}\n${created == null ? '' : created.toLocal().toString().substring(0, 16)}'),
                isThreeLine: true, trailing: const Icon(Icons.chevron_right),
                onTap: () => showDialog<void>(context: context, builder: (context) => AlertDialog(
                  title: const Text('Detail perhitungan'),
                  content: Text('Input: ${row['input_date']}\nTotal: ${row['raw_total']}\n'
                    'Indeks: ${row['pawukon_index']}\nData: ${const JsonEncoder.withIndent('  ').convert(result)}'),
                  actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Tutup'))],
                )),
              ));
            },
          ),
        );
      },
    ),
  );
}
