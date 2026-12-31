import 'package:flutter/material.dart';

import '../theme.dart';

/// The short write-up that goes with a puzzle: the scene, a note or
/// reference, the pun, or why the final answer fits. The admin types it as
/// one short paragraph (500 characters at most); it is shown after the puzzle
/// is solved, from the "About this puzzle" button on the play screen and in
/// the results sheet.
///
/// Empty text draws nothing. Blank lines or single line breaks both start a
/// new paragraph, so it reads well however it was typed.
class WriteUpCard extends StatelessWidget {
  const WriteUpCard({
    super.key,
    required this.text,
    this.title = 'About this puzzle',
    this.scrollable = false,
    this.titled = true,
    this.maxBodyHeight,
  });

  final String text;
  final String title;

  /// When set, the text scrolls inside the box once it is taller than this,
  /// so the box scrolls and the page around it does not.
  final double? maxBodyHeight;

  /// Draw the title above the text (the scrolling form never does).
  final bool titled;

  /// Fill the space it is given, with no title and the text scrolling.
  final bool scrollable;

  /// [text] split into trimmed, non-empty paragraphs.
  static List<String> paragraphs(String text) =>
      text.split(RegExp(r'\r?\n')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

  @override
  Widget build(BuildContext context) {
    final parts = paragraphs(text);
    if (parts.isEmpty) return const SizedBox.shrink();
    final p = context.palette;
    final t = Theme.of(context).textTheme;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          SelectableText(parts[i], style: TextStyle(color: p.inkSoft, fontSize: 17, height: 1.5)),
        ],
      ],
    );
    return Container(
      key: const ValueKey('write-up'),
      padding: EdgeInsets.fromLTRB(16, scrollable ? 8 : 14, 16, scrollable ? 8 : 16),
      decoration: BoxDecoration(
        color: p.sunken,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.accent.withValues(alpha: 0.35), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: scrollable ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (!scrollable && titled) ...[
            Row(
              children: [
                Icon(Icons.auto_stories_rounded, size: 20, color: p.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          if (scrollable)
            Expanded(
              child: Scrollbar(child: SingleChildScrollView(child: body)),
            )
          else if (maxBodyHeight != null)
            _ScrollBox(maxHeight: maxBodyHeight!, child: body)
          else
            body,
        ],
      ),
    );
  }
}

/// [child] up to [maxHeight] tall, scrolling inside itself beyond that.
class _ScrollBox extends StatefulWidget {
  const _ScrollBox({required this.maxHeight, required this.child});
  final double maxHeight;
  final Widget child;

  @override
  State<_ScrollBox> createState() => _ScrollBoxState();
}

class _ScrollBoxState extends State<_ScrollBox> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: widget.maxHeight),
    child: Scrollbar(
      controller: _controller,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _controller,
        child: Padding(padding: const EdgeInsets.only(right: 12), child: widget.child),
      ),
    ),
  );
}
