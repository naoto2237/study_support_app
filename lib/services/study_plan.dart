// ======================================================================
// 【しくみ】学習計画（今日のやること・試験までの計画）
//
// 主なクラス: StudyPlan / PlanItem / PlanTest
// 使う画面: lib/screens/plan/（学習計画のタブ・AIと計画を立てる画面）
// ・やること1つ＝ users/{uid}/plan_items/{id}
//     date（"2026-12-10" の形の日にち）・subject（教科）・title（やること）
//     minutes（予定の分）・done（終わったか）・createdAt
// ・次の試験＝ users/{uid}/plan/test
//     name（試験の名前）・date（試験の日）・startDate（計画を始めた日）
// ・AI に計画を作ってもらうときは、決まった形の行（計画|日にち|教科|やること|分）で
//   答えてもらい、parseAiPlan で読みとる
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/services/save_or_queue.dart';

// やること1つ
@immutable
class PlanItem {
  final String id;
  final String date; // "2026-12-10"
  final String subject;
  final String title;
  final int minutes;
  final bool done;

  const PlanItem({
    this.id = '',
    required this.date,
    required this.subject,
    required this.title,
    required this.minutes,
    this.done = false,
  });

  factory PlanItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return PlanItem(
      id: doc.id,
      date: (d['date'] ?? '').toString(),
      subject: (d['subject'] ?? 'その他').toString(),
      title: (d['title'] ?? '').toString(),
      minutes: (d['minutes'] is num) ? (d['minutes'] as num).toInt() : 0,
      done: d['done'] == true,
    );
  }

  Map<String, Object> toMap() => {
    'date': date,
    'subject': subject,
    'title': title,
    'minutes': minutes,
    'done': done,
  };

  @override
  bool operator ==(Object other) =>
      other is PlanItem &&
      other.id == id &&
      other.date == date &&
      other.subject == subject &&
      other.title == title &&
      other.minutes == minutes &&
      other.done == done;

  @override
  int get hashCode => Object.hash(id, date, subject, title, minutes, done);
}

// 次の試験
@immutable
class PlanTest {
  final String name;
  final String date; // 試験の日
  final String startDate; // 計画を始めた日（何％できたかを、この日から数える）

  const PlanTest({
    required this.name,
    required this.date,
    required this.startDate,
  });
}

class StudyPlan {
  StudyPlan._();

  // 1回に足せる・AIが作れる、やることの数と分の上限
  static const int maxMinutes = 600;
  static const int maxTitle = 60;
  static const int maxAiItems = 40;

  static String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  static DocumentReference<Map<String, dynamic>> _me(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid);

  static CollectionReference<Map<String, dynamic>> _items(String uid) =>
      _me(uid).collection('plan_items');

  static DocumentReference<Map<String, dynamic>> _test(String uid) =>
      _me(uid).collection('plan').doc('test');

  // ---------------- 日にち ----------------

  // "2026-12-10" の形（並べたときに、日にちの順になる）
  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static DateTime? parseDay(String key) {
    final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(key.trim());
    if (m == null) return null;
    final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
    final day = DateTime(y, mo, d);
    // 2月30日のような、ない日はだめ
    if (day.year != y || day.month != mo || day.day != d) return null;
    return day;
  }

  static String get todayKey => dayKey(DateTime.now());

  static const _weekdays = ['月', '火', '水', '木', '金', '土', '日'];

  // "12/11（木）"
  static String shortLabel(String key) {
    final d = parseDay(key);
    if (d == null) return key;
    return '${d.month}/${d.day}（${_weekdays[d.weekday - 1]}）';
  }

  // "12月22日（月）"
  static String longLabel(String key) {
    final d = parseDay(key);
    if (d == null) return key;
    return '${d.month}月${d.day}日（${_weekdays[d.weekday - 1]}）';
  }

  // 今日から、その日まで何日か（今日なら 0）
  static int daysUntil(String key, {DateTime? now}) {
    final d = parseDay(key);
    if (d == null) return 0;
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    return d.difference(today).inDays;
  }

  // "1時間40分" "40分"
  static String minutesLabel(int minutes) {
    final h = minutes ~/ 60, m = minutes % 60;
    if (h == 0) return '$m分';
    if (m == 0) return '$h時間';
    return '$h時間$m分';
  }

  // ---------------- 読む ----------------

  // その日から先の、やること（日にちの順）
  static Stream<List<PlanItem>> itemsFrom(String fromKey) {
    final uid = _uid;
    if (uid == null) return Stream.value(const []);
    return _items(uid)
        .where('date', isGreaterThanOrEqualTo: fromKey)
        .orderBy('date')
        .snapshots()
        .map((s) => s.docs.map(PlanItem.fromDoc).toList());
  }

  static Stream<PlanTest?> test() {
    final uid = _uid;
    if (uid == null) return Stream.value(null);
    return _test(uid).snapshots().map((doc) {
      final d = doc.data();
      if (d == null) return null;
      final date = (d['date'] ?? '').toString();
      if (parseDay(date) == null) return null;
      return PlanTest(
        name: (d['name'] ?? '').toString(),
        date: date,
        startDate: (d['startDate'] ?? date).toString(),
      );
    });
  }

  // ---------------- 書く ----------------

  static Future<void> add(PlanItem item) async {
    final uid = _uid;
    if (uid == null) return;
    await saveOrQueue(
      _items(
        uid,
      ).add({...item.toMap(), 'createdAt': FieldValue.serverTimestamp()}),
    );
  }

  static Future<void> update(PlanItem item) async {
    final uid = _uid;
    if (uid == null || item.id.isEmpty) return;
    await saveOrQueue(_items(uid).doc(item.id).update(item.toMap()));
  }

  static Future<void> setDone(PlanItem item, bool done) async {
    final uid = _uid;
    if (uid == null || item.id.isEmpty) return;
    await saveOrQueue(_items(uid).doc(item.id).update({'done': done}));
  }

  static Future<void> delete(PlanItem item) async {
    final uid = _uid;
    if (uid == null || item.id.isEmpty) return;
    await saveOrQueue(_items(uid).doc(item.id).delete());
  }

  static Future<void> setTest(String name, String date, {String? startDate}) {
    final uid = _uid;
    if (uid == null) return Future.value();
    return saveOrQueue(
      _test(uid).set({
        'name': name,
        'date': date,
        'startDate': startDate ?? todayKey,
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
  }

  static Future<void> clearTest() {
    final uid = _uid;
    if (uid == null) return Future.value();
    return saveOrQueue(_test(uid).delete());
  }

  // AI の計画にする：案に入っている日の、まだ終わっていないやることを入れかえる
  // （終わったものは残す。案に入っていない日は、そのまま）
  static Future<void> applyAiPlan(
    List<PlanItem> plan,
    List<PlanItem> current,
  ) async {
    final uid = _uid;
    if (uid == null || plan.isEmpty) return;

    final days = plan.map((p) => p.date).toSet();
    final batch = FirebaseFirestore.instance.batch();
    for (final old in current) {
      if (!old.done && days.contains(old.date) && old.id.isNotEmpty) {
        batch.delete(_items(uid).doc(old.id));
      }
    }
    for (final p in plan) {
      batch.set(_items(uid).doc(), {
        ...p.toMap(),
        'done': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await saveOrQueue(batch.commit());
  }

  // ---------------- AI ----------------

  // AI に送る文（使う人の文のあとに、今の計画と、答え方の決まりをつける）
  static String aiRequest({
    required String userText,
    required PlanTest? test,
    required List<PlanItem> items,
    DateTime? now,
  }) {
    final n = now ?? DateTime.now();
    final today = dayKey(n);
    final b = StringBuffer()
      ..writeln(userText.trim())
      ..writeln()
      ..writeln('---- ここから下は、アプリがつけた情報です ----')
      ..writeln('今日：$today（${_weekdays[n.weekday - 1]}曜日）');

    if (test != null) {
      b.writeln(
        '次の試験：${test.name.isEmpty ? '試験' : test.name}・${test.date}'
        '（あと${daysUntil(test.date, now: n)}日）',
      );
    } else {
      b.writeln('次の試験：決まっていない');
    }

    final undone = items.where((i) => !i.done && i.date.compareTo(today) >= 0);
    if (undone.isEmpty) {
      b.writeln('今の計画：まだない');
    } else {
      b.writeln('今の計画（まだ終わっていないもの）：');
      for (final i in undone.take(30)) {
        b.writeln('${i.date} ${i.subject} ${i.title} ${i.minutes}分');
      }
    }

    b
      ..writeln()
      ..writeln('計画を作ったり変えたりするときは、ふつうの文で短く説明したあと、')
      ..writeln('やることを1つずつ、次の形の行で書いてください（記号の | も書く）。')
      ..writeln('計画|日にち|教科|やること|分')
      ..writeln('例：計画|$today|数学|問題集 p.24〜30|40')
      ..writeln(
        test != null
            ? '・日にちは今日から試験の日（${test.date}）までの日を、$today の形で書く'
            : '・日にちは今日から先の日を、$today の形で書く',
      )
      ..writeln('・教科は ${ProfileOptions.subjects.join('・')} のどれか')
      ..writeln('・1日の合計は、むりのない時間にする')
      ..writeln('計画を変えないときは、この形の行は書かないでください。');
    return b.toString();
  }

  // 計画|日にち|教科|やること|分 の行を、やることに読みかえる
  // 読めない行・今日より前の日・60日より先の日は、とばす
  static List<PlanItem> parseAiPlan(
    String text, {
    DateTime? now,
    String? until,
  }) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final result = <PlanItem>[];
    final line = RegExp(
      r'計画\s*[|｜]\s*([0-9０-９/\-]+)\s*[|｜]\s*([^|｜]+?)\s*[|｜]\s*([^|｜]+?)\s*[|｜]\s*([0-9０-９]+)',
    );

    for (final m in line.allMatches(text)) {
      final rawDate = _halfWidth(m[1]!).replaceAll('/', '-');
      final day = parseDay(rawDate);
      if (day == null) continue;
      final diff = day.difference(today).inDays;
      if (diff < 0 || diff > 60) continue;
      // 試験の日より後の日は、とばす
      if (until != null && dayKey(day).compareTo(until) > 0) continue;

      final subject = ProfileOptions.subjects.contains(m[2]!.trim())
          ? m[2]!.trim()
          : 'その他';
      var title = m[3]!.trim();
      if (title.isEmpty) continue;
      if (title.length > maxTitle) title = title.substring(0, maxTitle);
      final minutes = int.parse(_halfWidth(m[4]!)).clamp(5, maxMinutes);

      result.add(
        PlanItem(
          date: dayKey(day),
          subject: subject,
          title: title,
          minutes: minutes,
        ),
      );
      if (result.length >= maxAiItems) break;
    }
    result.sort((a, b) => a.date.compareTo(b.date));
    return result;
  }

  // 計画の行をのぞいた、説明の文
  static String aiMessageText(String text) {
    final lines = text
        .split('\n')
        .where((l) => !RegExp(r'^\s*[・\-*]?\s*計画\s*[|｜]').hasMatch(l))
        .toList();
    return lines.join('\n').trim();
  }

  static String _halfWidth(String s) => String.fromCharCodes(
    s.runes.map((r) => r >= 0xFF10 && r <= 0xFF19 ? r - 0xFF10 + 0x30 : r),
  );
}
