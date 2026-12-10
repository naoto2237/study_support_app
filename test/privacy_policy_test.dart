// ======================================================================
// 【テスト】プライバシーポリシー
// ・アプリの文（lib/data/privacy_policy.dart）と、ウェブの文（hosting/privacy.html）が同じか
// 動かし方: flutter test
// ======================================================================

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_support_app/data/privacy_policy.dart';
import 'package:study_support_app/screens/settings/privacy_policy_screen.dart';

void main() {
  test('アプリとウェブの文が同じ', () {
    final html = File('hosting/privacy.html').readAsStringSync();
    String plain(String s) => s.replaceAll(RegExp(r'\s'), '');

    final web = html
        .substring(html.indexOf('</h1>'), html.indexOf('</main>'))
        // ウェブだけにあるもの（表の見出し・外部サービスへのリンク）
        .replaceAll(RegExp(r'<th>.*?</th>'), '')
        .replaceAll(RegExp(r'<br><a [^>]*>[^<]*</a>'), '')
        .replaceAll(RegExp(r'（<a [^>]*>説明</a>）'), '')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&amp;', '&');

    final app = [
      for (final item in privacyPolicy) ...[item.text, ...item.cells],
    ].join();

    expect(plain(app), plain(web));
  });

  testWidgets('画面に文が出る（せまい画面・大きい文字でも、はみ出さない）', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: const PrivacyPolicyScreen(),
      ),
    );

    expect(find.text('1. 集める情報'), findsOneWidget);
    expect(find.textContaining('studylinkapp.support'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
