// ======================================================================
// 【テスト】AIへの質問（送る形・返事の読み方）
// 動かし方: flutter test
// ======================================================================

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_support_app/screens/ai_support/ai_chat_message.dart';
import 'package:study_support_app/services/ai_tutor.dart';

AiChatMessage q(String t) => AiChatMessage(isUser: true, text: t);
AiChatMessage a(String t, {bool error = false}) =>
    AiChatMessage(isUser: false, text: t, isError: error);

void main() {
  group('それまでのやりとり', () {
    test('失敗した質問と、答えのない質問は送らない', () {
      final h = AiTutor.historyJson([
        q('1'),
        a('だめ', error: true),
        q('2'),
        q('3'),
        a('三'),
      ]);
      expect(h, [
        {'role': 'user', 'text': '3'},
        {'role': 'assistant', 'text': '三'},
      ]);
    });

    test('直近20件まで。長すぎるときは古いほうから外す', () {
      final many = [
        for (int i = 0; i < 30; i++) ...[q('q$i'), a('a$i')],
      ];
      final h = AiTutor.historyJson(many);
      expect(h.length, 20);
      expect(h.first['text'], 'q20');
      expect(h.last['text'], 'a29');

      final long = AiTutor.historyJson([
        q('あ' * 20000),
        a('x'),
        q('new'),
        a('y'),
      ]);
      expect(long.first['text'], 'new');
    });
  });

  test('返事の読み方', () {
    expect(AiTutor.readAnswer(200, jsonEncode({'text': ' はい '})), 'はい');

    String error(int status, String body) {
      try {
        AiTutor.readAnswer(status, body);
      } on AiTutorException catch (e) {
        return e.message;
      }
      return '';
    }

    expect(error(429, '{"error":"user_limit"}'), contains('回数をこえました'));
    expect(error(503, '{"error":"busy"}'), contains('混み合って'));
    expect(error(502, '<html>'), contains('つながりませんでした'));
    expect(error(200, '{}'), contains('つながりませんでした'));
  });

  test('画像の種類', () {
    expect(AiTutor.imageTypeOf([0xFF, 0xD8, 0xFF, 0xE0]), 'image/jpeg');
    expect(AiTutor.imageTypeOf(ascii.encode('RIFF0000WEBP')), 'image/webp');
    expect(AiTutor.imageTypeOf(ascii.encode('0000ftypheic')), null);
    expect(AiTutor.imageTypeOf([]), null);
  });
}
