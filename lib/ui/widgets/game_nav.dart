import 'package:flutter/material.dart';

import '../theme.dart';
import '../tokens.dart';

/// The bottom navigation as game buttons: each place is a round bubble, and
/// the one you are on pops up gold with a little bounce.
class GameNavBar extends StatelessWidget {
  const GameNavBar({super.key, required this.selected, required this.onSelect, required this.items});
  final int selected;
  final ValueChanged<int> onSelect;

  /// (outlined icon, filled icon, label) for each place.
  final List<(IconData, IconData, String)> items;

  @override
  Widget build(BuildContext context) {
    // A floating bar with its own colour and a gold rim, clear of the screen edges.
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
        // No fill, rim or shadow of its own: the buttons sit on the page's sky.
        child: DecoratedBox(
          decoration: const BoxDecoration(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
            child: Row(
              children: [
                for (final (i, (outline, filled, label)) in items.indexed)
                  Expanded(
                    child: _NavItem(
                      icon: i == selected ? filled : outline,
                      label: label,
                      on: i == selected,
                      onTap: () => onSelect(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.on, required this.onTap});
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final still = MediaQuery.of(context).disableAnimations;
    return Semantics(
      button: true,
      selected: on,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSlide(
                duration: still ? Duration.zero : Gem.slow,
                curve: Curves.elasticOut,
                offset: Offset.zero,
                child: AnimatedScale(
                  duration: still ? Duration.zero : Gem.slow,
                  curve: Curves.elasticOut,
                  scale: on ? 1.12 : 1,
                  child: AnimatedContainer(
                    duration: Gem.normal,
                    width: 50,
                    height: 34,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: on ? Gem.goldFace : null,
                      color: on ? null : Colors.white.withValues(alpha: 0.08),
                      boxShadow: on ? [const BoxShadow(color: Color(0xFFB07600), offset: Offset(0, 3)), ...Gem.glow(Gem.gold, 0.5)] : null,
                    ),
                    child: Icon(icon, size: 26, color: on ? Gem.navy : p.inkSoft),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: on ? FontWeight.w900 : FontWeight.w700,
                  color: Colors.white,
                  shadows: const [Shadow(color: Color(0xAA0E2A7A), blurRadius: 4, offset: Offset(0, 1))],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
