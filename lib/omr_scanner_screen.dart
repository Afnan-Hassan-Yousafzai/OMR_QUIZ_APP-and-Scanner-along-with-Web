// ============================================================
// FILE: omr_scanner_screen.dart
// SCANNER UI: Python Server Integration (Text-Based Report)
// ============================================================

import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class OMRScannerScreen extends StatefulWidget {
  const OMRScannerScreen({super.key});

  @override
  State<OMRScannerScreen> createState() => _OMRScannerScreenState();
}

class _OMRScannerScreenState extends State<OMRScannerScreen> {
  static const Color _bgOffWhite   = Color(0xFFFAF8F5);
  static const Color _primaryBrown = Color(0xFF8D6E63);
  static const Color _darkBrown    = Color(0xFF4E342E);

  static const double _kBoxWidthFraction = 0.90;
  static const double _kA4AspectRatio    = 1.414;

  // ── STATE VARIABLES FIXED ──
  int _currentScore    = 0;
  int _totalQuestions  = 0;
  List<int> _wrongQsList = [];
  List<int> _unattemptedQsList = [];
  
  CameraController? _cameraController;
  bool _isCameraInitialized = false;
  bool _isProcessing        = false;
  bool _scanComplete        = false; // Added this missing variable

  final BarcodeScanner _barcodeScanner =
      BarcodeScanner(formats: [BarcodeFormat.qrCode]);

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  @override
  void dispose() {
    _barcodeScanner.close();
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _initCamera() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) return;

    _cameraController = CameraController(
      cameras.first,
      ResolutionPreset.high,
      enableAudio: false,
    );

    try {
      await _cameraController!.initialize();
      if (mounted) setState(() => _isCameraInitialized = true);
    } catch (e) {
      debugPrint('Camera init error: $e');
    }
  }

  Future<void> _captureAndAnalyze() async {
    if (_isProcessing || _cameraController == null) return;
    setState(() => _isProcessing = true);

    try {
      final XFile photo = await _cameraController!.takePicture();
      await _cameraController!.pausePreview();

      final inputImage = InputImage.fromFilePath(photo.path);
      final barcodes   = await _barcodeScanner.processImage(inputImage);

      if (barcodes.isEmpty) {
        _showError('No QR Code detected! Make sure it is inside the frame.');
        return;
      }

      final String? qrData = barcodes.first.rawValue;
      if (qrData == null) return;

      // 🚨 REPLACE WITH YOUR LAPTOP's IPv4 ADDRESS 🚨
      // Cmd par 'ipconfig' likh kar IPv4 Address check karein.
      var request = http.MultipartRequest('POST', Uri.parse('https://omr-server-xqv9.onrender.com/process-omr/'));
      
      request.fields['qr_payload'] = qrData;
      request.files.add(await http.MultipartFile.fromPath('file', photo.path));

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);
      
      var result = jsonDecode(response.body);

      if (result['success'] == true) {
        if (mounted) {
          setState(() {
            _currentScore = result['score'];
            _totalQuestions = result['total'];
            
            _wrongQsList = List<int>.from(result['wrong_qs']);
            _unattemptedQsList = List<int>.from(result['unattempted']);
            
            _isProcessing = false;
            _scanComplete = true; 
          });
        }
      } else {
        _showError('Server Error: ${result['error']}');
      }

    } catch (e) {
      _showError('Connection failed! Make sure Python server is running and IP is correct. Details: $e');
    }
  }

  void _resetScan() {
    setState(() {
      _scanComplete = false;
      _wrongQsList = [];
      _unattemptedQsList = [];
    });
    _cameraController?.resumePreview();
  }

  void _showError(String message) {
    if (mounted) setState(() => _isProcessing = false);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: const [
            Icon(Icons.error_outline, color: _primaryBrown),
            SizedBox(width: 10),
            Text('Scan Failed', style: TextStyle(color: _darkBrown, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(message, style: TextStyle(color: _darkBrown.withOpacity(0.8), height: 1.5)),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _cameraController?.resumePreview();
            },
            child: const Text('TRY AGAIN', style: TextStyle(color: _primaryBrown, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isCameraInitialized || _cameraController == null) {
      return const Scaffold(
        backgroundColor: _darkBrown,
        body: Center(child: CircularProgressIndicator(color: _bgOffWhite)),
      );
    }

    final Size screen = MediaQuery.of(context).size;
    final double camAR = _cameraController!.value.aspectRatio;
    final double screenAR = screen.width / screen.height;
    
    double scale = 1 / (camAR * screenAR);
    if (scale < 1) scale = 1 / scale;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Transform.scale(
            scale: scale,
            alignment: Alignment.center,
            child: Center(
              child: CameraPreview(_cameraController!),
            ),
          ),

          _buildScanMask(screen),

          if (_scanComplete && !_isProcessing)
            _buildDetailedScoreCard(),

          if (!_scanComplete && !_isProcessing)
            _buildCaptureButton(),

          if (_isProcessing)
            _buildProcessingOverlay(),
        ],
      ),
    );
  }

  Widget _buildScanMask(Size screen) {
    final double boxW    = screen.width  * _kBoxWidthFraction;
    final double boxH    = (boxW * _kA4AspectRatio).clamp(0.0, screen.height);
    final double boxLeft = (screen.width  - boxW) / 2;
    final double boxTop  = (screen.height - boxH) / 2;

    const double cornerSize = 26;
    const double stroke     = 4.5;
    BorderSide white = const BorderSide(color: Colors.white, width: stroke);

    return Stack(
      children: [
        Positioned(left: boxLeft, top: boxTop, child: Container(width: boxW, height: boxH, decoration: BoxDecoration(border: Border.all(color: Colors.white.withOpacity(0.18), width: 1), borderRadius: BorderRadius.circular(10)))),
        Positioned(left: boxLeft, top: boxTop, child: _corner([white, white, BorderSide.none, BorderSide.none], cornerSize)),
        Positioned(right: boxLeft, top: boxTop, child: _corner([white, BorderSide.none, BorderSide.none, white], cornerSize)),
        Positioned(left: boxLeft, bottom: boxTop, child: _corner([BorderSide.none, white, white, BorderSide.none], cornerSize)),
        Positioned(right: boxLeft, bottom: boxTop, child: _corner([BorderSide.none, BorderSide.none, white, white], cornerSize)),
      ],
    );
  }

  Widget _corner(List<BorderSide> sides, double size) {
    return Container(width: size, height: size, decoration: BoxDecoration(border: Border(top: sides[0], right: sides[1], bottom: sides[2], left: sides[3])));
  }

  Widget _buildDetailedScoreCard() {
    final double pct = _totalQuestions > 0 ? _currentScore / _totalQuestions : 0;
    final Color scoreColor = pct >= 0.7 ? const Color(0xFF00C853) : pct >= 0.4 ? const Color(0xFFFFA000) : const Color(0xFFD50000);

    return Positioned(
      top: 50, left: 18, right: 18,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.96),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _primaryBrown.withOpacity(0.3), width: 1.5),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 12)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('OMR EVALUATION', style: TextStyle(color: _primaryBrown, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text('$_currentScore', style: TextStyle(color: scoreColor, fontSize: 28, fontWeight: FontWeight.bold)),
                        Text(' / $_totalQuestions', style: const TextStyle(color: _darkBrown, fontSize: 20, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ],
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _darkBrown,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  ),
                  onPressed: _resetScan,
                  child: const Text('SCAN NEXT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 15),
            const Divider(color: Colors.grey, height: 1),
            const SizedBox(height: 10),
            
            if (_wrongQsList.isEmpty && _unattemptedQsList.isEmpty)
              const Text('🎉 Perfect Score! All answers are correct.', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 14))
            else ...[
              if (_wrongQsList.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('❌ Wrong: ${_wrongQsList.join(", ")}', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600, fontSize: 13)),
                ),
              if (_unattemptedQsList.isNotEmpty)
                Text('⚠️ Unattempted: ${_unattemptedQsList.join(", ")}', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.w600, fontSize: 13)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCaptureButton() {
    return Positioned(
      bottom: 45, left: 0, right: 0,
      child: Center(
        child: GestureDetector(
          onTap: _captureAndAnalyze,
          child: Container(
            height: 80, width: 80,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4), color: _darkBrown.withOpacity(0.3)),
            child: Center(child: Container(height: 60, width: 60, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white), child: const Icon(Icons.camera_enhance_rounded, color: _darkBrown, size: 28))),
          ),
        ),
      ),
    );
  }

  Widget _buildProcessingOverlay() {
    return Container(
      color: _darkBrown.withOpacity(0.88),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            CircularProgressIndicator(color: _bgOffWhite),
            SizedBox(height: 18),
            Text('ANALYSING OMR MATRIX...', style: TextStyle(color: _bgOffWhite, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.8)),
          ],
        ),
      ),
    );
  }
}