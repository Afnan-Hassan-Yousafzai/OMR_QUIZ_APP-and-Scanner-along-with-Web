// ============================================================
// FILE: omr_pdf_generator.dart
// PDF: Generates OMR sheet consistent with pixel engine layout
//
// pubspec.yaml mein yeh add karo:
//   pdf: ^3.10.8
//   path_provider: ^2.1.2
// ============================================================

import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class OMRPdfGenerator {
  // ── Layout constants (must match omr_pixel_engine.dart) ───
  // 4 columns × 10 rows = 40 questions max
  static const int _kColumns     = 4;
  static const int _kRowsPerCol  = 10;

  // Bubble dimensions (PDF points)
  static const double _kBubbleDiameter = 12.5;
  static const double _kBubbleGap      = 3.0;
  static const double _kLabelWidth     = 20.0;

  // Anchor square size (must be recognisable by _findAnchor in engine)
  static const double _kAnchorSize = 12.0;

  // ── Public API ─────────────────────────────────────────────
  static Future<File> generateOMRSheet({
    String? universityName,
    required String quizTitle,
    String? quizDate,
    String? quizDuration,
    required String answerKey,
    required List<Map<String, dynamic>> questionsData,
  }) async {
    assert(answerKey.isNotEmpty, 'answerKey cannot be empty');
    assert(questionsData.isNotEmpty, 'questionsData cannot be empty');

    final int activeQ = answerKey.length.clamp(1, _kColumns * _kRowsPerCol);
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(35),
        build: (pw.Context context) => [
          _buildHeader(universityName, quizTitle, quizDate, quizDuration, activeQ, answerKey),
          pw.SizedBox(height: 12),
          _buildStudentBar(),
          pw.SizedBox(height: 16),
          _buildOMRMatrix(activeQ),
          pw.SizedBox(height: 24),
          _buildQuestionsSection(questionsData, activeQ),
        ],
      ),
    );

    final dir  = await getTemporaryDirectory();
    final file = File('${dir.path}/omr_sheet.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  // ── Header ─────────────────────────────────────────────────
  static pw.Widget _buildHeader(
    String? uniName, String title, String? date, String? duration,
    int totalQ, String answerKey,
  ) {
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
                    style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold,
                        color: PdfColors.brown900)),
                pw.SizedBox(height: 2),
              ],
              pw.Text(title.toUpperCase(),
                  style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold,
                      color: PdfColors.black)),
              pw.SizedBox(height: 5),
              pw.Row(children: [
                if (date != null && date.trim().isNotEmpty)
                  pw.Text('Date: $date   |   ',
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800)),
                if (duration != null && duration.trim().isNotEmpty)
                  pw.Text('Time Limit: $duration',
                      style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey900)),
              ]),
            ],
          ),
        ),
        // QR Code — placed OUTSIDE the OMR matrix (no anchor interference)
        pw.Container(
          padding: const pw.EdgeInsets.all(4),
          decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey800, width: 1)),
          child: pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(),
            data: '$totalQ:$answerKey',
            width: 70,
            height: 70,
          ),
        ),
      ],
    );
  }

  // ── Student credentials bar ────────────────────────────────
  static pw.Widget _buildStudentBar() {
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
          pw.Text('STUDENT NAME: ___________________________',
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey800)),
          pw.Text('ROLL NO: _______________',
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey800)),
        ],
      ),
    );
  }

  // ── OMR Matrix box ─────────────────────────────────────────
  // Corner anchors are 12×12 solid black squares at exact corners.
  // Internal padding: H=26pt, V=18pt — matches engine's padLeft/padTop.
  static pw.Widget _buildOMRMatrix(int totalQ) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 1.5),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Stack(
        children: [
          // ── Corner anchor squares ───────────────────────────
          pw.Positioned(top: 0,  left: 0,  child: _anchor()),
          pw.Positioned(top: 0,  right: 0, child: _anchor()),
          pw.Positioned(bottom: 0, left: 0,  child: _anchor()),
          pw.Positioned(bottom: 0, right: 0, child: _anchor()),

          // ── Bubble grid (padded away from anchors) ──────────
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 26, vertical: 18),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: _buildColumns(totalQ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _anchor() => pw.Container(
        width: _kAnchorSize,
        height: _kAnchorSize,
        color: PdfColors.black,
      );

  static List<pw.Widget> _buildColumns(int totalQ) {
    final List<pw.Widget> cols = [];

    for (int col = 0; col < _kColumns; col++) {
      final List<pw.Widget> rows = [];
      final int startQ = col * _kRowsPerCol + 1;
      
      // 🚨 THE FIX: Removed .clamp(0, totalQ) so it always renders a strict 4x10 grid
      final int endQ   = startQ + _kRowsPerCol - 1;

      for (int q = startQ; q <= endQ; q++) {
        rows.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 5),
            child: pw.Row(
              children: [
                // Question number label
                pw.SizedBox(
                  width: _kLabelWidth,
                  child: pw.Text('$q.',
                      style: pw.TextStyle(fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey700)),
                ),
                // A B C D bubbles
                _bubble('A'), pw.SizedBox(width: _kBubbleGap),
                _bubble('B'), pw.SizedBox(width: _kBubbleGap),
                _bubble('C'), pw.SizedBox(width: _kBubbleGap),
                _bubble('D'),
              ],
            ),
          ),
        );
      }

      cols.add(pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: rows,
      ));
    }

    return cols;
  }

  static pw.Widget _bubble(String label) {
    return pw.Container(
      width:  _kBubbleDiameter,
      height: _kBubbleDiameter,
      decoration: const pw.BoxDecoration(
        shape: pw.BoxShape.circle,
        border: pw.Border.fromBorderSide(
            pw.BorderSide(color: PdfColors.grey900, width: 0.75)),
      ),
      child: pw.Center(
        child: pw.Text(label,
            style: pw.TextStyle(fontSize: 6, fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey800)),
      ),
    );
  }

  // ── Questions section ──────────────────────────────────────
  static pw.Widget _buildQuestionsSection(
      List<Map<String, dynamic>> questions, int activeQ) {
    final List<pw.Widget> items = [
      pw.Text('EXAMINATION QUESTIONS',
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold,
              color: PdfColors.brown900, letterSpacing: 0.8)),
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
              pw.Text('Q${i + 1}: ${q['question']}',
                  style: pw.TextStyle(fontSize: 10.5,
                      fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
              pw.SizedBox(height: 4),
              pw.Padding(
                padding: const pw.EdgeInsets.only(left: 14),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    for (int o = 0; o < opts.length && o < 4; o++)
                      pw.Text('${['A', 'B', 'C', 'D'][o]}) ${opts[o]}',
                          style: const pw.TextStyle(fontSize: 9.5,
                              color: PdfColors.grey900)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: items,
    );
  }
}