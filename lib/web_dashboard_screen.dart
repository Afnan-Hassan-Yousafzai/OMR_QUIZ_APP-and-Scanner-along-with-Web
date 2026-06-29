// ============================================================
// FILE: web_dashboard_screen.dart
// WEB UI: Premium OMR LAB SaaS Portal
// FEATURES: Smart Download Popup for Sets, Clean UI, Sets, Date Fix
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
import 'package:universal_html/html.dart' as html; 
import 'dart:convert';
import 'dart:ui';
import 'dart:typed_data'; // 🚨 Added for Uint8List

class WebDashboardScreen extends StatefulWidget {
  const WebDashboardScreen({super.key});

  @override
  State<WebDashboardScreen> createState() => _WebDashboardScreenState();
}

class _WebDashboardScreenState extends State<WebDashboardScreen> {
  //  HUGGING FACE LIVE API LINKS
// 🚨 LOCAL TESTING LINKS (Debugging ke liye)
  static const String _apiSingleUrl = "http://127.0.0.1:8000/process-omr/";
  static const String _apiBatchUrl = "http://127.0.0.1:8000/process-batch/";

  static const Color _bgOffWhite   = Color(0xFFFAF8F5);
  static const Color _primaryBrown = Color(0xFF8D6E63);
  static const Color _darkBrown    = Color(0xFF4E342E);
  static const Color _accentGreen  = Color(0xFF2E7D32);
  static const Color _lightGrey    = Color(0xFFEFEFEF);
  
  static const double _kAnchorSize = 12.0;

  int _selectedIndex = 0;
  bool _isProcessingBatch = false;
  bool _isProcessingSingle = false; 
  final User? _currentUser = FirebaseAuth.instance.currentUser;

  // ── Form State Controllers ──
  final TextEditingController _universityController = TextEditingController(text: "COMSATS UNIVERSITY ISLAMABAD");
  final TextEditingController _campusController = TextEditingController(text: "ABBOTTABAD CAMPUS");
  final TextEditingController _subjectController = TextEditingController(text: "ARTIFICIAL INTELLIGENCE");
  final TextEditingController _classController = TextEditingController(text: "BSE-4A");
  final TextEditingController _quizNameController = TextEditingController(text: "QUIZ 4");
  final TextEditingController _timeLimitController = TextEditingController(text: "10");
  final TextEditingController _dateController = TextEditingController();
  
  // 🚨 Total Marks Controller for Studio
  final TextEditingController _totalMarksStudioController = TextEditingController(text: "16.0");

  String _layoutType = 'Standard'; 
  int _customQCount = 10; 
  
  // 🚨 ANTI-CHEATING: Number of Sets state
  int _numberOfSets = 1;

  final TextEditingController _marksPerQController = TextEditingController(text: "1.0");
  bool _useNegativeMarking = false;
  final TextEditingController _negMarkController = TextEditingController(text: "0.5");

  final List<TextEditingController> _questionTextControllers = [];
  final List<TextEditingController> _optAControllers = [];
  final List<TextEditingController> _optBControllers = [];
  final List<TextEditingController> _optCControllers = [];
  final List<TextEditingController> _optDControllers = [];
  final List<String> _correctOptions = [];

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
    _syncControllers();
  }

  @override
  void dispose() {
    _universityController.dispose(); _campusController.dispose(); _subjectController.dispose();
    _classController.dispose(); _quizNameController.dispose(); _timeLimitController.dispose();
    _dateController.dispose(); _negMarkController.dispose(); _marksPerQController.dispose();
    _totalMarksStudioController.dispose();
    _disposeQuizControllers();
    super.dispose();
  }

  void _disposeQuizControllers() {
    for (var c in _questionTextControllers) {
      c.dispose();
    }
    for (var c in _optAControllers) {
      c.dispose();
    }
    for (var c in _optBControllers) {
      c.dispose();
    }
    for (var c in _optCControllers) {
      c.dispose();
    }
    for (var c in _optDControllers) {
      c.dispose();
    }
  }

  int get _activeQCount => _layoutType == '16_Q_Part' ? 16 : _customQCount;

  void _syncControllers() {
    int target = _activeQCount;
    if (_questionTextControllers.length != target) {
      _disposeQuizControllers();
      _questionTextControllers.clear(); _optAControllers.clear(); _optBControllers.clear(); _optCControllers.clear(); _optDControllers.clear(); _correctOptions.clear();
      for (int i = 0; i < target; i++) {
        _questionTextControllers.add(TextEditingController()); _optAControllers.add(TextEditingController()); _optBControllers.add(TextEditingController()); _optCControllers.add(TextEditingController()); _optDControllers.add(TextEditingController()); _correctOptions.add('A');
      }
    }
  }

  void _fetchUserDataFromFirestore() {
    if (_currentUser == null) return;
    FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).snapshots().listen((snapshot) {
      if (snapshot.exists && mounted) setState(() { _quizzesCount = snapshot.data()?['total_quizzes'] ?? 0; _sheetsCount = snapshot.data()?['total_scans'] ?? 0; });
    });

    FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).collection('scan_logs').orderBy('timestamp', descending: true).snapshots().listen((snapshot) {
      if (mounted) {
        List<Map<String, dynamic>> tempLogs = [];
        double totalAccuracy = 0; int logCount = 0;
        for (var doc in snapshot.docs) {
          var data = doc.data(); data['id'] = doc.id; 
          tempLogs.add(data);
          if (data['percentage'] != null) { totalAccuracy += data['percentage']; logCount++; }
        }
        setState(() { _historyLogs = tempLogs; _avgAccuracy = logCount > 0 ? (totalAccuracy / logCount) : 0.0; });
      }
    });

    FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).collection('quizzes').orderBy('created_at', descending: true).snapshots().listen((snapshot) {
      if (mounted) setState(() { _savedQuizzes = snapshot.docs.map((doc) { var data = doc.data(); data['id'] = doc.id; return data; }).toList(); });
    });
  }

  Future<void> _saveQuizAndDownload() async {
    final uni = _universityController.text.trim(), cam = _campusController.text.trim(), sub = _subjectController.text.trim();
    final cls = _classController.text.trim(), qName = _quizNameController.text.trim(), tLim = _timeLimitController.text.trim(), dte = _dateController.text.trim();
    final totalMarks = _totalMarksStudioController.text.trim();

    if (sub.isEmpty || qName.isEmpty) return;

    List<Map<String, dynamic>> baseQuestions = [];
    for (int i = 0; i < _activeQCount; i++) {
      baseQuestions.add({
        'question': _questionTextControllers[i].text.trim(),
        'options': [_optAControllers[i].text.trim(), _optBControllers[i].text.trim(), _optCControllers[i].text.trim(), _optDControllers[i].text.trim()],
        'correct': _correctOptions[i],
      });
    }

    // 🚨 Store generated PDFs here
    List<Map<String, dynamic>> generatedPdfs = [];

    for (int s = 0; s < _numberOfSets; s++) {
      String setID = String.fromCharCode(65 + s); // Converts 0,1,2 to A,B,C
      List<Map<String, dynamic>> shuffledQs = List.from(baseQuestions);
      
      if (s > 0) shuffledQs.shuffle();

      String currentKey = "";
      for(var q in shuffledQs) { currentKey += q['correct']; }

      String qrPayload = _generateSmartQRPayload(currentKey, sub, qName, setID);
      
      await FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).collection('quizzes').add({
        'subject': sub, 'class': cls, 'quiz_name': "$qName (Set-$setID)", 'time_limit': tLim, 'date': dte, 'total_questions': _activeQCount, 'answer_key': currentKey, 'qr_payload': qrPayload, 'created_at': FieldValue.serverTimestamp(),
      });
      
      // 🚨 Generate PDF bytes instead of auto-download
      Uint8List pdfBytes = await _generateWebPDFBytes(uni, cam, sub, cls, qName, tLim, dte, qrPayload, totalMarks, shuffledQs, setID);
      
      generatedPdfs.add({
        'fileName': "${qName.replaceAll(' ', '_')}_Set_$setID.pdf",
        'bytes': pdfBytes,
        'setID': setID,
      });
    }

    await FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).update({'total_quizzes': FieldValue.increment(_numberOfSets)});
    
    // 🚨 Show the Download Popup
    _showDownloadPopup(generatedPdfs);
  }

  // 🚨 SMART DOWNLOAD MANAGER POPUP
  void _showDownloadPopup(List<Map<String, dynamic>> pdfs) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Container(
            width: 450,
            padding: const EdgeInsets.all(30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.download_done_rounded, color: _primaryBrown, size: 28),
                        SizedBox(width: 10),
                        Text("Download Quiz Sets", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _darkBrown)),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.grey),
                      onPressed: () => Navigator.of(context).pop(),
                    )
                  ],
                ),
                const SizedBox(height: 20),
                const Text("Your generated PDFs are ready. Please download each set by clicking the button below:", style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 20),
                ...pdfs.map((pdf) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 15),
                    decoration: BoxDecoration(
                      border: Border.all(color: _lightGrey),
                      borderRadius: BorderRadius.circular(12),
                      color: _bgOffWhite,
                    ),
                    child: ListTile(
                      leading: const CircleAvatar(backgroundColor: _primaryBrown, child: Icon(Icons.picture_as_pdf, color: Colors.white, size: 18)),
                      title: Text(pdf['fileName'], style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text("Format: PDF | Set: ${pdf['setID']}"),
                      trailing: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: _accentGreen, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                        icon: const Icon(Icons.download, size: 16),
                        label: const Text("Download"),
                        onPressed: () {
                          // Download Logic on User Click
                          final blob = html.Blob([pdf['bytes']], 'application/pdf');
                          final url = html.Url.createObjectUrlFromBlob(blob);
                          html.AnchorElement(href: url)
                            ..setAttribute("download", pdf['fileName'])
                            ..click();
                          html.Url.revokeObjectUrl(url);
                        },
                      ),
                    ),
                  );
                }).toList(),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text("Done"),
                  ),
                )
              ],
            ),
          ),
        );
      },
    );
  }

  String _generateSmartQRPayload(String key, String subject, String quizName, String setID) {
    if (_layoutType == '16_Q_Part') {
      String p1 = "Part-I: "; String p2 = "Part-II: ";
      for (int i = 0; i < 8; i++) {
        p1 += "Q${i + 1}=${key[i]}${i == 7 ? '' : ','}";
      }
      for (int i = 8; i < 16; i++) {
        p2 += "Q${i - 7}=${key[i]}${i == 15 ? '' : ','}";
      }
      return "$subject $quizName Set-$setID | $p1 | $p2";
    } else {
      return "$subject $quizName Set-$setID | ${key.length}:$key";
    }
  }

  Future<void> _processSingleWebOMR() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['png', 'jpg', 'jpeg', 'pdf']);
    if (result == null || result.files.first.bytes == null) return;
    setState(() => _isProcessingSingle = true);

    try {
      var file = result.files.first;
      var request = http.MultipartRequest('POST', Uri.parse(_apiSingleUrl));
      request.files.add(http.MultipartFile.fromBytes('file', file.bytes!, filename: file.name));
      request.fields['negative_mark'] = _useNegativeMarking ? _negMarkController.text : "0.0";
      request.fields['marks_per_q'] = _marksPerQController.text;
      
      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        var resData = jsonDecode(response.body);
        if (resData['success'] == true) {
          _showPremiumResultOverlay(resData); 
          await FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).collection('scan_logs').add({
            'filename': file.name,
            'type': 'Single', 
            'score': resData['score'],
            'percentage': resData['percentage'],
            'grade': resData['grade'],
            'wrong_qs': resData['wrong_qs'] ?? [],
            'total_questions': resData['total'],
            'timestamp': FieldValue.serverTimestamp(),
          });
          await FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).update({'total_scans': FieldValue.increment(1)});
        }
      }
    } catch (e) { debugPrint("Error: $e"); }
    setState(() => _isProcessingSingle = false);
  }

  Future<void> _processWebOMRBatch() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.any, allowMultiple: true);
    if (result == null || _currentUser == null) return;
    
    List<PlatformFile> validFiles = result.files.where((f) {
      String ext = f.extension?.toLowerCase() ?? '';
      return ['zip', 'pdf', 'png', 'jpg', 'jpeg'].contains(ext);
    }).toList();

    if (validFiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please select valid ZIP, PDF, or Image files.")));
      return;
    }

    setState(() => _isProcessingBatch = true);

    try {
      var request = http.MultipartRequest('POST', Uri.parse(_apiBatchUrl));
      for (var file in validFiles) {
        if (file.bytes != null) request.files.add(http.MultipartFile.fromBytes('files', file.bytes!, filename: file.name));
      }
      request.fields['negative_mark'] = _useNegativeMarking ? _negMarkController.text : "0.0";
      request.fields['marks_per_q'] = _marksPerQController.text;
      request.fields['class_name'] = _classController.text;
      request.fields['subject_name'] = _subjectController.text;

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);
      
      if (response.statusCode == 200) {
        var resData = jsonDecode(response.body);
        if (resData['success'] == true) {
          String b64Excel = resData['excel_file'];
          String downloadName = resData['download_name'] ?? 'OMR_Batch_Report.xlsx';
          
          final blob = html.Blob([base64Decode(b64Excel)], 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
          final url = html.Url.createObjectUrlFromBlob(blob);
          html.AnchorElement(href: url)..setAttribute("download", downloadName)..click();
          html.Url.revokeObjectUrl(url);

          await FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).collection('scan_logs').add({
            'filename': 'Batch Export: $downloadName',
            'type': 'Batch', 
            'score': 0, 'percentage': 0, 'grade': 'Batch', 'wrong_qs': [],
            'total_questions': 0, 'timestamp': FieldValue.serverTimestamp(),
          });
          await FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).update({'total_scans': FieldValue.increment(validFiles.length)});
          
          _showBatchResultsOverlay(resData['data']);
        }
      }
    } catch (e) { debugPrint("Batch Error: $e"); }
    setState(() => _isProcessingBatch = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgOffWhite,
      body: Stack(
        children: [
          Column(
            children: [
              Container(
                height: 80, padding: const EdgeInsets.symmetric(horizontal: 40),
                decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: _darkBrown.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 5))]),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: _darkBrown, borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.document_scanner, color: Colors.white, size: 24)),
                        const SizedBox(width: 16),
                        const Text('OMR LAB', style: TextStyle(color: _darkBrown, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 4)),
                      ],
                    ),
                    Text(_getPageTitle(), style: const TextStyle(color: _primaryBrown, fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: 1.2)),
                    Row(
                      children: [
                        Text(_currentUser?.email ?? 'Session', style: const TextStyle(color: _darkBrown, fontWeight: FontWeight.bold)),
                        const SizedBox(width: 12),
                        CircleAvatar(backgroundColor: _primaryBrown.withOpacity(0.15), child: const Icon(Icons.person, color: _darkBrown, size: 20)),
                      ],
                    )
                  ],
                ),
              ),
              Expanded(child: SingleChildScrollView(padding: const EdgeInsets.only(left: 40, right: 40, top: 40, bottom: 120), child: _buildCurrentPage())),
            ],
          ),
          Positioned(
            bottom: 30, left: 0, right: 0,
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(50),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.85), borderRadius: BorderRadius.circular(50), border: Border.all(color: Colors.white, width: 2), boxShadow: [BoxShadow(color: _darkBrown.withOpacity(0.15), blurRadius: 30, offset: const Offset(0, 10))]),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildDockItem(Icons.analytics_rounded, 'Dashboard', 0),
                        _buildDockItem(Icons.edit_document, 'Blueprint Studio', 1),
                        _buildDockItem(Icons.hub_outlined, 'Evaluation Hub', 2), 
                        _buildDockItem(Icons.folder_special, 'Data Vault', 3),
                        Container(width: 2, height: 30, color: _lightGrey, margin: const EdgeInsets.symmetric(horizontal: 10)),
                        _buildDockItem(Icons.logout, 'Exit', -1, isDanger: true),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildDockItem(IconData icon, String tooltip, int index, {bool isDanger = false}) {
    final isSelected = _selectedIndex == index;
    return InkWell(
      onTap: () => isDanger ? FirebaseAuth.instance.signOut() : setState(() => _selectedIndex = index),
      borderRadius: BorderRadius.circular(40),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(color: isSelected ? _primaryBrown.withOpacity(0.15) : Colors.transparent, borderRadius: BorderRadius.circular(40)),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? (isDanger ? Colors.redAccent : _darkBrown) : _primaryBrown.withOpacity(0.8), size: 24),
            if (isSelected) ...[const SizedBox(width: 10), Text(tooltip, style: TextStyle(color: isDanger ? Colors.redAccent : _darkBrown, fontWeight: FontWeight.bold))],
          ],
        ),
      ),
    );
  }

  String _getPageTitle() {
    if (_selectedIndex == 0) return 'Dashboard Overview';
    if (_selectedIndex == 1) return 'Quiz Studio';
    if (_selectedIndex == 2) return 'Evaluation Hub';
    return 'Saved Blueprints Data Vault';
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
            _buildStatCard('Total Blueprints', '$_quizzesCount', Icons.memory, _primaryBrown),
            const SizedBox(width: 24),
            _buildStatCard('Papers Evaluated', '$_sheetsCount', Icons.document_scanner, _darkBrown),
            const SizedBox(width: 24),
            _buildStatCard('Class Accuracy', '${_avgAccuracy.toStringAsFixed(1)}%', Icons.radar, _accentGreen),
          ],
        ),
        const SizedBox(height: 44),
        const Text('EVALUATION HISTORY', style: TextStyle(color: _darkBrown, fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
        const SizedBox(height: 16),
        
        _historyLogs.isEmpty 
            ? Container(
                width: double.infinity, padding: const EdgeInsets.all(40),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _lightGrey)),
                child: const Center(child: Text('No evaluations yet.', style: TextStyle(color: Colors.grey, fontSize: 16))),
              )
            : ListView.builder(
                shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: _historyLogs.length,
                itemBuilder: (context, i) {
                  var log = _historyLogs[i];
                  bool isBatch = log['type'] == 'Batch';
                  String wrongQsString = (log['wrong_qs'] as List?)?.join(', ') ?? 'None';
                  String dateStr = log['timestamp'] != null ? (log['timestamp'] as Timestamp).toDate().toString().split('.')[0] : 'N/A';
                  
                  double logPerc = log['percentage'] != null ? (log['percentage'] as num).toDouble() : 0.0;
                  var logScore = log['score'] ?? 0;
                  var logGrade = log['grade'] ?? 'N/A';

                  return Card(
                    margin: const EdgeInsets.only(bottom: 15),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: _lightGrey)),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(15),
                            decoration: BoxDecoration(color: isBatch ? _primaryBrown.withOpacity(0.1) : _accentGreen.withOpacity(0.1), shape: BoxShape.circle),
                            child: Icon(isBatch ? Icons.folder_zip : Icons.document_scanner, color: isBatch ? _primaryBrown : _accentGreen, size: 28),
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(log['filename'] ?? 'Unknown File', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: _darkBrown)),
                                const SizedBox(height: 5),
                                Text(dateStr, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _buildPill(isBatch ? "BATCH" : "SINGLE SCAN", isBatch ? _primaryBrown : _accentGreen),
                                    const SizedBox(width: 10),
                                    if (!isBatch) ...[
                                      _buildPill("Score: $logScore", _darkBrown),
                                      const SizedBox(width: 10),
                                      _buildPill("$logPerc%", logPerc >= 50 ? _accentGreen : Colors.redAccent),
                                      const SizedBox(width: 10),
                                      _buildPill("Grade: $logGrade", _darkBrown),
                                    ]
                                  ],
                                ),
                                if (!isBatch && wrongQsString != 'None' && wrongQsString.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Text("Incorrect Qs: $wrongQsString", style: const TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                                ]
                              ],
                            ),
                          ),
                          IconButton(icon: const Icon(Icons.delete, color: Colors.redAccent), onPressed: () => _deleteLog(log['id'])),
                        ],
                      ),
                    ),
                  );
                },
              )
      ],
    );
  }

  Widget _buildPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: color.withOpacity(0.3))),
      child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildStatCard(String label, String metrics, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: _lightGrey)),
        child: Row(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(width: 24),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)), Text(metrics, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold))]),
          ],
        ),
      ),
    );
  }

  Widget _buildQuizStudioView() {
    InputDecoration deco(String l) => InputDecoration(labelText: l, filled: true, fillColor: _bgOffWhite, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(40),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: _lightGrey)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('BLUEPRINT METADATA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
              const SizedBox(height: 30),
              Row(children: [Expanded(child: TextField(controller: _universityController, decoration: deco('University Name'))), const SizedBox(width: 15), Expanded(child: TextField(controller: _campusController, decoration: deco('Campus Name')))]),
              const SizedBox(height: 15),
              Row(children: [Expanded(child: TextField(controller: _subjectController, decoration: deco('Subject Name'))), const SizedBox(width: 15), Expanded(child: TextField(controller: _classController, decoration: deco('Class (e.g., BSE-4A)')))]),
              const SizedBox(height: 15),
              Row(
                children: [
                  Expanded(child: TextField(controller: _quizNameController, decoration: deco('Quiz Name'))), 
                  const SizedBox(width: 15), 
                  Expanded(child: TextField(controller: _dateController, decoration: deco('Date (DD/MM/YYYY)'))),
                ]
              ),
              const SizedBox(height: 15),
              Row(
                children: [
                  Expanded(child: TextField(controller: _timeLimitController, decoration: deco('Time Limit (Mins)'), keyboardType: TextInputType.number)), 
                  const SizedBox(width: 15), 
                  Expanded(child: TextField(controller: _totalMarksStudioController, decoration: deco('Total Marks (Printed on PDF)'), keyboardType: TextInputType.number)),
                ]
              ),
              const SizedBox(height: 30), const Divider(), const SizedBox(height: 15),
              const Text('LAYOUT & ANTI-CHEATING', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Text("Layout Type: ", style: TextStyle(fontWeight: FontWeight.bold)),
                  DropdownButton<String>(
                    value: _layoutType,
                    items: const [DropdownMenuItem(value: 'Standard', child: Text("Standard Grid (Fixed 40 OMR Bubbles)")), DropdownMenuItem(value: '16_Q_Part', child: Text("16 MCQs (Part I & II Format)"))],
                    onChanged: (v) => setState(() { _layoutType = v!; _syncControllers(); }),
                  ),
                  const SizedBox(width: 40),
                  
                  const Text("Number of Sets (Shuffle): ", style: TextStyle(fontWeight: FontWeight.bold)),
                  DropdownButton<int>(
                    value: _numberOfSets,
                    items: [1, 2, 3, 4].map((i) => DropdownMenuItem(value: i, child: Text("$i Set(s)"))).toList(),
                    onChanged: (v) => setState(() => _numberOfSets = v!),
                  ),
                  const SizedBox(width: 40),

                  if (_layoutType == 'Standard') ...[
                    const Text("Questions to Type: ", style: TextStyle(fontWeight: FontWeight.bold)),
                    SizedBox(
                      width: 80,
                      child: TextField(
                        keyboardType: TextInputType.number, decoration: deco('Max 40'),
                        onChanged: (val) { int? p = int.tryParse(val); if (p != null && p > 0 && p <= 40) setState(() { _customQCount = p; _syncControllers(); }); },
                      ),
                    ),
                  ]
                ],
              ),
              const SizedBox(height: 30),
              ListView.builder(
                shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: _activeQCount,
                itemBuilder: (context, i) {
                  Widget? partHeader;
                  if (_layoutType == '16_Q_Part') {
                    if (i == 0) partHeader = _partLabel("PART - I (General Knowledge)");
                    if (i == 8) partHeader = _partLabel("PART - II (Subject Specific)");
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (partHeader != null) partHeader,
                      Container(
                        margin: const EdgeInsets.only(bottom: 15), padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(border: Border.all(color: _lightGrey), borderRadius: BorderRadius.circular(15)),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Text("Q${(_layoutType == '16_Q_Part' && i >= 8) ? i - 7 : i + 1}", style: const TextStyle(fontWeight: FontWeight.bold)),
                                const Spacer(),
                                DropdownButton<String>(
                                  value: _correctOptions[i],
                                  items: ['A', 'B', 'C', 'D'].map((e) => DropdownMenuItem(value: e, child: Text("Ans $e"))).toList(),
                                  onChanged: (v) => setState(() => _correctOptions[i] = v!),
                                )
                              ],
                            ),
                            TextField(controller: _questionTextControllers[i], decoration: deco('Question Text')),
                            const SizedBox(height: 15),
                            Row(children: [Expanded(child: TextField(controller: _optAControllers[i], decoration: deco('Option A'))), const SizedBox(width: 10), Expanded(child: TextField(controller: _optBControllers[i], decoration: deco('Option B')))]),
                            const SizedBox(height: 10),
                            Row(children: [Expanded(child: TextField(controller: _optCControllers[i], decoration: deco('Option C'))), const SizedBox(width: 10), Expanded(child: TextField(controller: _optDControllers[i], decoration: deco('Option D')))])
                          ],
                        ),
                      )
                    ],
                  );
                },
              ),
              const SizedBox(height: 30),
              SizedBox(width: double.infinity, height: 60, child: ElevatedButton(onPressed: _saveQuizAndDownload, style: ElevatedButton.styleFrom(backgroundColor: _darkBrown), child: const Text("GENERATE PREMIUM OMR PDF(S)", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.5)))),
            ],
          ),
        )
      ],
    );
  }

  Widget _partLabel(String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Text(t, style: const TextStyle(color: _primaryBrown, fontWeight: FontWeight.w900, letterSpacing: 2)));

  Widget _buildFunctionalUploadView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(30),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: _primaryBrown.withOpacity(0.3))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(children: [Icon(Icons.settings_suggest, color: _primaryBrown), SizedBox(width: 10), Text("EVALUATION GRADING SETTINGS", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))]),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Text("Marks per Question: ", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(width: 10),
                  SizedBox(width: 80, child: TextField(controller: _marksPerQController, keyboardType: TextInputType.number, decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()))),
                  const SizedBox(width: 50),
                  const Text("Enable Negative Marking", style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 10),
                  Switch(value: _useNegativeMarking, activeColor: _primaryBrown, onChanged: (v) => setState(() => _useNegativeMarking = v)),
                  if (_useNegativeMarking) ...[
                    const SizedBox(width: 20),
                    const Text("Deduct per wrong: "),
                    const SizedBox(width: 10),
                    SizedBox(width: 80, child: TextField(controller: _negMarkController, keyboardType: TextInputType.number, decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()))),
                  ]
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 30),
        Row(
          children: [
            _evalCard("SINGLE SCAN", "Live AR Results", Icons.camera_alt, _isProcessingSingle, _processSingleWebOMR),
            const SizedBox(width: 30),
            _evalCard("BATCH SCAN", "ZIP Archive to Excel", Icons.folder_zip, _isProcessingBatch, _processWebOMRBatch),
          ],
        ),
      ],
    );
  }

  Widget _evalCard(String t, String s, IconData i, bool l, VoidCallback fn) {
    return Expanded(
      child: InkWell(
        onTap: l ? null : fn,
        child: Container(
          padding: const EdgeInsets.all(60),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: _primaryBrown.withOpacity(0.2))),
          child: l ? const Center(child: CircularProgressIndicator(color: _primaryBrown)) : Column(children: [Icon(i, size: 50, color: _primaryBrown), const SizedBox(height: 20), Text(t, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)), Text(s, style: const TextStyle(color: Colors.grey))]),
        ),
      ),
    );
  }

  Widget _buildQuizLibraryView() {
    if (_savedQuizzes.isEmpty) return const Center(child: Padding(padding: EdgeInsets.all(40.0), child: Text("No Blueprints Saved Yet.", style: TextStyle(color: Colors.grey, fontSize: 18))));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("DATA VAULT (Saved Blueprints)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: _darkBrown)),
        const SizedBox(height: 20),
        ListView.builder(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: _savedQuizzes.length,
          itemBuilder: (context, index) {
            var q = _savedQuizzes[index];
            return Card(
              elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: const BorderSide(color: _lightGrey)), margin: const EdgeInsets.only(bottom: 15),
              child: ListTile(
                contentPadding: const EdgeInsets.all(20), leading: const CircleAvatar(backgroundColor: _primaryBrown, child: Icon(Icons.picture_as_pdf, color: Colors.white)),
                title: Text("${q['subject']} - ${q['quiz_name']}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                subtitle: Padding(padding: const EdgeInsets.only(top: 8.0), child: Text("Format: ${q['total_questions']} Questions\nClass: ${q['class']} | Date: ${q['date']}")),
                trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.redAccent), onPressed: () => _deleteQuiz(q['id'])),
              ),
            );
          }
        ),
      ],
    );
  }

  void _showPremiumResultOverlay(Map<String, dynamic> resData) {
    showDialog(
      context: context, barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: Container(
                width: 700, padding: const EdgeInsets.all(40),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.95), border: Border.all(color: Colors.white, width: 2), boxShadow: [BoxShadow(color: _darkBrown.withOpacity(0.2), blurRadius: 40, spreadRadius: 10)]),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('PAPER EVALUATED', style: TextStyle(color: _darkBrown, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                        Container(decoration: const BoxDecoration(color: _bgOffWhite, shape: BoxShape.circle), child: IconButton(icon: const Icon(Icons.close, color: _darkBrown), onPressed: () => Navigator.of(context).pop()))
                      ],
                    ),
                    const SizedBox(height: 24),
                    if (resData['marked_image'] != null && resData['marked_image'].toString().isNotEmpty)
                      Container(
                        height: 350, width: double.infinity,
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _primaryBrown.withOpacity(0.3), width: 2), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)]),
                        child: ClipRRect(borderRadius: BorderRadius.circular(14), child: InteractiveViewer(child: Image.memory(base64Decode(resData['marked_image']), fit: BoxFit.contain))),
                      )
                    else const SizedBox(height: 100, child: Center(child: Text("Image processing error", style: TextStyle(color: Colors.grey)))),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(15), width: double.infinity,
                      decoration: BoxDecoration(color: _bgOffWhite, borderRadius: BorderRadius.circular(12), border: Border.all(color: _primaryBrown.withOpacity(0.3))),
                      child: Column(
                        children: [
                          const Text("DECODED ANSWER KEY", style: TextStyle(color: _primaryBrown, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1)),
                          const SizedBox(height: 5),
                          Text(resData['raw_payload'] ?? "No QR Detected", textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Courier', fontSize: 11, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildMiniStat('TOTAL MARKS', '${resData['score']} / ${resData['total_marks']}'),
                        _buildMiniStat('ACCURACY', '${resData['percentage']}%', color: _accentGreen),
                        _buildMiniStat('GRADE', '${resData['grade']}', color: resData['grade'] == 'A' ? _accentGreen : (resData['grade'] == 'F' ? Colors.redAccent : _darkBrown)),
                      ],
                    ),
                    const SizedBox(height: 30),
                    SizedBox(
                      width: double.infinity, height: 56,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.check_circle, color: Colors.white),
                        style: ElevatedButton.styleFrom(backgroundColor: _darkBrown, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                        onPressed: () => Navigator.of(context).pop(),
                        label: const Text('ACKNOWLEDGE RESULT', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1, fontSize: 15)),
                      ),
                    )
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMiniStat(String label, String value, {Color? color}) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1)),
        const SizedBox(height: 5),
        Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: color ?? _darkBrown)),
      ],
    );
  }

  // 🚨 PREMIUM BATCH RESULTS OVERLAY 🚨
  void _showBatchResultsOverlay(List results) {
    if (results.isEmpty) return;

    // Basic Stats Calculation for Batch
    int total = results.length;
    double sumPerc = 0;
    double maxPerc = -1;
    double minPerc = 101;
    int passed = 0;

    for (var r in results) {
      double p = (r['percentage'] as num?)?.toDouble() ?? 0.0;
      sumPerc += p;
      if (p > maxPerc) maxPerc = p;
      if (p < minPerc) minPerc = p;
      if (p >= 50) passed++; // 50% passing threshold
    }
    double avgPerc = sumPerc / total;
    if (maxPerc == -1) maxPerc = 0;
    if (minPerc == 101) minPerc = 0;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: Container(
                width: 900, // Wide screen for batch data
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
                padding: const EdgeInsets.all(40),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.95), 
                  border: Border.all(color: Colors.white, width: 2), 
                  boxShadow: [BoxShadow(color: _darkBrown.withOpacity(0.2), blurRadius: 40, spreadRadius: 10)]
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // ── HEADER ──
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.folder_zip, color: _primaryBrown, size: 32),
                            SizedBox(width: 15),
                            Text('BATCH EVALUATION REPORT', style: TextStyle(color: _darkBrown, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                          ],
                        ),
                        Container(
                          decoration: const BoxDecoration(color: _bgOffWhite, shape: BoxShape.circle), 
                          child: IconButton(icon: const Icon(Icons.close, color: _darkBrown), onPressed: () => Navigator.of(context).pop())
                        )
                      ],
                    ),
                    const SizedBox(height: 30),
                    
                    // ── SUMMARY CARDS ──
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildMiniStat('TOTAL SCANNED', '$total Papers'),
                        _buildMiniStat('CLASS AVERAGE', '${avgPerc.toStringAsFixed(1)}%', color: _primaryBrown),
                        _buildMiniStat('HIGHEST SCORE', '${maxPerc.toStringAsFixed(1)}%', color: _accentGreen),
                        _buildMiniStat('PASS RATE', '${((passed / total) * 100).toStringAsFixed(1)}%', color: (passed / total) >= 0.5 ? _accentGreen : Colors.redAccent),
                      ],
                    ),
                    const SizedBox(height: 30),
                    
                    // ── EXCEL SUCCESS NOTICE ──
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: _accentGreen.withOpacity(0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: _accentGreen.withOpacity(0.3))),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_circle, color: _accentGreen, size: 18),
                          SizedBox(width: 10),
                          Text("Detailed Excel Report has been successfully downloaded to your device.", style: TextStyle(color: _accentGreen, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    
                    // ── INDIVIDUAL STUDENT LIST ──
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(border: Border.all(color: _lightGrey), borderRadius: BorderRadius.circular(12), color: Colors.white),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: results.length,
                          separatorBuilder: (context, index) => const Divider(height: 1, color: _lightGrey),
                          itemBuilder: (context, i) {
                            var r = results[i];
                            double perc = (r['percentage'] as num?)?.toDouble() ?? 0.0;
                            String grade = r['grade'] ?? 'F';
                            
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                              leading: CircleAvatar(backgroundColor: _bgOffWhite, child: Text("${i + 1}", style: const TextStyle(color: _darkBrown, fontWeight: FontWeight.bold))),
                              title: Text(r['name'] ?? 'Unknown Student', style: const TextStyle(fontWeight: FontWeight.bold, color: _darkBrown)),
                              subtitle: Text("Reg No: ${r['roll_no'] ?? 'N/A'}  |  Set: ${r['set_id'] ?? 'A'}"),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text("Score: ${r['score']}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                      Text("$perc%", style: TextStyle(color: perc >= 50 ? _accentGreen : Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 12)),
                                    ],
                                  ),
                                  const SizedBox(width: 15),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: grade == 'A' || grade == 'B' ? _accentGreen.withOpacity(0.15) : (grade == 'F' ? Colors.redAccent.withOpacity(0.15) : _primaryBrown.withOpacity(0.15)), 
                                      borderRadius: BorderRadius.circular(8)
                                    ),
                                    child: Text(grade, style: TextStyle(fontWeight: FontWeight.w900, color: grade == 'A' || grade == 'B' ? _accentGreen : (grade == 'F' ? Colors.redAccent : _darkBrown))),
                                  )
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 25),
                    
                    // ── FOOTER BUTTON ──
                    SizedBox(
                      width: double.infinity, height: 56,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.done_all, color: Colors.white),
                        style: ElevatedButton.styleFrom(backgroundColor: _darkBrown, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                        onPressed: () => Navigator.of(context).pop(),
                        label: const Text('CLOSE REPORT', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1, fontSize: 15)),
                      ),
                    )
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // 🚨 GENERATE PDF AS BYTES (Returns raw Uint8List instead of Auto Download)
  Future<Uint8List> _generateWebPDFBytes(String uni, String campus, String sub, String cls, String qName, String time, String date, String qr, String totalMarks, List<Map<String, dynamic>> qs, String setID) async {
    final pdf = pw.Document();
    
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (ctx) => [
        if (_layoutType == 'Standard') 
           _build40QHeader(uni, campus, sub, qName, date, time, qr, totalMarks, setID)
        else 
           _build16QHeader(uni, campus, sub, cls, qName, time, date, qr, totalMarks, setID),
           
        pw.SizedBox(height: 15),
        if (_layoutType == 'Standard') _build40QMatrix() else _build16QMatrix(),
        pw.SizedBox(height: 20),
        
        if (_layoutType == 'Standard')
          pw.Text("EXAMINATION QUESTIONS", style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700)),
        
        pw.SizedBox(height: 10),
        _pdfQuestionsList(qs),
      ],
    ));
    
    return await pdf.save(); // Return bytes instead of layoutPdf
  }

  pw.Widget _build40QHeader(String u, String c, String s, String qn, String d, String t, String qr, String totalMarks, String setID) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text("$u${c.isNotEmpty ? ', $c' : ''}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12, color: PdfColors.grey700)),
            pw.SizedBox(height: 5),
            pw.Text("$s $qn (Set-$setID)", style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 5),
            pw.Text("Date: $d  |  Time Limit: $t minutes  |  Total Marks: $totalMarks", style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700)),
            pw.SizedBox(height: 15),
            pw.Row(children: [
              pw.Text("STUDENT NAME: _________________________  ", style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
              pw.Text("ROLL NO: __________________", style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
            ])
          ]
        ),
        pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: qr, width: 80, height: 80),
      ]
    );
  }

  pw.Widget _build16QHeader(String u, String c, String s, String cls, String qn, String t, String d, String qr, String totalMarks, String setID) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text("$u ${c.isNotEmpty ? '- $c' : ''}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14, color: PdfColors.grey800)),
        pw.SizedBox(height: 5),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.SizedBox(width: 80), 
            pw.Text("$s $qn (Set-$setID)", style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: qr, width: 80, height: 80),
          ]
        ),
        pw.SizedBox(height: 10),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text("Class: $cls", style: const pw.TextStyle(fontSize: 12)),
            pw.Text("Total Marks: $totalMarks", style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          ]
        ),
        pw.SizedBox(height: 5),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text("Date: $d", style: const pw.TextStyle(fontSize: 12)),
            pw.Text("Time: $t Minutes", style: const pw.TextStyle(fontSize: 12)),
          ]
        ),
        pw.SizedBox(height: 15),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text("Name: _______________________________", style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
            pw.Text("Registration #: _______________________", style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          ]
        ),
      ]
    );
  }

  pw.Widget _anchorSquare() => pw.Container(width: _kAnchorSize, height: _kAnchorSize, color: PdfColors.black);

  pw.Widget _build40QMatrix() {
    return pw.Container(
      decoration: pw.BoxDecoration(border: pw.Border.all(width: 2, color: PdfColors.black)),
      child: pw.Stack(
        children: [
          pw.Positioned(top: 0, left: 0, child: _anchorSquare()),
          pw.Positioned(top: 0, right: 0, child: _anchorSquare()),
          pw.Positioned(bottom: 0, left: 0, child: _anchorSquare()),
          pw.Positioned(bottom: 0, right: 0, child: _anchorSquare()),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 15, vertical: 15),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: List.generate(4, (col) {
                return pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: List.generate(10, (row) {
                    int qNum = (col * 10) + row + 1;
                    return pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 6),
                      child: pw.Row(children: [pw.SizedBox(width: 20, child: pw.Text("$qNum.", style: const pw.TextStyle(fontSize: 10))), _pdfBubble("A"), _pdfBubble("B"), _pdfBubble("C"), _pdfBubble("D")])
                    );
                  })
                );
              })
            )
          )
        ]
      )
    );
  }

  pw.Widget _build16QMatrix() {
    return pw.Container(
      decoration: pw.BoxDecoration(border: pw.Border.all(width: 2, color: PdfColors.black)),
      child: pw.Stack(
        children: [
          pw.Positioned(top: 0, left: 0, child: _anchorSquare()),
          pw.Positioned(top: 0, right: 0, child: _anchorSquare()),
          pw.Positioned(bottom: 0, left: 0, child: _anchorSquare()),
          pw.Positioned(bottom: 0, right: 0, child: _anchorSquare()),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 15, vertical: 15),
            child: pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey600),
              columnWidths: {0: const pw.FlexColumnWidth(1), 1: const pw.FlexColumnWidth(1)},
              children: [
                pw.TableRow(children: [pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text("Answers Part-I", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline))), pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text("Answers Part-II", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline)))]),
                ...List.generate(8, (i) {
                  return pw.TableRow(
                    children: [
                      pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Row(children: [pw.SizedBox(width: 30, child: pw.Text("Q0${i+1}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold))), pw.SizedBox(width: 10), _pdfBubble("A"), _pdfBubble("B"), _pdfBubble("C"), _pdfBubble("D")])),
                      pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Row(children: [pw.SizedBox(width: 30, child: pw.Text("Q0${i+1}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold))), pw.SizedBox(width: 10), _pdfBubble("A"), _pdfBubble("B"), _pdfBubble("C"), _pdfBubble("D")])),
                    ]
                  );
                })
              ]
            )
          )
        ]
      )
    );
  }

  pw.Widget _pdfBubble(String l) => pw.Container(margin: const pw.EdgeInsets.symmetric(horizontal: 4), width: 14, height: 14, decoration: pw.BoxDecoration(shape: pw.BoxShape.circle, border: pw.Border.all(color: PdfColors.grey)), child: pw.Center(child: pw.Text(l, style: const pw.TextStyle(fontSize: 7))));

  pw.Widget _pdfQuestionsList(List<Map<String, dynamic>> qs) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: List.generate(qs.length, (i) {
        pw.Widget? header;
        if (_layoutType == '16_Q_Part') {
          if (i == 0) header = pw.Padding(padding: const pw.EdgeInsets.only(bottom: 10), child: pw.Text("Part-I", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline)));
          if (i == 8) header = pw.Padding(padding: const pw.EdgeInsets.only(top: 15, bottom: 10), child: pw.Text("Part-II", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline)));
        }
        int displayNum = (_layoutType == '16_Q_Part' && i >= 8) ? (i - 7) : (i + 1);

        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (header != null) header,
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 10, top: 10),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text("Q$displayNum: ${qs[i]['question']}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                  pw.SizedBox(height: 5),
                  if (_layoutType == '16_Q_Part') 
                     pw.Table(
                       border: pw.TableBorder.all(),
                       children: [
                         pw.TableRow(children: [pw.Padding(padding: const pw.EdgeInsets.all(3), child: pw.Text("A. ${qs[i]['options'][0]}", style: const pw.TextStyle(fontSize: 9))), pw.Padding(padding: const pw.EdgeInsets.all(3), child: pw.Text("B. ${qs[i]['options'][1]}", style: const pw.TextStyle(fontSize: 9)))]),
                         pw.TableRow(children: [pw.Padding(padding: const pw.EdgeInsets.all(3), child: pw.Text("C. ${qs[i]['options'][2]}", style: const pw.TextStyle(fontSize: 9))), pw.Padding(padding: const pw.EdgeInsets.all(3), child: pw.Text("D. ${qs[i]['options'][3]}", style: const pw.TextStyle(fontSize: 9)))]),
                       ]
                     )
                  else
                     pw.Column(
                       crossAxisAlignment: pw.CrossAxisAlignment.start,
                       children: [
                         pw.Text("A) ${qs[i]['options'][0]}", style: const pw.TextStyle(fontSize: 9)), pw.Text("B) ${qs[i]['options'][1]}", style: const pw.TextStyle(fontSize: 9)), pw.Text("C) ${qs[i]['options'][2]}", style: const pw.TextStyle(fontSize: 9)), pw.Text("D) ${qs[i]['options'][3]}", style: const pw.TextStyle(fontSize: 9)),
                       ]
                     )
                ]
              )
            )
          ]
        );
      })
    );
  }

  Future<void> _deleteLog(String id) async => FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).collection('scan_logs').doc(id).delete();
  Future<void> _deleteQuiz(String id) async => FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).collection('quizzes').doc(id).delete();
}