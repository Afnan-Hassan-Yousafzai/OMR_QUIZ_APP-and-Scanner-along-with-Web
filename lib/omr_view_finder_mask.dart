import 'package:flutter/material.dart';


class OMRViewfinderMask extends StatelessWidget {
  final Size screenSize;
  const OMRViewfinderMask({super.key, required this.screenSize});

  @override
  Widget build(BuildContext context) {
    // Defining target sheet box size constraints based on relative dimensions
    double boxWidth = screenSize.width * 0.85;
    double boxHeight = screenSize.height * 0.65;

    return ColorFiltered(
      colorFilter: ColorFilter.mode(
        Colors.black.withOpacity(0.65), 
        BlendMode.srcOut
      ),
      child: Stack(
        children: [
          // Background transparent anchor point
          Container(
            decoration: const BoxDecoration(
              color: Colors.transparent,
              backgroundBlendMode: BlendMode.dstOut,
            ),
          ),
          
          // The Center Target Framing Boundary Cut-out Box
          Center(
            child: Container(
              width: boxWidth,
              height: boxHeight,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          
          // Aesthetic Neon High-Tech Corners Overlay for Perfect Feedback Alignment
          Center(
            child: Container(
              width: boxWidth,
              height: boxHeight,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.cyanAccent, width: 2.5),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.cyanAccent.withOpacity(0.2),
                    blurRadius: 10,
                    spreadRadius: 1,
                  )
                ]
              ),
            ),
          ),
        ],
      ),
    );
  }
}