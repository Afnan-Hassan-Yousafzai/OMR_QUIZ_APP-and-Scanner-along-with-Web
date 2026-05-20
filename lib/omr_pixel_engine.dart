// ============================================================
// FILE: omr_pixel_engine.dart
// ENGINE: OpenCV Tracking with "Extreme Points Math"
// ============================================================
import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'omr_question_result.dart';

class OMRPixelEngine {
  static Future<List<OMRQuestionResult>> analyzeImage({
    required String imagePath,
    required String qrPayload,
  }) async {
    List<OMRQuestionResult> results = [];
    List<String> parts = qrPayload.split(":");
    if (parts.length != 2) throw Exception('INVALID_QR_PAYLOAD');

    int totalQuestions = int.parse(parts[0]); 
    String correctAnswerKey = parts[1].toUpperCase();

    cv.Mat src = cv.imread(imagePath, flags: cv.IMREAD_COLOR);
    if (src.isEmpty) throw Exception('IMAGE_DECODE_FAILED');

    // 1. Force Portrait
    if (src.width > src.height) {
      src = cv.rotate(src, cv.ROTATE_90_CLOCKWISE);
    }

    // 2. Crop to A4 Viewfinder Box
    int cropW = (src.width * 0.90).round();
    int cropH = (cropW * 1.414).round();
    if (cropH > src.height) {
      cropH = (src.height * 0.95).round();
      cropW = (cropH / 1.414).round();
    }

    int cropX = ((src.width - cropW) / 2).round();
    int cropY = ((src.height - cropH) / 2).round();

    cv.Rect rect = cv.Rect(cropX, cropY, cropW, cropH);
    cv.Mat cropped = src.region(rect);

    cv.Mat gray = cv.cvtColor(cropped, cv.COLOR_BGR2GRAY);
    cv.Mat blurred = cv.gaussianBlur(gray, (5, 5), 0);
    
    // 🚨 Relaxed Canny Edges for Dark Lighting
    cv.Mat edged = cv.canny(blurred, 30, 120); 

    // 3. Find Contours (OMR Box)
    final contoursInfo = cv.findContours(edged, cv.RETR_EXTERNAL, cv.CHAIN_APPROX_SIMPLE);
    final contours = contoursInfo.$1;

    if (contours.isEmpty) throw Exception('ANCHORS_NOT_FOUND');

    cv.VecPoint? largestContour;
    double maxArea = 0;

    for (var c in contours) {
      double area = cv.contourArea(c);
      // Dabba screen ka kam az kam 10% hona chahiye
      if (area > (cropW * cropH * 0.10) && area > maxArea) {
        largestContour = c;
        maxArea = area;
      }
    }

    if (largestContour == null) throw Exception('ANCHORS_NOT_FOUND');

    // 🚨 BULLETPROOF FIX: "CamScanner Extreme Points Math"
    // Yeh gol (rounded) corners ko ignore kar ke pure mathematical corners nikalega!
    List<cv.Point> pts = largestContour.toList();

    cv.Point tl = pts[0], tr = pts[0], bl = pts[0], br = pts[0];
    int minSum = 10000000, maxSum = -10000000;
    int minDiff = 10000000, maxDiff = -10000000;

    for (var p in pts) {
      int sum = p.x + p.y;
      int diff = p.y - p.x;

      if (sum < minSum) { minSum = sum; tl = p; }       // Top-Left
      if (sum > maxSum) { maxSum = sum; br = p; }       // Bottom-Right
      if (diff < minDiff) { minDiff = diff; tr = p; }   // Top-Right
      if (diff > maxDiff) { maxDiff = diff; bl = p; }   // Bottom-Left
    }

    // 4. Perspective Transform (Tedhe paper ko bilkul seedha aur flat kar dega)
    const int flatW = 800;
    const int flatH = 350;

    var srcPts = cv.VecPoint2f.fromList([
      cv.Point2f(tl.x.toDouble(), tl.y.toDouble()),
      cv.Point2f(tr.x.toDouble(), tr.y.toDouble()),
      cv.Point2f(br.x.toDouble(), br.y.toDouble()),
      cv.Point2f(bl.x.toDouble(), bl.y.toDouble()),
    ]);

    var dstPts = cv.VecPoint2f.fromList([
      cv.Point2f(0, 0),
      cv.Point2f(flatW.toDouble() - 1, 0),
      cv.Point2f(flatW.toDouble() - 1, flatH.toDouble() - 1),
      cv.Point2f(0, flatH.toDouble() - 1),
    ]);

    cv.Mat matrix = cv.getPerspectiveTransform(srcPts as cv.VecPoint, dstPts as cv.VecPoint);
    cv.Mat warped = cv.warpPerspective(gray, matrix, (flatW, flatH));

    var threshOutput = cv.threshold(warped, 0, 255, cv.THRESH_BINARY_INV | cv.THRESH_OTSU);
    cv.Mat thresh = threshOutput.$2;

    const List<List<double>> optionURatios = [
      [0.0931, 0.1233, 0.1535, 0.1837],
      [0.3452, 0.3754, 0.4056, 0.4358],
      [0.5973, 0.6275, 0.6577, 0.6879],
      [0.8494, 0.8796, 0.9098, 0.9400],
    ];
    
    const double startV = 0.0977; 
    const double stepV = 0.0866;  
    final int bubbleRadius = 10; 

    for (int q = 0; q < totalQuestions; q++) {
      int col = q ~/ 10; 
      int row = q % 10;  
      if (col >= 4) break;

      double v = startV + (row * stepV);
      int bestDarkPixels = 0;
      int bestOpt = -1;

      for (int opt = 0; opt < 4; opt++) {
        double u = optionURatios[col][opt];
        int cx = (u * flatW).toInt();
        int cy = (v * flatH).toInt();

        int x0 = (cx - bubbleRadius).clamp(0, flatW - 1);
        int y0 = (cy - bubbleRadius).clamp(0, flatH - 1);
        int w0 = (bubbleRadius * 2).clamp(1, flatW - x0);
        int h0 = (bubbleRadius * 2).clamp(1, flatH - y0);

        cv.Rect rectRoi = cv.Rect(x0, y0, w0, h0);
        cv.Mat bubbleRoi = thresh.region(rectRoi);

        int darkPixels = cv.countNonZero(bubbleRoi);
        if (darkPixels > bestDarkPixels) {
          bestDarkPixels = darkPixels;
          bestOpt = opt;
        }
      }

      String selectedOpt = 'NONE';
      if (bestDarkPixels > 80 && bestOpt != -1) { 
        selectedOpt = String.fromCharCode(65 + bestOpt);
      }

      String correctAns = (q < correctAnswerKey.length) ? correctAnswerKey[q] : "A";

      // 🚨 REVERSE MATH: Calculates the EXACT camera pixel for the AR Painter!
      double exactU = bestOpt != -1 ? optionURatios[col][bestOpt] : optionURatios[col][0];
      double origX = (1-exactU)*(1-v)*tl.x + exactU*(1-v)*tr.x + exactU*v*br.x + (1-exactU)*v*bl.x;
      double origY = (1-exactU)*(1-v)*tl.y + exactU*(1-v)*tr.y + exactU*v*br.y + (1-exactU)*v*bl.y;

      results.add(OMRQuestionResult(
        questionNumber: q + 1,
        selectedOption: selectedOpt,
        correctOption: correctAns,
        isCorrect: (selectedOpt == correctAns),
        relX: origX / cropW, 
        relY: origY / cropH,
      ));
    }
    
    return results;
  }
}