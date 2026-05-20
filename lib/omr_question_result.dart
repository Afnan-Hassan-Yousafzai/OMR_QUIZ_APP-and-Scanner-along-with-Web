// ============================================================
// FILE: omr_question_result.dart
// MODEL: OMRQuestionResult — fully typed, no dynamic casting
// ============================================================

class OMRQuestionResult {
  final int questionNumber;       // 1-based question index
  final String selectedOption;    // "A", "B", "C", "D", or "NONE"
  final String correctOption;     // "A", "B", "C", or "D"
  final bool isCorrect;           // selectedOption == correctOption
  final double relX;              // 0.0–1.0 relative X inside crop box
  final double relY;              // 0.0–1.0 relative Y inside crop box

  const OMRQuestionResult({
    required this.questionNumber,
    required this.selectedOption,
    required this.correctOption,
    required this.isCorrect,
    required this.relX,
    required this.relY,
  });

  @override
  String toString() =>
      'Q$questionNumber: selected=$selectedOption correct=$correctOption '
      'isCorrect=$isCorrect relX=${relX.toStringAsFixed(3)} relY=${relY.toStringAsFixed(3)}';
}
