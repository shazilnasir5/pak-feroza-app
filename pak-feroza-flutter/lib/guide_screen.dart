// Short in-app guide — app kaise use karein, chhote steps mein.
// Steps are translation keys so the guide follows the language toggle.
import 'package:flutter/material.dart';

import '../lang.dart';
import '../theme.dart';

class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const steps = [
      ('guide_1_title', 'guide_1_body'),
      ('guide_2_title', 'guide_2_body'),
      ('guide_3_title', 'guide_3_body'),
      ('guide_4_title', 'guide_4_body'),
      ('guide_5_title', 'guide_5_body'),
      ('guide_6_title', 'guide_6_body'),
      ('guide_7_title', 'guide_7_body'),
    ];
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(64),
        child: AppBar(
          automaticallyImplyLeading: true,
          iconTheme: const IconThemeData(color: Colors.white),
          elevation: 4,
          shadowColor: Colors.black.withValues(alpha: 0.25),
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.brand1, AppColors.brand2, AppColors.brand3],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          title: Text(trc('guide_title'), style: oswaldStyle(size: 22, color: Colors.white)),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          for (final s in steps)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(trc(s.$1), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(trc(s.$2), style: const TextStyle(fontSize: 14, color: AppColors.ink2)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
