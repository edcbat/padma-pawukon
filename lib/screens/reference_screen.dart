import 'package:flutter/material.dart';
import '../data/reference_data.dart';
import '../data/wuku_profiles.dart';

class ReferenceScreen extends StatelessWidget {
  const ReferenceScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sumber & Pakem')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      _section('ANCHOR KALENDER',
        'Almanak BMKG 2025 mencatat 7 Desember 2025 sebagai Minggu Pon, Wuku 14 Mandasia. '
        'Tanggal itu menjadi titik acuan untuk memproyeksikan siklus pasaran lima hari dan Pawukon 210 hari. '
        'Nama wuku di aplikasi mengikuti daftar BMKG; beberapa ejaan naskah lama dicatat sebagai variasi.'),
      _section('RUMUS WETON',
        'Saptawara dihitung dari tanggal Masehi. Pancawara bergerak dalam siklus lima hari dari anchor Minggu Pon, 7 Desember 2025. '
        'Neptu weton = neptu saptawara + neptu pancawara. Mesin tanggal yang sama dipakai oleh card Weton, Kalender, dan detail Wuku.'),
      _section('NAAS PRIBADI / WANGKÈS',
        'Aplikasi menampilkan satu metode yang dicatat dalam penelitian tradisi weton Desa Sidorejo, Kedungadem, Bojonegoro: '
        'jumlah neptu dihitung inklusif mulai dari weton kelahiran. Contoh penelitian: Selasa Wage (7) menghasilkan Senin Kliwon. '
        'Ini bukan pakem universal, bukan naas bulanan, dan bukan hari geblag.'),
      _section('BATAS PERGANTIAN HARI',
        'Tanggal sipil menjadi standar awal. Sebagian keluarga memilih hitungan hari setelah Magrib. '
        'Karena itu tersedia pilihan penyesuaian satu hari; pengguna perlu mengikuti pakem keluarga atau sumber yang dipakai. '
        'Buku Primbon Pawukon Bayi Lahir 1988 juga menjelaskan permulaan hari dari munculnya matahari.'),
      _section('PROFIL WUKU DARI SUMBER 1988',
        'Bagian II.A dalam Primbon Pawukon Bayi Lahir memuat contoh entri berdasarkan hari dan pasaran kelahiran. '
        'Aplikasi hanya menampilkan contoh yang memiliki pasangan weton dan nama wuku dalam transkripsi; contoh itu tidak dianggap '
        'watak universal. Saat ini terdapat ${wukuProfiles.length} entri contoh yang dipetakan ke daftar 30 wuku BMKG. '
        'Enam wuku belum memiliki contoh yang dipetakan dalam bagian yang ditranskripsi: Tolu, Warigalit, Pahang, Tambir, Bala, dan Wayang.'),
      _section('CATATAN VARIASI / ENTRY YANG TIDAK DIPAKSAKAN',
        excludedSourceEntryNote + '\n'
        'Sumber 1988 sendiri menyatakan pada kata pengantar bahwa pengungkapan isi dan latar belakang naskah belum memadai dan masih memerlukan perbaikan. '
        'Karena itu data yang belum jelas tidak dilengkapi melalui tebakan.'),
      _section('PAPAN SANGATAN / WAS',
        'Papan Sangatan adalah sistem 30 kolom wuku × 7 baris hari yang dapat memuat penanda hari baik, was, dan was gotong. '
        'Tabel 210 posisi/penanda was yang terverifikasi belum dimasukkan ke versi ini. Jangan menyamakan “was/naas” pada Papan Sangatan '
        'dengan hitungan Wangkès pribadi yang tampil di card Naas.'),
      _section('NEPTU SAPTAWARA', weekdays.map((d) => '$d: ${weekdayNeptu[d]}').join('\n')),
      _section('NEPTU PANCawARA', pasarans.map((p) => '$p: ${pasaranNeptu[p]}').join('\n')),
      _section('DAFTAR 30 WUKU', wukuNames.asMap().entries.map((e) => '${e.key + 1}. ${e.value}').join('\n')),
      _section('RUJUKAN YANG DICATAT',
        '1. BMKG, Almanak 2025, kalender Desember 2025 dan daftar 30 nama wuku.\n'
        '2. Sutikno dkk., Primbon Pawukon Bayi Lahir, Departemen Pendidikan dan Kebudayaan, Jakarta, 1988, khususnya Bab II.A.\n'
        '3. Isma Nur Alisa & Yohan Susilo, “Owah Gingsire Tradisi Perhitungan Weton Pengantin di Desa Sidorejo Kecamatan Kedungadem Kabupaten Bojonegoro”, Universitas Negeri Surabaya, 2022.\n'
        '4. JogjaCagar, dokumentasi Papan Sangatan: 30 kolom wuku × 7 baris hari serta penanda was.'),
      const Card(
        color: Color(0xFFFFF2D9),
        child: Padding(
          padding: EdgeInsets.all(15),
          child: Text(
            'Perhitungan hari/pasaran/wuku adalah aritmetika kalender berdasarkan anchor yang dinyatakan. '
            'Naas dan uraian watak adalah tradisi lokal/primbon, bukan kepastian ilmiah atau penentu nasib.',
            style: TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF68543F)),
          ),
        ),
      ),
    ]),
  );

  Widget _section(String title, String body) => Card(
    color: const Color(0xFFFFFCF5),
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(
            color: Color(0xFF742737),
            fontWeight: FontWeight.w900,
            letterSpacing: 1.0,
            fontSize: 11,
          )),
          const SizedBox(height: 9),
          Text(body, style: const TextStyle(height: 1.5, fontSize: 13)),
        ],
      ),
    ),
  );
}
