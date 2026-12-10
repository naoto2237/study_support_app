// 計測の終わりの決め方（SavedTimer）と、圏外での保存（saveOrQueue）のテスト

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_support_app/services/save_or_queue.dart';
import 'package:study_support_app/services/saved_timer.dart';

void main() {
  const minute = 60 * 1000;
  const start = 1000 * minute;
  final limit = start + SavedTimer.maxSession.inMilliseconds;

  group('計測の終わり（SavedTimer.endOf）', () {
    int? end({
      int now = start + 30 * minute,
      bool running = true,
      int? stopped,
      int? alive,
    }) => SavedTimer.endOf(
      start: start,
      now: now,
      serviceRunning: running,
      stoppedAt: stopped,
      lastAlive: alive,
    );

    test('動いていれば、続ける', () {
      expect(end(alive: start + minute), isNull);
    });

    test('通知の「停止」で止まった時刻まで', () {
      expect(end(stopped: start + 5 * minute), start + 5 * minute);
    });

    test('電池切れなどでは、最後に動いていた時刻まで', () {
      expect(
        end(running: false, alive: start + 7 * minute),
        start + 7 * minute,
      );
    });

    test('前の計測の時刻は、使わない', () {
      expect(end(running: false, stopped: start - 1, alive: start - 1), isNull);
    });

    test('止め忘れは、12時間まで', () {
      expect(end(now: start + 3000 * minute), limit);
    });
  });

  group('圏外での保存（saveOrQueue）', () {
    const wait = Duration(milliseconds: 20);

    test('終わらなくても、先へ進む。あとの失敗でも止まらない', () async {
      final write = Completer<void>();
      await saveOrQueue(write.future, wait: wait);
      write.completeError('失敗');
      await Future<void>.delayed(wait);
    });

    test('待っているあいだの失敗は、例外になる', () async {
      await expectLater(
        saveOrQueue(Future<void>.error('失敗'), wait: wait),
        throwsA('失敗'),
      );
    });
  });
}
