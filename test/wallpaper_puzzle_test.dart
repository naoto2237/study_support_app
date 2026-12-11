import 'package:flutter_test/flutter_test.dart';
import 'package:study_support_app/screens/home/wallpaper_puzzle.dart';

void main() {
  test('達成率に合わせてピースがはまり、達成すると全部そろう', () {
    expect(WallpaperPuzzle.placedCount(0), 0);
    expect(WallpaperPuzzle.placedCount(0.6), 16); // 7×4＝28 ピースの6割
    expect(WallpaperPuzzle.placedCount(0.999), WallpaperPuzzle.pieceCount - 1);
    expect(WallpaperPuzzle.placedCount(1.5), WallpaperPuzzle.pieceCount);
  });

  test('外れる順番は、同じ日なら同じで、全部のピースが1回ずつ入る', () {
    final a = WallpaperPuzzle.orderOf(DateTime(2026, 12, 8, 9));
    final b = WallpaperPuzzle.orderOf(DateTime(2026, 12, 8, 21));
    expect(a, b);
    expect(a.toSet().length, WallpaperPuzzle.pieceCount);
    expect(a, isNot(WallpaperPuzzle.orderOf(DateTime(2026, 12, 9))));
  });
}
