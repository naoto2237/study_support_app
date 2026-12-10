// ======================================================================
// 【しくみ】圏外でも、保存で止まらないようにする
//
// 主な関数: saveOrQueue / serverOnly
// ・Firestore への書きこみは、つながるまで「終わった」にならない。
//   でもスマホの中には残り、つながったときに自動で送られるので、少し待ったら先へ進む
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

const _wait = Duration(seconds: 6);

// 先へ進んだあとで、保存が断られた回数（アプリの画面で、1回知らせる）
final ValueNotifier<int> saveFailedLater = ValueNotifier<int>(0);

// 書きこみが終わるのを待つ。時間がかかるときは、あとで送られるので先へ進む
// （断られたなど、待っているあいだの失敗は、そのまま例外になる）
Future<void> saveOrQueue(Future<Object?> write, {Duration wait = _wait}) async {
  var left = false;

  final guarded = write.then<void>(
    (_) {},
    onError: (Object e, StackTrace s) {
      if (!left) Error.throwWithStackTrace(e, s);
      debugPrint('あとで送った書きこみに失敗しました: $e');
      saveFailedLater.value++;
    },
  );

  await guarded.timeout(wait, onTimeout: () => left = true);
}

// スマホに残っている古い値ではなく、サーバーの今の値を読む（圏外のときは例外）
Future<T> serverOnly<T>(Future<T> Function(GetOptions options) read) {
  return read(
    const GetOptions(source: Source.server),
  ).timeout(const Duration(seconds: 15));
}
