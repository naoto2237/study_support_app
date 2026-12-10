// ======================================================================
// 【画面】プライバシーポリシー
//
// 主なクラス: PrivacyPolicyScreen
// 開き方: 設定（settings_screen.dart）→ プライバシーポリシー
// ・文は lib/data/privacy_policy.dart にある（通信がなくても読める）
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/data/privacy_policy.dart';
import 'package:study_support_app/theme/app_palette.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: p.card,
      appBar: AppBar(
        // 戻る矢印のすぐ右に画面の名前を出す（ほかの画面と同じ位置）
        titleSpacing: 0,
        title: Text(
          'プライバシーポリシー',
          style: TextStyle(
            color: p.text,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: p.card,
        iconTheme: IconThemeData(color: p.text),
      ),
      // 連絡先のメールなどを、指でなぞってコピーできる
      body: SelectionArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            17,
            4,
            17,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _children(p),
          ),
        ),
      ),
    );
  }

  List<Widget> _children(AppPalette p) {
    final widgets = <Widget>[];
    var rows = <PolicyItem>[];

    // たまった表の行を、1枚のカードにまとめる
    void addCard() {
      if (rows.isEmpty) return;
      widgets.add(_card(p, rows));
      rows = [];
    }

    for (final item in privacyPolicy) {
      if (item.kind == PolicyKind.row) {
        rows.add(item);
        continue;
      }
      addCard();
      widgets.add(switch (item.kind) {
        PolicyKind.heading => _text(
          p,
          item.text,
          size: 18,
          bold: true,
          top: 28,
        ),
        PolicyKind.subheading => _text(
          p,
          item.text,
          size: 15,
          bold: true,
          top: 14,
        ),
        PolicyKind.bullet => _bullet(p, item.text),
        _ => _text(p, item.text),
      });
    }
    addCard();
    return widgets;
  }

  Widget _text(
    AppPalette p,
    String text, {
    double size = 14,
    bool bold = false,
    double top = 0,
  }) {
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          color: p.text,
          fontSize: size,
          height: bold ? 1.4 : 1.7,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }

  Widget _bullet(AppPalette p, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('・', style: TextStyle(color: p.text, fontSize: 14, height: 1.7)),
        Expanded(child: _text(p, text)),
      ],
    );
  }

  Widget _card(AppPalette p, List<PolicyItem> rows) {
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 12),
      decoration: BoxDecoration(
        color: p.field,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: p.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rows[i].text,
                    style: TextStyle(
                      color: p.text,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  for (final (n, cell) in rows[i].cells.indexed)
                    Text(
                      rows[i].cells.length == 2
                          ? '${n == 0 ? '使いみち' : '送る情報'}：$cell'
                          : cell,
                      style: TextStyle(
                        color: p.secondary,
                        fontSize: 13.5,
                        height: 1.6,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
