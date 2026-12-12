import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../data/reference_data.dart';
import '../widgets/batik_pattern.dart';
import '../widgets/brand_footer.dart';
import 'traditional_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: 66,
      titleSpacing: 0,
      title: const Row(children: [
        SizedBox(width: 42, height: 42,
          child: _GununganIcon()),
        SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('PADMA PAWUKON',
            style: TextStyle(fontSize: 17, letterSpacing: 1.2,
              fontWeight: FontWeight.w800)),
          Text('KALENDER TRADISI JAWA',
            style: TextStyle(fontSize: 9, letterSpacing: 1.5,
              color: Color(0xFFE8CE92)),
          ),
        ]),
      ]),
    ),
    body: Stack(children: [
      Positioned.fill(child: BatikKawungPattern(
        color: const Color(0x187B2632))),
      SafeArea(child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _hero(),
          const SizedBox(height: 20),
          const Row(children: [
            Text('JELAJAHI PAWUKON',
              style: TextStyle(letterSpacing: 1.8, fontSize: 11,
                fontWeight: FontWeight.w900, color: Color(0xFF6B2630))),
            SizedBox(width: 8),
            Expanded(child: Divider(color: Color(0xFFDDCBA5))),
          ]),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 11,
            mainAxisSpacing: 11,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.28,
            children: [
              _menuCard(context, Icons.calculate_outlined,
                'Petungan Wuku', 'Kalkulator tradisional', true),
              _menuCard(context, Icons.calendar_month_outlined,
                'Kalender Pawukon', 'Siklus 210 hari', false),
              _menuCard(context, Icons.auto_stories_outlined,
                '30 Nama Wuku', 'Ensiklopedia wuku', false),
              _menuCard(context, Icons.sunny_snowing,
                'Weton & Neptu', 'Saptawara dan pancawara', false),
              _menuCard(context, Icons.history_edu_outlined,
                'Riwayat Hitung', 'Catatan perhitungan', false),
              _menuCard(context, Icons.menu_book_outlined,
                'Sumber & Pakem', 'Referensi dan audit', false),
            ],
          ),
          const SizedBox(height: 18),
          _cycleStrip(),
          const SizedBox(height: 18),
          const BrandFooter(),
          const SizedBox(height: 12),
          const Center(child: Text('VERSI 0.2.0  •  BATIK & WAYANG EDITION',
            style: TextStyle(fontSize: 9, letterSpacing: 1.3,
              color: Color(0xFF907E64)))),
        ]),
      )),
    ]),
  );

  Widget _hero() => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Container(
      height: 196,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFF762434), Color(0xFF310F1A)],
        ),
      ),
      child: Stack(children: [
        Positioned.fill(child: BatikKawungPattern(
          color: const Color(0x45EACB83))),
        Positioned(right: -12, top: 10, bottom: 10,
          child: Opacity(opacity: .96,
            child: SvgPicture.asset('assets/branding/gunungan.svg',
              width: 178, height: 178))),
        Padding(padding: const EdgeInsets.fromLTRB(20, 22, 150, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center, children: [
              const Text('WARISAN SIKLUS JAWA',
                style: TextStyle(color: Color(0xFFF2D99D),
                  fontSize: 9, letterSpacing: 2, fontWeight: FontWeight.w800)),
              const SizedBox(height: 9),
              const Text('Pawukon',
                style: TextStyle(color: Colors.white, fontSize: 30,
                  fontWeight: FontWeight.w900, height: 1)),
              const SizedBox(height: 8),
              const Text('Mengenal waktu, wuku, dan weton dalam tradisi Jawa.',
                style: TextStyle(color: Color(0xFFF1E7D6), fontSize: 11,
                  height: 1.4)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: const Color(0xFFEACB83),
                  borderRadius: BorderRadius.circular(30)),
                child: const Text('30 WUKU  •  210 HARI',
                  style: TextStyle(color: Color(0xFF491723), fontSize: 9,
                    fontWeight: FontWeight.w900, letterSpacing: .8)),
              ),
            ]),
        ),
      ]),
    ),
  );

  Widget _menuCard(BuildContext context, IconData icon, String title,
      String detail, bool active) => Material(
    color: const Color(0xFFFFFCF5),
    borderRadius: BorderRadius.circular(17),
    child: InkWell(
      borderRadius: BorderRadius.circular(17),
      onTap: () {
        if (active) {
          Navigator.push(context, MaterialPageRoute(
            builder: (_) => const TraditionalScreen()));
        } else {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('$title sedang disiapkan dalam pengembangan berikutnya.'),
            behavior: SnackBarBehavior.floating,
          ));
        }
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: const Color(0xFFE2D3B6)),
          boxShadow: const [BoxShadow(color: Color(0x0A3C2018),
            blurRadius: 8, offset: Offset(0, 3))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Container(width: 38, height: 38,
              decoration: BoxDecoration(color: const Color(0xFFF1E4CB),
                borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: const Color(0xFF7A2635), size: 21)),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF4A2025),
                  fontWeight: FontWeight.w900, fontSize: 12)),
              const SizedBox(height: 4),
              Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF83715B), fontSize: 10)),
            ]),
          ]),
      ),
    ),
  );

  Widget _cycleStrip() => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: const Color(0xFFF2E8D5),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFDFCCAA)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('30 WUKU DALAM SIKLUS PAWUKON',
        style: TextStyle(fontSize: 10, letterSpacing: 1.2,
          fontWeight: FontWeight.w900, color: Color(0xFF6A2730))),
      const SizedBox(height: 8),
      Text(wukuNames.join('  •  '),
        style: const TextStyle(fontSize: 10, height: 1.7,
          color: Color(0xFF715D49))),
    ]),
  );
}

class _GununganIcon extends StatelessWidget {
  const _GununganIcon();
  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/branding/gunungan.svg',
    fit: BoxFit.contain,
  );
}
