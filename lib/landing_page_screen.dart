import 'package:flutter/material.dart';
import 'login_screen.dart'; 

class LandingPageScreen extends StatelessWidget {
  const LandingPageScreen({super.key});

  static const Color _darkBrown = Color(0xFF4E342E);
  static const Color _primaryBrown = Color(0xFF8D6E63);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            // ── HERO SECTION ──
            Container(
              height: 520,
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF2B1B17), Color(0xFF4E342E)], // Dark Chocolate & Deep Espresso
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'OMR LAB', // 👈 Naya Premium Naam
                    style: TextStyle(color: Color(0xFFD1B0A0), fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 8),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'The Future of Automated\nAcademic Evaluation',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 52, fontWeight: FontWeight.bold, height: 1.15, letterSpacing: -1),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Scan hundreds of high-res bubble sheets in seconds using AI-powered ingestion pipelines.',
                    style: TextStyle(color: Colors.white70, fontSize: 17, fontWeight: FontWeight.w400),
                  ),
                  const SizedBox(height: 44),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8D6E63),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 22),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      elevation: 4,
                    ),
                    onPressed: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
                    },
                    child: const Text('ENTER MANAGEMENT PORTAL', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2, fontSize: 14)),
                  ),
                ],
              ),
            ),

            // ── FEATURES GRID ──
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 80, horizontal: 40),
              child: Wrap(
                spacing: 40,
                runSpacing: 40,
                alignment: WrapAlignment.center,
                children: [
                  _buildFeatureCard(Icons.bolt, 'Batch Processing', 'Upload dozens of sheets at once and get results instantly.'),
                  _buildFeatureCard(Icons.analytics, 'Deep Analytics', 'Understand student performance trends with automated reports.'),
                  _buildFeatureCard(Icons.print, 'Quiz Studio', 'Design and print professional OMR blueprints in seconds.'),
                ],
              ),
            ),
            
            // ── PREMIUM FOOTER BRANDING (Correct Position) ──
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 30),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFFEFEFEF), width: 1)),
              ),
              child: Column(
                children: const [
                  Text("OMR LAB", style: TextStyle(color: Color(0xFF4E342E), fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 2)),
                  SizedBox(height: 8),
                  Text("Proudly Designed & Developed by Afnan Hassan Yousafzai", style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w500)),
                  SizedBox(height: 4),
                  Text("© 2026 All Rights Reserved", style: TextStyle(color: Colors.grey, fontSize: 11)),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureCard(IconData icon, String title, String desc) {
    return Container(
      width: 300,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20)],
      ),
      child: Column(
        children: [
          Icon(icon, color: _primaryBrown, size: 40),
          const SizedBox(height: 20),
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: _darkBrown)),
          const SizedBox(height: 12),
          Text(desc, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 14)),
        ],
      ),
    );
  }
}