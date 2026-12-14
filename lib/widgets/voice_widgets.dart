import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme.dart';

class VoiceLogo extends StatelessWidget {
  const VoiceLogo({super.key, this.size = 46});
  final double size;
  @override Widget build(BuildContext context) => Container(
    width: size, height: size, decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size*.28), color: VFColors.primary),
    child: Icon(Icons.graphic_eq_rounded, color: Colors.white, size: size*.65));
}

class AudioWave extends StatelessWidget {
  const AudioWave({super.key, this.height = 90});
  final double height;
  @override Widget build(BuildContext context) => SizedBox(height: height,
    child: CustomPaint(painter: _WavePainter(), child: const SizedBox.expand()));
}

class _WavePainter extends CustomPainter {
  @override void paint(Canvas canvas, Size size) {
    final count = 45;
    final gap = size.width / count;
    for (var i=0; i<count; i++) {
      final fraction = (0.17 + math.sin(i*1.71).abs()*math.cos(i*.37).abs()*.76);
      final h = fraction * size.height;
      final paint = Paint()..color = i < count*.45 ? VFColors.lavender : VFColors.primary.withValues(alpha: .38);
      canvas.drawRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(i*gap+gap*.2, (size.height-h)/2, gap*.53, h),
        const Radius.circular(8)), paint);
    }
  }
  @override bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(children: [Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))),
      if (trailing != null) trailing!]));
}
