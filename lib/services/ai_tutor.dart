// ======================================================================
// 【しくみ】AIの先生に質問する
//
// 主な関数: AiTutor.ask
// 使う画面: ai_screen.dart（AIサポート）／ai_history_chat_screen.dart（履歴の続き）
// ・Cloudflare の中継（cloudflare/ai-worker）を通して Gemma 4 を呼ぶ
//   → AIは Cloudflare の中で動く。アプリの中に、AIのキーは入らない
//   → AIへの「こう答えてね」という指示も、中継の中にある（src/prompt.js）
// ・画像をえらんでいるときは、画像もいっしょに送る
// ・その会話のそれまでのやりとり（直近20件まで）も送る → 「さっきの続き」が通じる
// ・うまくいかなかったときは、画面に出す日本語の文を返す（英語のエラーは出さない）
// ======================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:study_support_app/screens/ai_support/ai_chat_message.dart';

class AiTutor {
  AiTutor._();

  static const String _workerUrl =
      'https://study-link-ai.naototomita930.workers.dev/';

  // 質問して、AIの答えを返す
  // うまくいかなかったときは AiTutorException を投げる（message に画面に出す文が入る）
  // history：この会話の、それまでのやりとり（古い順）。「さっきの続き」が通じるように送る
  static Future<String> ask(
    String question, {
    File? image,
    List<AiChatMessage> history = const [],
  }) async {
    try {
      final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (idToken == null) throw const AiTutorException('ログインしてください。');

      final appCheckToken = await _appCheckToken();

      final response = await http
          .post(
            Uri.parse(_workerUrl),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
              'X-Firebase-AppCheck': ?appCheckToken,
            },
            body: jsonEncode({
              'question': question,
              if (image != null) 'image': _imageJson(await image.readAsBytes()),
              'history': historyJson(history),
            }),
          )
          .timeout(const Duration(seconds: 120));

      return readAnswer(response.statusCode, utf8.decode(response.bodyBytes));
    } on AiTutorException {
      rethrow;
    } on TimeoutException {
      throw const AiTutorException('AIの返事に時間がかかっています。\n少し時間をおいて、もう一度お試しください。');
    } catch (e, stackTrace) {
      debugPrint('AIへの質問に失敗しました: $e');
      debugPrint(stackTrace.toString());
      throw const AiTutorException('AIにつながりませんでした。\n通信の状態を確かめて、もう一度お試しください。');
    }
  }

  // 本物のこのアプリだという証明。取れなくても、ここでは止めない（中継が決める）
  static Future<String?> _appCheckToken() async {
    if (kIsWeb) return null;
    try {
      return await FirebaseAppCheck.instance.getToken().timeout(
        const Duration(seconds: 10),
      );
    } catch (e) {
      debugPrint('App Check の証明を取れませんでした: $e');
      return null;
    }
  }

  // 中継の返事を読む。答えならその文、だめなら AiTutorException
  @visibleForTesting
  static String readAnswer(int statusCode, String body) {
    Object? data;
    try {
      data = jsonDecode(body);
    } catch (_) {
      // 中継そのものが動いていないときなどは、JSON ではない
    }

    final map = data is Map ? data : const {};
    final text = map['text'];
    if (statusCode == 200 && text is String && text.trim().isNotEmpty) {
      return text.trim();
    }

    debugPrint('AIの中継のエラー: $statusCode ${map['error']}');
    throw AiTutorException(switch (map['error']) {
      'user_limit' => '今日はAIを使える回数をこえました。\n明日、またお試しください。',
      'total_limit' => '今日はAIの利用がいっぱいになりました。\n次の朝9時をすぎてから、またお試しください。',
      'busy' => '現在AIが混み合っています。\n少し時間をおいてもう一度お試しください。',
      'too_long' => '文が長すぎて送れませんでした。\n短くして、もう一度お試しください。',
      'bad_image' => 'この画像は送れませんでした。\nほかの画像でお試しください。',
      'image_too_large' => '画像が大きすぎて送れませんでした。\nほかの画像でお試しください。',
      'no_answer' => 'うまく答えられませんでした。\n質問のしかたを少し変えて、もう一度お試しください。',
      'unauthorized' => 'ログインを確かめられませんでした。\nアプリを開きなおして、もう一度お試しください。',
      _ => 'AIにつながりませんでした。\n時間をおいてから、もう一度お試しください。',
    });
  }

  // 送るのは、直近のやりとりだけ（長くなりすぎて、AIの使える量を使いすぎないように）
  static const int _maxHistory = 20;
  static const int _maxHistoryLength = 20000;

  // それまでのやりとりを、AI に送る形にする（質問と答えの組だけ）
  // ・失敗の知らせ（isError）は、AIの答えではないので送らない
  // ・答えが返ってこなかった質問も送らない（質問と答えが、交互にそろうように）
  // ・古い組から外して、件数と文字数の上限に収める
  @visibleForTesting
  static List<Map<String, String>> historyJson(List<AiChatMessage> history) {
    final result = <Map<String, String>>[];
    var length = 0;

    for (int i = history.length - 1; i > 0; i--) {
      final answer = history[i];
      final question = history[i - 1];
      if (answer.isUser || answer.isError || !question.isUser) continue;

      final q = question.text.trim();
      final a = answer.text.trim();
      if (q.isEmpty || a.isEmpty) continue;

      length += q.length + a.length;
      if (result.length >= _maxHistory || length > _maxHistoryLength) break;

      result.insertAll(0, [
        {'role': 'user', 'text': q},
        {'role': 'assistant', 'text': a},
      ]);
    }

    return result;
  }

  static Map<String, String> _imageJson(Uint8List bytes) {
    final type = imageTypeOf(bytes);
    if (type == null) {
      throw const AiTutorException('この形式の画像は送れません。\nほかの画像でお試しください。');
    }
    return {'mediaType': type, 'data': base64Encode(bytes)};
  }

  // 画像の種類（名前ではなく、中身のはじめの部分で見分ける）。送れない種類は null
  @visibleForTesting
  static String? imageTypeOf(List<int> b) {
    bool has(int start, List<int> sign) =>
        b.length >= start + sign.length &&
        listEquals(b.sublist(start, start + sign.length), sign);

    if (has(0, [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
    if (has(0, [0x89, 0x50, 0x4E, 0x47])) return 'image/png';
    if (has(0, ascii.encode('GIF8'))) return 'image/gif';
    if (has(0, ascii.encode('RIFF')) && has(8, ascii.encode('WEBP'))) {
      return 'image/webp';
    }
    return null;
  }
}

// AIに質問できなかったとき。message は、そのまま画面に出せる日本語の文
class AiTutorException implements Exception {
  final String message;

  const AiTutorException(this.message);

  @override
  String toString() => message;
}
