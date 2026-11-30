import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/profile_service.dart';
import '../theme.dart';

/// The player's animal face in a circle, ringed by today's progress: the
/// green arc grows with each of today's puzzles solved. [badge] sits at the
/// bottom ("2/3"), [onEdit] adds a pencil to change the face.
class AvatarRing extends StatelessWidget {
  const AvatarRing({super.key, required this.avatar, required this.progress, this.size = 64, this.badge, this.onEdit});

  final String avatar;

  /// 0 to 1.
  final double progress;
  final double size;
  final String? badge;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final stroke = max(4.0, size * 0.06);
    return SizedBox(
      width: size,
      height: size + (badge != null ? stroke : 0),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _Ring(progress.clamp(0.0, 1.0), p.success, p.rule, stroke),
            child: SizedBox.square(
              dimension: size,
              child: Center(
                child: Container(
                  width: size - stroke * 3.2,
                  height: size - stroke * 3.2,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: p.card),
                  child: Text(avatar, style: TextStyle(fontSize: size * 0.46, height: 1)),
                ),
              ),
            ),
          ),
          if (badge != null)
            Positioned(
              bottom: -stroke * 0.4,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: size * 0.08, vertical: size * 0.02),
                decoration: BoxDecoration(
                  color: p.success,
                  borderRadius: BorderRadius.circular(size),
                  border: Border.all(color: p.paper, width: 2),
                ),
                child: Text(
                  badge!,
                  style: TextStyle(
                    fontSize: max(10, size * 0.14),
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF10261A),
                  ),
                ),
              ),
            ),
          if (onEdit != null)
            Positioned(
              right: size * 0.02,
              bottom: size * 0.1,
              child: Material(
                color: const Color(0xFFFF4F8B),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onEdit,
                  child: Padding(
                    padding: EdgeInsets.all(size * 0.06),
                    child: Icon(Icons.edit_rounded, size: size * 0.14, color: Colors.white),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.progress, this.colour, this.track, this.stroke);
  final double progress;
  final Color colour, track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inset = rect.deflate(stroke / 2);
    canvas.drawArc(
      inset,
      0,
      2 * pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (progress > 0) {
      canvas.drawArc(
        inset,
        -pi / 2,
        2 * pi * progress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = colour,
      );
    }
  }

  @override
  bool shouldRepaint(_Ring old) => old.progress != progress || old.colour != colour || old.track != track;
}

/// A grid of the faces to pick from; returns the one tapped.
Future<String?> pickAvatar(BuildContext context, String current) => showModalBottomSheet<String>(
  context: context,
  showDragHandle: true,
  builder: (context) {
    final p = context.palette;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Choose your avatar', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                for (final a in ProfileService.avatars)
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => Navigator.pop(context, a),
                    child: Container(
                      width: 60,
                      height: 60,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: a == current ? p.accentSoft : p.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: a == current ? p.accent : p.rule, width: a == current ? 2.5 : 1),
                      ),
                      child: Text(a, style: const TextStyle(fontSize: 32)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  },
);
