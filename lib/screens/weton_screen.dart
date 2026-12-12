import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/pawukon_date_engine.dart';
import '../data/database_helper.dart';
import '../data/wuku_profiles.dart';

class WetonScreen extends StatefulWidget {
  const WetonScreen({super.key});
  @override
  State<WetonScreen> createState() => _WetonScreenState();
}

class _WetonScreenState extends State<WetonScreen> {
  DateTime selectedDate = DateTime.now();
  bool afterMaghrib = false;
  bool saving = false;

  DateTime get effectiveDate =>
      selectedDate.add(Duration(days: afterMaghrib ? 1 : 0));
  PawukonDateResult get birth =>
      PawukonDateEngine.calculate(effectiveDate);
  PawukonDateResult get naas =>
      PawukonDateEngine.calculatePersonalNaas(birth);

  String formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')} ${monthNames[d.month - 1]} ${d.year}';

  Future<void> chooseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(1800),
      lastDate: DateTime(2200),
      helpText: 'Pilih tanggal lahir',
    );
    if (picked != null) setState(() => selectedDate = picked);
  }

  Future<void> saveResult() async {
    setState(() => saving = true);
    try {
      await DatabaseHelper.instance.saveCalculation(
        inputDate: effectiveDate.toIso8601String().split('T').first,
        methodId: 'weton_auto_bmkg_anchor_naas_wangkes_sidorejo',
        rawTotal: birth.neptuTotal,
        pawukonIndex: birth.position210,
        resultJson: jsonEncode({
          'date': effectiveDate.toIso8601String().split('T').first,
          'afterMaghribAdjustment': afterMaghrib,
          'weekday': birth.weekday,
          'pasaran': birth.pasaran,
          'neptu': birth.neptuTotal,
          'wuku': birth.wuku,
          'wukuNumber': birth.wukuNumber,
          'dayWithinWuku': birth.dayWithinWuku,
          'cyclePosition': birth.position210,
          'wukuStartDate': birth.wukuStartDate.toIso8601String().split('T').first,
          'wukuEndDate': birth.wukuEndDate.toIso8601String().split('T').first,
          'naasDate': naas.date.toIso8601String().split('T').first,
          'naasWeekday': naas.weekday,
          'naasPasaran': naas.pasaran,
          'naasMethod': 'inclusive-neptu-wangkes-sidorejo',
        }),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hasil weton tersimpan di Riwayat Hitung.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan: $e')),
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profiles = profilesForWuku(birth.wukuNumber);
    final weekRows = List.generate(7, (i) =>
      PawukonDateEngine.calculate(
        birth.wukuStartDate.add(Duration(days: i))));

    return Scaffold(
      appBar: AppBar(title: const Text('Weton, Naas & Wuku')),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        _intro(),
        const SizedBox(height: 14),
        _dateCard(),
        const SizedBox(height: 14),
        _wetonCard(),
        const SizedBox(height: 14),
        _wukuCard(profiles, weekRows),
        const SizedBox(height: 14),
        _naasCard(),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF792637),
            foregroundColor: const Color(0xFFFFE8B1),
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: saving ? null : saveResult,
          icon: const Icon(Icons.save_outlined),
          label: Text(saving ? 'Menyimpan…' : 'Simpan hasil ke riwayat'),
        ),
        const SizedBox(height: 12),
        _methodCard(),
      ]),
    );
  }

  Widget _intro() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF762434), Color(0xFF310F1A)]),
      borderRadius: BorderRadius.circular(20),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('KALKULATOR TANGGAL KELAHIRAN',
          style: TextStyle(color: Color(0xFFEFD69A), letterSpacing: 1.4, fontSize: 10)),
        SizedBox(height: 8),
        Text('Hari • Pasaran • Naas • Wuku',
          style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
        SizedBox(height: 6),
        Text('Satu tanggal menghasilkan weton, jumlah neptu, posisi wuku, dan hitungan naas dengan metode yang dinyatakan.',
          style: TextStyle(color: Color(0xFFF3E8D7), fontSize: 12, height: 1.4)),
      ],
    ),
  );

  Widget _dateCard() => Card(
    color: const Color(0xFFFFFCF5),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('TANGGAL LAHIR',
          style: TextStyle(color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.calendar_month, color: Color(0xFF762434)),
          title: Text(formatDate(selectedDate),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          subtitle: const Text('Tanggal Masehi yang dipilih'),
          trailing: OutlinedButton(onPressed: chooseDate, child: const Text('Ubah')),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: afterMaghrib,
          activeColor: const Color(0xFF762434),
          onChanged: (v) => setState(() => afterMaghrib = v),
          title: const Text('Lahir setelah Magrib'),
          subtitle: const Text('Pakai penyesuaian satu hari jika pakem keluarga Anda memulai dina setelah matahari terbenam.'),
        ),
        if (afterMaghrib)
          Text('Tanggal kalender untuk hitungan: ${formatDate(effectiveDate)}',
            style: const TextStyle(color: Color(0xFF762434), fontWeight: FontWeight.bold)),
      ]),
    ),
  );

  Widget _wetonCard() => Card(
    color: const Color(0xFFF2E7D2),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('HASIL WETON KELAHIRAN',
          style: TextStyle(color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        const SizedBox(height: 10),
        Text('${birth.weekday} ${birth.pasaran}',
          style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900, color: Color(0xFF4A2025))),
        const SizedBox(height: 8),
        _valueRow('Neptu saptawara • ${birth.weekday}', birth.weekdayNeptu),
        _valueRow('Neptu pancawara • ${birth.pasaran}', birth.pasaranNeptu),
        const Divider(height: 24),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Jumlah neptu', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          Text('${birth.neptuTotal}',
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Color(0xFF762434))),
        ]),
      ]),
    ),
  );

  Widget _wukuCard(List<WukuProfile> profiles, List<PawukonDateResult> days) => Card(
    color: const Color(0xFFFFFCF5),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('WUKU KELAHIRAN',
          style: TextStyle(color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        const SizedBox(height: 8),
        Text(birth.wuku,
          style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900, color: Color(0xFF4A2025))),
        Text('Wuku ke-${birth.wukuNumber} dari 30 • hari ke-${birth.dayWithinWuku} dari 7',
          style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF7A2635))),
        Text('Posisi Pawukon ${birth.position210}/210',
          style: const TextStyle(color: Color(0xFF806F5C), fontSize: 12)),
        const SizedBox(height: 6),
        Text('Rentang: ${formatDate(birth.wukuStartDate)} – ${formatDate(birth.wukuEndDate)}',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        const Divider(height: 24),
        const Text('KETERANGAN PRIMBON',
          style: TextStyle(color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1)),
        const SizedBox(height: 6),
        if (profiles.isEmpty)
          const Text(
            'Dalam bagian sumber Depdikbud 1988 yang sudah ditranskripsi, belum ada contoh weton yang dipetakan untuk wuku ini. Keterangan tidak diisi dengan tebakan.',
            style: TextStyle(fontSize: 12, height: 1.45, color: Color(0xFF554637)))
        else ...[
          const Text(
            'Contoh entri dalam naskah lama (bukan sifat universal semua orang yang lahir pada wuku ini):',
            style: TextStyle(fontSize: 11, height: 1.4, color: Color(0xFF806F5C))),
          const SizedBox(height: 8),
          ...profiles.map((p) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p.exampleWeton} • ${p.sourceWukuName}',
                style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF742737))),
              Text(p.note, style: const TextStyle(fontSize: 12, height: 1.45)),
              Text('Dewa: ${p.deity} • Burung: ${p.bird} • Pohon: ${p.tree}',
                style: const TextStyle(fontSize: 10, height: 1.4, color: Color(0xFF806F5C))),
              Text('Depdikbud 1988, hlm. ${p.sourcePage}.',
                style: const TextStyle(fontSize: 10, color: Color(0xFF806F5C))),
            ]),
          )),
        ],
        const Divider(height: 24),
        const Text('TUJUH HARI DALAM WUKU',
          style: TextStyle(color: Color(0xFF742737), fontWeight: FontWeight.w900, fontSize: 11)),
        const SizedBox(height: 6),
        ...days.map((row) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            SizedBox(width: 80, child: Text(row.weekday, style: const TextStyle(fontWeight: FontWeight.w700))),
            Expanded(child: Text('${row.pasaran} • neptu ${row.neptuTotal}')),
            if (row.date == birth.date)
              const Icon(Icons.person_pin_circle, size: 18, color: Color(0xFF762434)),
          ]),
        )),
      ]),
    ),
  );

  Widget _naasCard() => Card(
    color: const Color(0xFFFFF2D9),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('HARI NAAS / WANGKÈS PRIBADI',
          style: TextStyle(color: Color(0xFF742737), fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        const SizedBox(height: 8),
        Text('${naas.weekday} ${naas.pasaran}',
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF4A2025))),
        Text('Tanggal: ${formatDate(naas.date)}',
          style: const TextStyle(fontWeight: FontWeight.w700)),
        Text('Neptu weton naas: ${naas.neptuTotal}',
          style: const TextStyle(fontSize: 12, color: Color(0xFF806F5C))),
        const SizedBox(height: 8),
        const Text(
          'Metode Wangkès: hitung jumlah neptu weton kelahiran secara inklusif, mulai dari hari lahir. Ini satu metode lokal yang didokumentasikan pada penelitian tradisi weton Desa Sidorejo, Kedungadem, Bojonegoro; bukan aturan universal.',
          style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
        ),
      ]),
    ),
  );

  Widget _methodCard() => const Card(
    color: Color(0xFFF5EBDD),
    child: Padding(
      padding: EdgeInsets.all(14),
      child: Text(
        'AUDIT METODE: Saptawara, pasaran, dan wuku dihitung dari anchor BMKG 7 Desember 2025 = Minggu Pon, hari pertama Wuku 14 Mandasia. Naas dihitung terpisah memakai metode Wangkès penelitian Sidorejo. Tafsir primbon adalah tradisi, bukan kepastian sifat atau nasib.',
        style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF68543F)),
      ),
    ),
  );

  Widget _valueRow(String label, int value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Expanded(child: Text(label)),
      Text('$value', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
    ]),
  );
}

const monthNames = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];
