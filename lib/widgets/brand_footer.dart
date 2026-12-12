import 'package:flutter/material.dart';

class BrandFooter extends StatelessWidget {
  const BrandFooter({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFCF5),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE3D4B5)),
    ),
    child: Row(
      children: [
        Image.asset(
          'assets/branding/padma_project_logo.png',
          width: 48,
          height: 56,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Icon(
            Icons.local_florist, color: Color(0xFFB52532), size: 38),
        ),
        const SizedBox(width: 14),
        const Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('CREATED BY',
              style: TextStyle(fontSize: 10, letterSpacing: 2,
                color: Color(0xFF8A7051), fontWeight: FontWeight.w700)),
            SizedBox(height: 3),
            Text('PADMA PROJECT',
              style: TextStyle(fontSize: 16, letterSpacing: 1.1,
                color: Color(0xFF651D2A), fontWeight: FontWeight.w900)),
            SizedBox(height: 3),
            Text('Pelestarian pengetahuan melalui teknologi',
              style: TextStyle(fontSize: 10, color: Color(0xFF806F5C))),
          ],
        )),
      ],
    ),
  );
}
