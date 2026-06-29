import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:omr_app/mobile_auth_screen.dart';
import 'omr_scanner_screen.dart'; 
import 'omr_scanner_screen_16q.dart'; // 🚨 NAYI FILE IMPORT KI HAI
import 'create_quiz_screen.dart';

class OMRDashboardScreen extends StatefulWidget {
  const OMRDashboardScreen({super.key});

  @override
  State<OMRDashboardScreen> createState() => _OMRDashboardScreenState();
}

class _OMRDashboardScreenState extends State<OMRDashboardScreen> {
  final Color bgOffWhite = const Color(0xFFFAF8F5); 
  final Color primaryBrown = const Color(0xFF8D6E63); 
  final Color darkBrown = const Color(0xFF4E342E); 

  Future<void> _deleteCloudQuiz(String quizId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('quizzes')
          .doc(quizId)
          .delete();
          
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: const Text("Quiz deleted permanently!"), backgroundColor: darkBrown)
        );
      }
    } catch (e) {
      debugPrint("Error deleting quiz: $e");
    }
  }

  void _showDeleteConfirmation(String quizId, String quizTitle) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text("Delete Quiz", style: TextStyle(color: darkBrown, fontWeight: FontWeight.bold)),
        content: Text("Are you sure you want to delete '$quizTitle' permanently?", style: TextStyle(color: darkBrown.withOpacity(0.8))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCEL", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteCloudQuiz(quizId);
            },
            child: Text("DELETE", style: TextStyle(color: darkBrown, fontWeight: FontWeight.bold)), 
          ),
        ],
      ),
    );
  }

  Widget _buildOfflineOrEmptyUI(String message) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(color: primaryBrown.withOpacity(0.05), borderRadius: BorderRadius.circular(20), border: Border.all(color: primaryBrown.withOpacity(0.15))),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_off_rounded, color: primaryBrown, size: 36),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: primaryBrown, fontSize: 13, height: 1.4)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    String userName = user?.displayName ?? 
    (user?.email != null ? user!.email!.split('@')[0] : "Professor");

    return Scaffold(
      backgroundColor: bgOffWhite,
      appBar: AppBar(
        backgroundColor: bgOffWhite,
        elevation: 0,
        title: Text("OMR LAB", style: TextStyle(color: darkBrown, fontWeight: FontWeight.bold, fontSize: 24, letterSpacing: 1.2)),
        centerTitle: false,
        actions: [
          IconButton(
            icon: Icon(Icons.logout_rounded, color: darkBrown, size: 28),
            tooltip: 'Logout',
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              if (mounted) {
                Navigator.pushReplacement(
                  context, 
                  MaterialPageRoute(builder: (context) => const MobileAuthScreen()) 
                );
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 10.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Welcome back, $userName!", style: TextStyle(color: primaryBrown, fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text("What would you like to do today?", style: TextStyle(color: darkBrown, fontSize: 28, fontWeight: FontWeight.bold, height: 1.2)),
              const SizedBox(height: 25),

              // 1. 40-Q SCANNER BUTTON
              _buildDashboardCard(
                context, title: "Scan 40-Q Paper", subtitle: "Grade standard 40 MCQs", icon: Icons.document_scanner_rounded, color: primaryBrown,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const OMRScannerScreen())),
              ),
              const SizedBox(height: 12),

              // 🚨 2. NEW: 16-Q SCANNER BUTTON
              _buildDashboardCard(
                context, title: "Scan 16-Q Paper", subtitle: "Grade Part-I & Part-II (16 MCQs)", icon: Icons.center_focus_strong_rounded, color: Colors.orange.shade700,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const OMRScannerScreen16Q())),
              ),
              const SizedBox(height: 12),

              // 3. CREATE QUIZ BUTTON
              _buildDashboardCard(
                context, title: "Create New Quiz", subtitle: "Generate OMR Templates", icon: Icons.edit_document, color: darkBrown,
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (context) => const CreateQuizScreen()));
                },
              ),
              const SizedBox(height: 20),

              Row(
                children: [
                  Icon(Icons.cloud_done_rounded, color: primaryBrown, size: 22),
                  const SizedBox(width: 8),
                  Text("Cloud Database", style: TextStyle(color: darkBrown, fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 10),
              
              Expanded(
                child: user == null 
                  ? _buildOfflineOrEmptyUI("Please login to sync your data.")
                  : StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance.collection('users').doc(user.uid).collection('quizzes').snapshots(),
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return _buildOfflineOrEmptyUI("Connection error.\nPlease check your internet to sync data.");
                        }
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                          return _buildOfflineOrEmptyUI("No quizzes found in the cloud.\nCreate one from the web or app to sync.");
                        }

                        final docs = snapshot.data!.docs;
                        return ListView.builder(
                          itemCount: docs.length,
                          itemBuilder: (context, index) {
                            var doc = docs[index];
                            var data = doc.data() as Map<String, dynamic>;
                            
                            String quizId = doc.id;
                            String title = data['title'] ?? data['campus'] ?? 'Untitled Quiz';
                            String date = data['date'] ?? 'No Date';
                            int questionCount = data['answer_key']?.length ?? 0; 

                            return Card(
                              color: Colors.white, elevation: 1, margin: const EdgeInsets.only(bottom: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                leading: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: primaryBrown.withOpacity(0.1), shape: BoxShape.circle), child: Icon(Icons.cloud_sync, color: primaryBrown)),
                                title: Text(title, style: TextStyle(color: darkBrown, fontWeight: FontWeight.bold)),
                                subtitle: Text("$date • $questionCount Questions", style: TextStyle(color: darkBrown.withOpacity(0.6), fontSize: 12)),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: Icon(Icons.delete_outline, color: primaryBrown, size: 22),
                                      onPressed: () => _showDeleteConfirmation(quizId, title),
                                    ),
                                    Icon(Icons.arrow_forward_ios, size: 14, color: primaryBrown),
                                  ],
                                ),
                                onTap: () {
                                  Navigator.push(context, MaterialPageRoute(builder: (context) => CreateQuizScreen(initialQuizData: data)));
                                },
                              ),
                            );
                          },
                        );
                      },
                    ),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDashboardCard(BuildContext context, {required String title, required String subtitle, required IconData icon, required Color color, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap, borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: color.withOpacity(0.1), blurRadius: 20, offset: const Offset(0, 5))], border: Border.all(color: color.withOpacity(0.05))),
        child: Row(
          children: [
            Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle), child: Icon(icon, color: color, size: 26)),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: color.withOpacity(0.7), fontSize: 12, height: 1.4)),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, color: color.withOpacity(0.4), size: 16),
          ],
        ),
      ),
    );
  }
}