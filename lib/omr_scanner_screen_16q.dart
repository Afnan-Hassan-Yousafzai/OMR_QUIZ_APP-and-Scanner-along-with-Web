import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:http/http.dart' as http;
import 'omr_view_finder_mask.dart'; 

class OMRScannerScreen16Q extends StatefulWidget {
  const OMRScannerScreen16Q({super.key});

  @override
  State<OMRScannerScreen16Q> createState() => _OMRScannerScreen16QState();
}

class _OMRScannerScreen16QState extends State<OMRScannerScreen16Q> {
  static const Color _bgOffWhite   = Color(0xFFFAF8F5);
  static const Color _primaryBrown = Color(0xFF8D6E63);
  static const Color _darkBrown    = Color(0xFF4E342E);

  int _currentScore = 0;
  int _totalQuestions = 0;
  List<int> _wrongQsList = [];
  String? _markedImageBase64; 
  String? _scannedKey; 

  CameraController? _cameraController;
  bool _isCameraInitialized = false;
  bool _isProcessing = false;
  bool _scanComplete = false;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      final backCamera = cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      // 🚨 WEB-STYLE QUALITY: Camera ko Max par set kiya hai taake QR phatay na
      _cameraController = CameraController(
        backCamera,
        ResolutionPreset.max, 
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.jpeg : ImageFormatGroup.bgra8888,
      );

      await _cameraController!.initialize();
      await _cameraController!.setFocusMode(FocusMode.auto); 
      await _cameraController!.setFlashMode(FlashMode.off);

      if (mounted) {
        setState(() {
          _isCameraInitialized = true;
        });
      }
    } catch (e) {
      debugPrint("Camera Error: $e");
    }
  }

  // 🚨 THE WEB FLOW: Seedha picture lo aur server ko bhejo!
  Future<void> _captureAndAnalyze() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;

    setState(() { _isProcessing = true; });

    try {
      // 1. Ek perfect focus wali tasweer lein
      final XFile imageFile = await _cameraController!.takePicture();

      // 2. Fallback key (Sirf isliye taake server ko pata ho yeh 16-Q wali screen hai)
      // Lekin server pehle asli QR parhne ki koshish karega (Web ki tarah)
      String fallbackKey = "FallbackKey|Part-I: Q1=A,Q2=A,Q3=A,Q4=A,Q5=A,Q6=A,Q7=A,Q8=A|Part-II: Q1=A,Q2=A,Q3=A,Q4=A,Q5=A,Q6=A,Q7=A,Q8=A";

      // 3. Send direct to server
      var request = http.MultipartRequest('POST', Uri.parse('https://afnanhassan2004-omr-backend-api.hf.space/process-omr/'));
      request.files.add(await http.MultipartFile.fromPath('file', imageFile.path));
      request.fields['qr_payload'] = fallbackKey; 

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);
      
      if (response.statusCode == 200) {
        var resData = jsonDecode(response.body);

        if (resData['success'] == true) {
          setState(() {
            _currentScore = (resData['score'] as num?)?.toInt() ?? 0;
            _totalQuestions = (resData['total_marks'] as num?)?.toInt() ?? (resData['total'] as num?)?.toInt() ?? 0;
            _wrongQsList = List<int>.from(resData['wrong_qs'] ?? []);
            _markedImageBase64 = resData['marked_image']; 
            
            // 🚨 Result: Server ne jo asli QR read kiya hai wo yahan aayega
            _scannedKey = resData['raw_payload'] ?? "QR Could Not Be Read"; 
            
            _isProcessing = false;
            _scanComplete = true;
          });
        } else {
          _showErrorDialog("Evaluation Failed", resData['error'] ?? "Alignment Failed.");
        }
      } else {
        _showErrorDialog("Server Error", "Backend is not reachable (Code: ${response.statusCode}).");
      }
    } catch (e) {
      _showErrorDialog("Network Exception", "Connection failed.\n$e");
    } finally {
      if (!_scanComplete && mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _showErrorDialog(String title, String message) {
    setState(() => _isProcessing = false);
    showDialog(context: context, builder: (ctx) => AlertDialog(
      title: Text(title, style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
      content: Text(message),
      actions: [TextButton(onPressed: () { Navigator.of(ctx).pop(); }, child: const Text('RETRY'))],
    ));
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          if (_isCameraInitialized)
            SizedBox(width: size.width, height: size.height, child: FittedBox(fit: BoxFit.cover, child: SizedBox(width: _cameraController!.value.previewSize!.height, height: _cameraController!.value.previewSize!.width, child: CameraPreview(_cameraController!)))),
          
          if (!_scanComplete) OMRViewfinderMask(screenSize: size),

          // 🚨 INSTRUCTIONS
          if (!_scanComplete && !_isProcessing)
            Positioned(
              top: 60, left: 0, right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(color: Colors.orange.shade700.withOpacity(0.9), borderRadius: BorderRadius.circular(20)),
                  child: const Text('Align 16-Q Paper & Press Capture', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ),

          if (!_scanComplete && !_isProcessing)
            Positioned(
              bottom: 45, left: 0, right: 0,
              child: Center(
                child: GestureDetector(
                  onTap: _captureAndAnalyze,
                  child: Container(
                    height: 80, width: 80,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4), color: Colors.orange.shade700.withOpacity(0.3)),
                    child: Center(child: Container(height: 60, width: 60, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white), child: Icon(Icons.camera_enhance_rounded, color: Colors.orange.shade700, size: 28))),
                  ),
                ),
              ),
            ),

          if (_isProcessing)
            Container(color: _darkBrown.withOpacity(0.88), child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: const [CircularProgressIndicator(color: _bgOffWhite), SizedBox(height: 18), Text('UPLOADING TO SERVER...', style: TextStyle(color: _bgOffWhite, letterSpacing: 2, fontWeight: FontWeight.bold))]))),

          if (_scanComplete) _buildResultsOverlay(size),
        ],
      ),
    );
  }

  Widget _buildResultsOverlay(Size size) {
    return Container(
      width: double.infinity, height: double.infinity, color: _bgOffWhite,
      child: SafeArea(
        child: Column(
          children: [
            Container(padding: const EdgeInsets.all(20), color: Colors.white, child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('EVALUATION RESULTS', style: TextStyle(color: _darkBrown, fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1)),
              IconButton(icon: const Icon(Icons.close, color: _darkBrown), onPressed: () { setState(() { _scanComplete = false; _markedImageBase64 = null; _scannedKey = null; }); })
            ])),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Container(
                  width: double.infinity, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.orange.shade700.withOpacity(0.3), width: 2), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)]),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: _markedImageBase64 != null ? InteractiveViewer(panEnabled: true, minScale: 1.0, maxScale: 4.0, child: Image.memory(base64Decode(_markedImageBase64!), fit: BoxFit.contain)) : const Center(child: Text("AR Image not available.", style: TextStyle(color: Colors.grey))),
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: Colors.white, borderRadius: const BorderRadius.only(topLeft: Radius.circular(30), topRight: Radius.circular(30)), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5))]),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(children: [const Text('FINAL SCORE', style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold)), const SizedBox(height: 4), Text('$_currentScore / $_totalQuestions', style: const TextStyle(color: _darkBrown, fontSize: 32, fontWeight: FontWeight.w900))]),
                      Column(children: [const Text('ACCURACY', style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold)), const SizedBox(height: 4), Text('${((_totalQuestions > 0 ? (_currentScore / _totalQuestions) : 0) * 100).toStringAsFixed(1)}%', style: const TextStyle(color: Colors.green, fontSize: 32, fontWeight: FontWeight.w900))]),
                    ],
                  ),
                  if (_scannedKey != null && _scannedKey!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12), width: double.infinity,
                      decoration: BoxDecoration(color: Colors.orange.shade700.withOpacity(0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.orange.shade700.withOpacity(0.3))),
                      child: Column(
                        children: [
                          Text("DECODED ANSWER KEY", style: TextStyle(color: Colors.orange.shade700, fontWeight: FontWeight.bold, fontSize: 10, letterSpacing: 1)),
                          const SizedBox(height: 6),
                          Text(_scannedKey!, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Courier', fontSize: 12, fontWeight: FontWeight.bold, color: _darkBrown)),
                        ],
                      ),
                    ),
                  ],
                  if (_wrongQsList.isNotEmpty) ...[const SizedBox(height: 16), Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: Text('Wrong Questions: ${_wrongQsList.join(", ")}', style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)))],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity, height: 54,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.document_scanner, color: Colors.white), label: const Text('SCAN ANOTHER PAPER', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.orange.shade700, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      onPressed: () { setState(() { _scanComplete = false; _markedImageBase64 = null; _scannedKey = null; }); },
                    ),
                  )
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}