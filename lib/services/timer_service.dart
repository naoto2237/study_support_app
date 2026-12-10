// ======================================================================
// 学習タイマーの通知（フォアグラウンドサービス）
//
// 主なクラス: StudyTimerTaskHandler
// ・アプリを閉じても通知にタイマーを表示し続ける
// ・ホーム画面（home_screen.dart）と経過時間や「停止」をやり取りする
// ======================================================================

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_support_app/services/saved_timer.dart';
import 'package:study_support_app/services/timer_alert.dart';

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(StudyTimerTaskHandler());
}

class StudyTimerTaskHandler extends TaskHandler {
  // HomeScreenと同じ開始時刻
  int? _startTimeMilliseconds;

  // 開始時点までの累計時間
  int _baseMilliseconds = 0;

  // 最後に通知に出した秒（同じ秒のあいだは書き換えない）
  int? _lastShownSecond;

  // 減るタイマーの設定時間（増えるタイマーのときは null）
  int? _countdownTargetMilliseconds;

  // 計測が終わったか（「停止」が押された・減るタイマーが0になった・12時間たった）
  bool _ended = false;

  // 動いている時刻を、最後にスマホに覚えた時刻
  int _lastAliveSaved = 0;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    // ふつうに始めたときは、HomeScreenから開始時刻を受け取る（onReceiveData）
    if (starter != TaskStarter.system) return;

    // Android に止められて、自動で動きなおしたとき：
    // 計測中なら保存してある開始時刻から続け、もう止めてあるなら通知を消す
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();

    final startTime = prefs.getInt('studyTimerStartTime');
    final isRunning = prefs.getBool('studyTimerRunning') ?? false;

    final stoppedAt = prefs.getInt(SavedTimer.stoppedAt);
    final isStopped =
        startTime != null && stoppedAt != null && stoppedAt >= startTime;

    if (!isRunning || startTime == null || isStopped) {
      await FlutterForegroundTask.stopService();
      return;
    }

    // 先に HomeScreen から届いていたら、そちらを使う
    if (_startTimeMilliseconds != null) return;

    _baseMilliseconds = prefs.getInt('studyTimerBaseMilliseconds') ?? 0;
    _countdownTargetMilliseconds = prefs.getInt('studyTimerCountdownTarget');
    _startTimeMilliseconds = startTime;
    _updateTime();
  }

  @override
  void onReceiveData(Object data) {
    if (data is! Map) return;

    // HomeScreenから開始時刻を受け取る
    final startTime = data['startTimeMilliseconds'];

    if (startTime is int) {
      _startTimeMilliseconds = startTime;
    }

    // HomeScreenから開始前までの累計時間を受け取る
    final baseTime = data['baseMilliseconds'];

    if (baseTime is int) {
      _baseMilliseconds = baseTime;
    }

    // 減るタイマーの設定時間（増えるタイマーのときは null）
    final target = data['countdownTargetMilliseconds'];
    _countdownTargetMilliseconds = target is int ? target : null;
    _ended = false;
    _lastAliveSaved = 0;

    _lastShownSecond = null;
    _updateTime();
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    _updateTime();
  }

  void _updateTime() {
    if (_startTimeMilliseconds == null) return;

    // 終わったあとは、何もしない
    if (_ended) return;

    final now = DateTime.now().millisecondsSinceEpoch;

    // HomeScreenと同じ計算
    final elapsedMilliseconds = now - _startTimeMilliseconds!;

    final totalMilliseconds = _baseMilliseconds + elapsedMilliseconds;

    final target = _countdownTargetMilliseconds;

    _saveAlive(now);

    // ----------------------------------------------------------
    // 減るタイマーが0になった
    // ----------------------------------------------------------
    if (target != null && totalMilliseconds >= target) {
      // 音と振動で知らせて、ホームに止めて記録してもらう
      TimerAlert.show();
      _end(_startTimeMilliseconds! + target - _baseMilliseconds, {
        'totalMilliseconds': target,
        'countdownFinished': true,
      });
      return;
    }

    // ----------------------------------------------------------
    // 止め忘れ（12時間たった）
    // ----------------------------------------------------------
    if (elapsedMilliseconds >= SavedTimer.maxSession.inMilliseconds) {
      _end(_startTimeMilliseconds! + SavedTimer.maxSession.inMilliseconds, {
        'stopTimer': true,
      });
      return;
    }

    // 通知に出す秒（増える：たまった時間・切り捨て／減る：残り時間・切り上げ）
    // ホームの表示と同じ計算なので、同じ瞬間に秒が変わる
    final shownSeconds = target == null
        ? totalMilliseconds ~/ 1000
        : (target - totalMilliseconds + 999) ~/ 1000;

    // 秒の数字が変わったときだけ通知を書き換える。
    // 書き換えが多すぎると Android が間引いて、通知の表示が遅れるため。
    if (shownSeconds == _lastShownSecond) return;
    _lastShownSecond = shownSeconds;

    // 通知を更新
    _updateNotification(shownSeconds, isCountdown: target != null);

    // HomeScreenへ同じ時間を送る
    FlutterForegroundTask.sendDataToMain({
      'totalMilliseconds': totalMilliseconds,
    });
  }

  // 動いている時刻を、1分ごとに覚える
  // （電池切れなどで急に終わったとき、そこまでの時間を記録するため）
  Future<void> _saveAlive(int now) async {
    if (now - _lastAliveSaved < 60000) return;
    _lastAliveSaved = now;

    final prefs = await SharedPreferences.getInstance();
    if (_ended) return;
    await prefs.setInt(SavedTimer.lastAlive, now);
  }

  // 計測を終える
  // アプリが動いていれば、ホームが止めて記録する。閉じているときは受け取る相手が
  // いないので、止まった時刻を覚えて自分で止まり、次に開いたときに記録してもらう
  Future<void> _end(int endTime, Map<String, Object> message) async {
    if (_ended) return;
    _ended = true;

    FlutterForegroundTask.updateService(
      notificationTitle: '学習タイマー',
      notificationText: '終了',
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(SavedTimer.stoppedAt, endTime);

    FlutterForegroundTask.sendDataToMain(message);

    await Future<void>.delayed(const Duration(seconds: 2));

    // 待つあいだに、次の計測が始まっていたら、止めない
    if (_ended) await FlutterForegroundTask.stopService();
  }

  void _updateNotification(int totalSeconds, {required bool isCountdown}) {
    final hours = (totalSeconds ~/ 3600).toString().padLeft(2, '0');

    final minutes = (totalSeconds ~/ 60 % 60).toString().padLeft(2, '0');

    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');

    FlutterForegroundTask.updateService(
      notificationTitle: '学習中',
      notificationText: isCountdown
          ? '残り $hours:$minutes:$seconds'
          : '$hours:$minutes:$seconds',
    );
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    FlutterForegroundTask.sendDataToMain({'timerDestroyed': true});
  }

  // 通知の「停止」ボタンが押されたとき
  @override
  void onNotificationButtonPressed(String id) {
    if (id == 'stop') {
      _end(DateTime.now().millisecondsSinceEpoch, {'stopTimer': true});
    }
  }

  @override
  void onNotificationPressed() {}

  @override
  void onNotificationDismissed() {}
}
