// ============================================================
// FILE: web_dashboard_screen.dart
// WEB UI: Premium Enterprise OMR SaaS Portal (Fully Synced)
// ============================================================

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:omr_app/landing_page_screen.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class WebDashboardScreen extends StatefulWidget {
  const WebDashboardScreen({super.key});

  @override
  State<WebDashboardScreen> createState() => _WebDashboardScreenState();
}

class _WebDashboardScreenState extends State<WebDashboardScreen> {
  static const String _apiBaseUrl = "https://omr-server-xqv9.onrender.com/process-omr/";

  // ── Layout constants (Synced 100% with mobile and omr_pixel_engine.dart) ──
  static const int _kColumns         = 4;
  static const int _kRowsPerCol      = 10;
  static const double _kBubbleDiameter = 12.5;
  static const double _kBubbleGap      = 3.0;
  static const double _kLabelWidth     = 20.0;
  static const double _kAnchorSize     = 12.0;

  // ── UI Theme Colors ──
  static const Color _bgOffWhite   = Color(0xFFFAF8F5);
  static const Color _primaryBrown = Color(0xFF8D6E63);
  static const Color _darkBrown    = Color(0xFF4E342E);
  static const Color _accentGreen  = Color(0xFF2E7D32);
  static const Color _lightGrey    = Color(0xFFEFEFEF);

  int _selectedIndex = 0;
  bool _isProcessingBatch = false;
  final User? _currentUser = FirebaseAuth.instance.currentUser;

  // ── Advanced Dynamic Form State Controllers ──
  final TextEditingController _universityController = TextEditingController(text: "COMSATS UNIVERSITY ISLAMABAD");
  final TextEditingController _campusController = TextEditingController(text: "ABBOTTABAD CAMPUS");
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _timeLimitController = TextEditingController(text: "20");
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _keyController = TextEditingController();
  int _totalQuestions = 10;

  // ── Full Quiz Structure Controllers ──
  final List<TextEditingController> _questionTextControllers = [];
  final List<TextEditingController> _optAControllers = [];
  final List<TextEditingController> _optBControllers = [];
  final List<TextEditingController> _optCControllers = [];
  final List<TextEditingController> _optDControllers = [];
  final List<String> _correctOptions = [];

  // State Lists
  List<Map<String, dynamic>> _historyLogs = [];
  List<Map<String, dynamic>> _savedQuizzes = [];
  int _quizzesCount = 0;
  int _sheetsCount = 0;
  double _avgAccuracy = 0.0;

  @override
  void initState() {
    super.initState();
    _dateController.text = DateTime.now().toString().split(' ')[0];
    _fetchUserDataFromFirestore();
  }

  @override
  void dispose() {
    _universityController.dispose();
    _campusController.dispose();
    _subjectController.dispose();
    _timeLimitController.dispose();
    _dateController.dispose();
    _keyController.dispose();
    _disposeQuizControllers();
    super.dispose();
  }

  void _disposeQuizControllers() {
    for (var c in _questionTextControllers) c.dispose();
    for (var c in _optAControllers) c.dispose();
    for (var c in _optBControllers) c.dispose();
    for (var c in _optCControllers) c.dispose();
    for (var c in _optDControllers) c.dispose();
  }

  // ── 1. FIRESTORE LIVE DATA RETRIEVAL ──
  void _fetchUserDataFromFirestore() {
    if (_currentUser == null) return;

    FirebaseFirestore.instance.collection('users').doc(_currentUser.uid).snapshots().listen((snapshot) {
      if (snapshot.exists && mounted) {
        setState(() {
          _quizzesCount = snapshot.data()?['total_quizzes'] ?? 0;
          _sheetsCount = snapshot.data()?['total_scans'] ?? 0;
        });
      }
    });

    FirebaseFirestore.instance
        .collection('users')
        .doc(_currentUser.uid)
        .collection('scan_logs')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .listen((snapshot) {
      if (mounted) {
        List<Map<String, dynamic>> tempLogs = [];
        int totalCorrect = 0;
        int totalQsScanned = 0;

        for (var doc in snapshot.docs) {
          var data = doc.data();
          data['id'] = doc.id; 
          tempLogs.add(data);
          totalCorrect += (data['score'] ?? 0) as int;
          totalQsScanned += (data['total_questions'] ?? 10) as int;
        }

        setState(() {
          _historyLogs = tempLogs;
          _avgAccuracy = totalQsScanned > 0 ? (totalCorrect / totalQsScanned) * 100 : 0.0;
        });
      }
    });

    FirebaseFirestore.instance
        .collection('users')
        .doc(_currentUser!.uid)
        .collection('quizzes')
        .orderBy('created_at', descending: true)
        .snapshots()
        .listen((snapshot) {
      if (mounted) {
        setState(() {
          _savedQuizzes = snapshot.docs.map((doc) {
            var data = doc.data();
            data['id'] = doc.id;
            return data;
          }).toList();
        });
      }
    });
  }

  // ── 2. LIVE QUIZ GENERATION & FIRESTORE SAVE ──
  Future<void> _saveQuizAndDownload() async {
    final university = _universityController.text.trim();
    final campus = _campusController.text.trim();
    final subject = _subjectController.text.trim();
    final answerKey = _keyController.text.trim().toUpperCase();
    final timeLimit = _timeLimitController.text.trim();
    final date = _dateController.text.trim();

    if (university.isEmpty || subject.isEmpty || answerKey.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Required fields cannot be left empty!")));
      return;
    }

    try {
      List<Map<String, dynamic>> processedQuestions = [];
      for (int i = 0; i < _totalQuestions; i++) {
        processedQuestions.add({
          'question': _questionTextControllers[i].text.trim(),
          'options': [
            _optAControllers[i].text.trim(),
            _optBControllers[i].text.trim(),
            _optCControllers[i].text.trim(),
            _optDControllers[i].text.trim(),
          ],
          'correct': _correctOptions[i],
        });
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUser!.uid)
          .collection('quizzes')
          .add({
        'university': university,
        'campus': campus,
        'subject': subject,
        'time_limit': timeLimit,
        'date': date,
        'total_questions': _totalQuestions,
        'answer_key': answerKey,
        'questions_data': processedQuestions,
        'created_at': FieldValue.serverTimestamp(),
      });

      await FirebaseFirestore.instance.collection('users').doc(_currentUser.uid).update({
        'total_quizzes': FieldValue.increment(1),
      });

      // Custom Web OMR Layout Compilation matching mobile dimensions exactly
      final fullBanner = campus.isNotEmpty ? "$university - $campus" : university;
      await _generateWebPDF(fullBanner, subject, timeLimit, date, answerKey, processedQuestions);

      _subjectController.clear();
      _keyController.clear();
      for (var c in _questionTextControllers) c.clear();
      for (var c in _optAControllers) c.clear();
      for (var c in _optBControllers) c.clear();
      for (var c in _optCControllers) c.clear();
      for (var c in _optDControllers) c.clear();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("OMR Lab Engine Synced & PDF Generated!")));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Database Sync Interrupted: $e")));
      }
    }
  }

  // ── 3. BATCH FILE INGESTION LOGIC ──
  Future<void> _processWebOMRBatch() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.image, allowMultiple: true);
    if (result == null || _currentUser == null) return;

    setState(() => _isProcessingBatch = true);

    for (var file in result.files) {
      if (file.bytes == null) continue;

      try {
        var request = http.MultipartRequest('POST', Uri.parse(_apiBaseUrl));
        // 🚨 THE FIX: Sending clean unpadded key to engine payload fields
        String currentKey = _keyController.text.trim();
        if (currentKey.isEmpty) {
          currentKey = "A" * _totalQuestions;
        }
        request.fields['qr_payload'] = '$_totalQuestions:$currentKey';
        request.files.add(http.MultipartFile.fromBytes('file', file.bytes!, filename: file.name));

        var streamedResponse = await request.send();
        var response = await http.Response.fromStream(streamedResponse);
        var resData = jsonDecode(response.body);

        if (resData['success'] == true) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(_currentUser.uid)
              .collection('scan_logs')
              .add({
            'filename': file.name,
            'subject': _subjectController.text.isEmpty ? "OMR Lab Evaluation Ingestion" : _subjectController.text,
            'score': resData['score'],
            'total_questions': resData['total'],
            'wrong_qs': List<int>.from(resData['wrong_qs']),
            'status': 'Success',
            'timestamp': FieldValue.serverTimestamp(),
          });

          await FirebaseFirestore.instance.collection('users').doc(_currentUser.uid).update({
            'total_scans': FieldValue.increment(1),
          });
        }
      } catch (e) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(_currentUser.uid)
            .collection('scan_logs')
            .add({
          'filename': file.name,
          'subject': "Network Infrastructure Mismatch",
          'score': 0,
          'total_questions': 0,
          'wrong_qs': [],
          'status': 'Failed',
          'timestamp': FieldValue.serverTimestamp(),
        });
      }
    }

    setState(() {
      _isProcessingBatch = false;
      _selectedIndex = 0;
    });
  }

  // ── 4. LOGS AND DATA DISPOSAL ACTIONS ──
  Future<void> _deleteLog(String logId) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).collection('scan_logs').doc(logId).delete();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Evaluation log removed successfully!")));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Fault: $e")));
    }
  }

  Future<void> _deleteQuiz(String quizId) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).collection('quizzes').doc(quizId).delete();
      await FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).update({
        'total_quizzes': FieldValue.increment(-1),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Quiz footprint removed from Cloud Vault!")));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  Future<void> _handleLogout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context, MaterialPageRoute(builder: (_) => const LandingPageScreen()), (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgOffWhite,
      body: Row(
        children: [
          Container(
            width: 260, color: _darkBrown,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24, vertical: 36),
                  child: Text('OMR LAB', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 3)),
                ),
                _buildSidebarItem(Icons.analytics_outlined, 'Live Analytics', 0),
                _buildSidebarItem(Icons.note_add_outlined, 'Quiz Studio', 1),
                _buildSidebarItem(Icons.cloud_upload_outlined, 'Ingestion Engine', 2),
                _buildSidebarItem(Icons.library_books, 'Quiz Library', 3),
                const Spacer(),
                const Divider(color: Colors.white24, height: 1),
                _buildSidebarItem(Icons.logout, 'Exit Session', -1, onTap: _handleLogout),
                const SizedBox(height: 15),
              ],
            ),
          ),

          Expanded(
            child: Column(
              children: [
                Container(
                  height: 80, padding: const EdgeInsets.symmetric(horizontal: 40), color: Colors.white,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_getPageTitle(), style: const TextStyle(color: _darkBrown, fontSize: 22, fontWeight: FontWeight.bold)),
                      Row(
                        children: [
                          Text(_currentUser?.email ?? 'Professor Session', style: const TextStyle(color: _primaryBrown, fontWeight: FontWeight.w600)),
                          const SizedBox(width: 12),
                          CircleAvatar(backgroundColor: _primaryBrown.withOpacity(0.1), child: const Icon(Icons.person, color: _darkBrown)),
                        ],
                      )
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(40),
                    child: _buildCurrentPage(),
                  ),
                )
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildSidebarItem(IconData icon, String title, int index, {VoidCallback? onTap}) {
    final isSelected = _selectedIndex == index;
    return InkWell(
      onTap: onTap ?? () => setState(() => _selectedIndex = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white.withOpacity(0.06) : Colors.transparent,
          border: Border(left: BorderSide(color: isSelected ? _primaryBrown : Colors.transparent, width: 4)),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? Colors.white : Colors.white60, size: 20),
            const SizedBox(width: 16),
            Text(title, style: TextStyle(color: isSelected ? Colors.white : Colors.white60, fontSize: 14, fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal)),
          ],
        ),
      ),
    );
  }

  String _getPageTitle() {
    if (_selectedIndex == 0) return 'SaaS Performance Terminal';
    if (_selectedIndex == 1) return 'Automated Sheet Blueprint Studio';
    if (_selectedIndex == 2) return 'Engine Batch Evaluation Ingestion Gateway';
    return 'Archived Quiz Vault';
  }

  Widget _buildCurrentPage() {
    if (_selectedIndex == 0) return _buildLiveDashboardView();
    if (_selectedIndex == 1) return _buildQuizStudioView();
    if (_selectedIndex == 2) return _buildFunctionalUploadView();
    return _buildQuizLibraryView();
  }

  Widget _buildLiveDashboardView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _buildStatCard('Quizzes Archived', '$_quizzesCount', Icons.folder_outlined, Colors.blue),
            const SizedBox(width: 24),
            _buildStatCard('Total Evaluations', '$_sheetsCount', Icons.document_scanner_outlined, _primaryBrown),
            const SizedBox(width: 24),
            _buildStatCard('Global Accuracy', '${_avgAccuracy.toStringAsFixed(1)}%', Icons.gpp_good_outlined, _accentGreen),
          ],
        ),
        const SizedBox(height: 44),
        const Text('Real-time Ingestion Stream Logs', style: TextStyle(color: _darkBrown, fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        
        if (_historyLogs.isEmpty)
          Container(
            width: double.infinity, padding: const EdgeInsets.all(40),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: _lightGrey)),
            child: const Center(child: Text('Database pipeline is empty. Inject OMR sheets to stream live data logs.', style: TextStyle(color: Colors.grey))),
          )
        else
          Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: _lightGrey)),
            child: Table(
              columnWidths: const {0: FlexColumnWidth(1.8), 1: FlexColumnWidth(1.8), 2: FlexColumnWidth(1.2), 3: FlexColumnWidth(2), 4: FlexColumnWidth(1), 5: FlexColumnWidth(0.5)},
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: _bgOffWhite),
                  children: ['File Name', 'Quiz Context', 'Processed Score', 'Discrepancies / Errors', 'Pipeline Status', 'Action'].map((h) => Padding(padding: const EdgeInsets.all(16), child: Text(h, style: const TextStyle(fontWeight: FontWeight.bold, color: _darkBrown, fontSize: 13)))).toList(),
                ),
                ..._historyLogs.map((log) {
                  final isSuccess = log['status'] == 'Success';
                  return TableRow(
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _lightGrey))),
                    children: [
                      Padding(padding: const EdgeInsets.all(16), child: Text(log['filename'] ?? 'unknown.png', style: const TextStyle(fontSize: 13))),
                      Padding(padding: const EdgeInsets.all(16), child: Text(log['subject'] ?? 'N/A', style: const TextStyle(fontSize: 13))),
                      Padding(padding: const EdgeInsets.all(16), child: Text('${log['score']} / ${log['total_questions']}', style: TextStyle(fontWeight: FontWeight.bold, color: isSuccess ? _accentGreen : Colors.red, fontSize: 13))),
                      Padding(padding: const EdgeInsets.all(16), child: Text(log['wrong_qs'] != null && (log['wrong_qs'] as List).isNotEmpty ? 'Wrong Qs: ${(log['wrong_qs'] as List).join(', ')}' : 'None', style: TextStyle(color: isSuccess ? Colors.grey : Colors.redAccent, fontSize: 12))),
                      Padding(padding: const EdgeInsets.all(16), child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: isSuccess ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(6)), child: Text(log['status'] ?? 'Unknown', style: TextStyle(color: isSuccess ? _accentGreen : Colors.red, fontWeight: FontWeight.bold, fontSize: 11), textAlign: TextAlign.center))),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: IconButton(
                          icon: const Icon(Icons.delete_sweep_outlined, color: Colors.redAccent, size: 20),
                          onPressed: () => _deleteLog(log['id']),
                        ),
                      )
                    ],
                  );
                }).toList()
              ],
            ),
          )
      ],
    );
  }

  Widget _buildStatCard(String label, String metrics, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _lightGrey)),
        child: Row(
          children: [
            CircleAvatar(radius: 28, backgroundColor: color.withOpacity(0.08), child: Icon(icon, color: color, size: 26)),
            const SizedBox(width: 24),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w500)),
                const SizedBox(height: 6),
                Text(metrics, style: const TextStyle(color: _darkBrown, fontSize: 26, fontWeight: FontWeight.bold)),
              ],
            )
          ],
        ),
      ),
    );
  }

  // ── VIEW 2: Full Custom Dynamic Inputs Questionnaire Studio ──
  Widget _buildQuizStudioView() {
    if (_questionTextControllers.length != _totalQuestions) {
      _questionTextControllers.clear();
      _optAControllers.clear();
      _optBControllers.clear();
      _optCControllers.clear();
      _optDControllers.clear();
      _correctOptions.clear();

      for (int i = 0; i < _totalQuestions; i++) {
        _questionTextControllers.add(TextEditingController());
        _optAControllers.add(TextEditingController());
        _optBControllers.add(TextEditingController());
        _optCControllers.add(TextEditingController());
        _optDControllers.add(TextEditingController());
        _correctOptions.add('A');
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          constraints: const BoxConstraints(maxWidth: 900), padding: const EdgeInsets.all(36),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _lightGrey)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Create OMR Lab Dynamic Quiz Blueprint', style: TextStyle(color: _darkBrown, fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(child: TextField(controller: _universityController, decoration: const InputDecoration(labelText: 'University Identity Banner', border: OutlineInputBorder()))),
                  const SizedBox(width: 15),
                  Expanded(child: TextField(controller: _campusController, decoration: const InputDecoration(labelText: 'Campus Locator Sub-banner', border: OutlineInputBorder()))),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(flex: 2, child: TextField(controller: _subjectController, decoration: const InputDecoration(labelText: 'Subject / Evaluation Title', border: OutlineInputBorder()))),
                  const SizedBox(width: 15),
                  Expanded(child: TextField(controller: _timeLimitController, decoration: const InputDecoration(labelText: 'Time Limit (Minutes)', border: OutlineInputBorder()))),
                  const SizedBox(width: 15),
                  Expanded(
                    child: TextFormField(
                      initialValue: _totalQuestions.toString(),
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Number of Questions', hintText: 'Max 40', border: OutlineInputBorder()),
                      onChanged: (val) {
                        int? parsed = int.tryParse(val.trim());
                        if (parsed != null && parsed > 0 && parsed <= 40) {
                          setState(() => _totalQuestions = parsed);
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(controller: _dateController, decoration: const InputDecoration(labelText: 'Evaluation Date', border: OutlineInputBorder())),
              const SizedBox(height: 30),
              const Divider(),
              const SizedBox(height: 20),
              Text('Populate Data Grid for $_totalQuestions Custom Items:', style: const TextStyle(color: _darkBrown, fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 20),

              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _totalQuestions,
                itemBuilder: (context, index) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 24),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(color: _bgOffWhite, borderRadius: BorderRadius.circular(12), border: Border.all(color: _lightGrey)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Objective Structure Item #${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold, color: _darkBrown, fontSize: 14)),
                            SizedBox(
                              width: 150,
                              child: DropdownButtonFormField<String>(
                                value: _correctOptions[index],
                                decoration: const InputDecoration(labelText: 'Correct Key', contentPadding: EdgeInsets.symmetric(horizontal: 10)),
                                items: ['A', 'B', 'C', 'D'].map((v) => DropdownMenuItem<String>(value: v, child: Text('Option $v'))).toList(),
                                onChanged: (val) => setState(() => _correctOptions[index] = val!),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(controller: _questionTextControllers[index], decoration: const InputDecoration(hintText: 'Enter question text statement here...', fillColor: Colors.white, filled: true)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(child: TextField(controller: _optAControllers[index], decoration: const InputDecoration(hintText: 'Option A', fillColor: Colors.white, filled: true))),
                            const SizedBox(width: 10),
                            Expanded(child: TextField(controller: _optBControllers[index], decoration: const InputDecoration(hintText: 'Option B', fillColor: Colors.white, filled: true))),
                            const SizedBox(width: 10),
                            Expanded(child: TextField(controller: _optCControllers[index], decoration: const InputDecoration(hintText: 'Option C', fillColor: Colors.white, filled: true))),
                            const SizedBox(width: 10),
                            Expanded(child: TextField(controller: _optDControllers[index], decoration: const InputDecoration(hintText: 'Option D', fillColor: Colors.white, filled: true))),
                          ],
                        )
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 36),
              SizedBox(
                width: double.infinity, height: 54,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.print_outlined, size: 20),
                  label: const Text('COMPILE ENTERPRISE BLUEPRINT & PRINT SYSTEM', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 0.8)),
                  style: ElevatedButton.styleFrom(backgroundColor: _primaryBrown, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                  onPressed: () {
                    // 🚨 THE FIX: No padding at all! Exact size of chosen keys (e.g. 5 chars = "ABCDD")
                    String userKey = _correctOptions.take(_totalQuestions).join('');
                    _keyController.text = userKey; 
                    _saveQuizAndDownload(); 
                  },
                ),
              )
            ],
          ),
        )
      ],
    );
  }

  Widget _buildFunctionalUploadView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_isProcessingBatch)
          Card(
            color: _darkBrown,
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Row(
                children: const [
                  CircularProgressIndicator(color: Colors.white),
                  SizedBox(width: 24),
                  Text('PIPELINE ACTIVE: Transmitting payloads directly to live cloud engine node...', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
                ],
              ),
            ),
          )
        else
          InkWell(
            onTap: _processWebOMRBatch,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: double.infinity, padding: const EdgeInsets.all(60),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _primaryBrown.withOpacity(0.4), width: 2, style: BorderStyle.solid)),
              child: Column(
                children: [
                  Icon(Icons.cloud_upload_outlined, size: 54, color: _primaryBrown.withOpacity(0.7)),
                  const SizedBox(height: 20),
                  const Text('Click here to Browse High-Res OMR Sheets for Batch Evaluation', style: TextStyle(color: _darkBrown, fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('Supports automatic cloud deployment streaming protocols', style: TextStyle(color: Colors.grey, fontSize: 12)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildQuizLibraryView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Archived Quiz Blueprints', style: TextStyle(color: _darkBrown, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 20),
        if (_savedQuizzes.isEmpty)
          Container(
            width: double.infinity, padding: const EdgeInsets.all(40),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: _lightGrey)),
            child: const Center(child: Text("No quizzes found. Create one from the Quiz Studio.", style: TextStyle(color: Colors.grey))),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _savedQuizzes.length,
            itemBuilder: (context, index) {
              var quiz = _savedQuizzes[index];
              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: _lightGrey)),
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  leading: const CircleAvatar(backgroundColor: _bgOffWhite, child: Icon(Icons.description, color: _primaryBrown)),
                  title: Text(quiz['subject'] ?? 'Untitled Quiz', style: const TextStyle(fontWeight: FontWeight.bold, color: _darkBrown)),
                  subtitle: Text('Items: ${quiz['total_questions']} | Key: ${quiz['answer_key']}', style: const TextStyle(fontSize: 12)),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                    onPressed: () => _deleteQuiz(quiz['id']),
                  ),
                ),
              );
            },
          )
      ],
    );
  }

  // ── 100% Precise Port of Mobile OMR PDF Engine Layout Architecture ──
  Future<void> _generateWebPDF(
    String universityName, 
    String quizTitle, 
    String quizDuration, 
    String quizDate, 
    String answerKey, 
    List<Map<String, dynamic>> questionsData
  ) async {
    final pdf = pw.Document();
    final int activeQ = _totalQuestions;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(35),
        build: (pw.Context context) => [
          _buildHeaderBlock(universityName, quizTitle, quizDate, quizDuration, activeQ, answerKey),
          pw.SizedBox(height: 12),
          _buildStudentBarBlock(),
          pw.SizedBox(height: 16),
          _buildOMRMatrixBlock(activeQ),
          pw.SizedBox(height: 24),
          _buildQuestionsSectionBlock(questionsData, activeQ),
        ],
      ),
    );

    await Printing.layoutPdf(onLayout: (PdfPageFormat format) async => pdf.save());
  }

  static pw.Widget _buildHeaderBlock(String? uniName, String title, String? date, String? duration, int totalQ, String answerKey) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (uniName != null && uniName.trim().isNotEmpty) ...[
                pw.Text(uniName.trim().toUpperCase(),
                    style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColors.brown900)),
                pw.SizedBox(height: 2),
              ],
              pw.Text(title.toUpperCase(),
                  style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
              pw.SizedBox(height: 5),
              pw.Row(children: [
                if (date != null && date.trim().isNotEmpty)
                  pw.Text('Date: $date   |   ', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800)),
                if (duration != null && duration.trim().isNotEmpty)
                  pw.Text('Time Limit: $duration Minutes', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.grey900)),
              ]),
            ],
          ),
        ),
        pw.Container(
          padding: const pw.EdgeInsets.all(4),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey800, width: 1)),
          child: pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(),
            data: '$totalQ:$answerKey', // Clean payload matching mobile logic perfectly!
            width: 70, height: 70,
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildStudentBarBlock() {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: PdfColors.grey300, width: 0.8),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('STUDENT NAME: ___________________________', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
          pw.Text('ROLL NO: _______________', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
        ],
      ),
    );
  }

  static pw.Widget _buildOMRMatrixBlock(int totalQ) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 1.5),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Stack(
        children: [
          pw.Positioned(top: 0, left: 0, child: _anchorSquare()),
          pw.Positioned(top: 0, right: 0, child: _anchorSquare()),
          pw.Positioned(bottom: 0, left: 0, child: _anchorSquare()),
          pw.Positioned(bottom: 0, right: 0, child: _anchorSquare()),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 26, vertical: 18),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: _buildMatrixColumns(totalQ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _anchorSquare() => pw.Container(width: _kAnchorSize, height: _kAnchorSize, color: PdfColors.black);

  static List<pw.Widget> _buildMatrixColumns(int totalQ) {
    final List<pw.Widget> cols = [];
    for (int col = 0; col < _kColumns; col++) {
      final List<pw.Widget> rows = [];
      final int startQ = col * _kRowsPerCol + 1;
      final int endQ = startQ + _kRowsPerCol - 1;

      for (int q = startQ; q <= endQ; q++) {
        rows.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 5),
            child: pw.Row(
              children: [
                pw.SizedBox(
                  width: _kLabelWidth,
                  child: pw.Text('$q.', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700)),
                ),
                _matrixBubble('A'), pw.SizedBox(width: _kBubbleGap),
                _matrixBubble('B'), pw.SizedBox(width: _kBubbleGap),
                _matrixBubble('C'), pw.SizedBox(width: _kBubbleGap),
                _matrixBubble('D'),
              ],
            ),
          ),
        );
      }
      cols.add(pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: rows));
    }
    return cols;
  }

  static pw.Widget _matrixBubble(String label) {
    return pw.Container(
      width: _kBubbleDiameter, height: _kBubbleDiameter,
      decoration: const pw.BoxDecoration(
        shape: pw.BoxShape.circle,
        border: pw.Border.fromBorderSide(pw.BorderSide(color: PdfColors.grey900, width: 0.75)),
      ),
      child: pw.Center(
        child: pw.Text(label, style: pw.TextStyle(fontSize: 6, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
      ),
    );
  }

  static pw.Widget _buildQuestionsSectionBlock(List<Map<String, dynamic>> questions, int activeQ) {
    final List<pw.Widget> items = [
      pw.Text('EXAMINATION QUESTIONS', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.brown900, letterSpacing: 0.8)),
      pw.SizedBox(height: 8),
      pw.Container(height: 1, color: PdfColors.grey300),
      pw.SizedBox(height: 12),
    ];

    for (int i = 0; i < questions.length && i < activeQ; i++) {
      final q = questions[i];
      final List opts = q['options'] as List? ?? [];

      items.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 14),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('Q${i + 1}: ${q['question']}', style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
              pw.SizedBox(height: 4),
              pw.Padding(
                padding: const pw.EdgeInsets.only(left: 14),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    for (int o = 0; o < opts.length && o < 4; o++)
                      pw.Text('${['A', 'B', 'C', 'D'][o]}) ${opts[o]}', style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey900)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: items);
  }
}