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
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.sunken,
        border: Border(top: BorderSide(color: p.accent.withValues(alpha: 0.7), width: 3)),
        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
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
          constraints: const BoxConstraints(minHeight: 56),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSlide(
                duration: still ? Duration.zero : Gem.slow,
                curve: Curves.elasticOut,
                offset: Offset(0, on ? -0.12 : 0),
                child: AnimatedScale(
                  duration: still ? Duration.zero : Gem.slow,
                  curve: Curves.elasticOut,
                  scale: on ? 1.12 : 1,
                  child: AnimatedContainer(
                    duration: Gem.normal,
                    width: 52,
                    height: 38,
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
                  color: on ? p.accent : p.inkSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
