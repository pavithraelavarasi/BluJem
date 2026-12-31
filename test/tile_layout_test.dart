import 'package:blujem/ui/widgets/tile_row.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a short answer stays on one line at a comfortable size', () {
    final layout = TileLayout.of([5, 5], 400, maxSize: 44);
    expect(layout.positions.map((p) => p.dy).toSet(), {0});
    expect(layout.size, greaterThanOrEqualTo(TileLayout.minSize));
  });

  test('a long answer wraps between whole groups rather than shrinking', () {
    final layout = TileLayout.of([5, 7], 370, maxSize: 44); // PLANT MANAGER
    final lines = layout.positions.map((p) => p.dy).toList();
    expect(lines.toSet().length, 2);
    expect(lines.sublist(0, 5).toSet().length, 1, reason: 'PLANT together');
    expect(lines.sublist(5).toSet().length, 1, reason: 'MANAGER together');
    expect(layout.size, greaterThanOrEqualTo(TileLayout.minSize));
  });

  test('the nearest square is found from a point', () {
    final layout = TileLayout.of([4], 300, maxSize: 50);
    final third = layout.positions[2];
    expect(layout.nearest(third.translate(layout.size / 2, layout.size / 2)), 2);
  });

  test('quotes get their own room: inside a word and at both ends of the row', () {
    final pad = markPad('"OAR"DEAL', [7]);
    final layout = TileLayout.of([7], 400, maxSize: 44, pad: pad);
    final size = layout.size;
    // Room for the opening quote before the first square.
    expect(layout.positions.first.dx, greaterThanOrEqualTo(size * 0.4));
    // A wider gap between R and D than between O and A.
    final inner = layout.positions[3].dx - layout.positions[2].dx;
    final plain = layout.positions[2].dx - layout.positions[1].dx;
    expect(inner, greaterThan(plain + size * 0.3));
    // And the last square leaves the row's right edge clear.
    expect(layout.positions.last.dx + size, lessThanOrEqualTo(400));
  });
}
