// ======================================================================
// 【画面】プライバシーポリシー
//
// 主なクラス: PrivacyPolicyScreen
// 開き方: 設定（settings_screen.dart）→ プライバシーポリシー
// ・文は lib/data/privacy_policy.dart にある（通信がなくても読める）
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/data/privacy_policy.dart';
import 'package:study_support_app/theme/app_palette.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: HomeTone.bg(context),
      appBar: AppBar(
        titleSpacing: 0,
        title: Text(
          'プライバシーポリシー',
          // 字を大きくする設定でも、右のアイコンにぶつからないよう 1.3倍まで
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.3),
          style: TextStyle(
            color: p.text,
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: HomeTone.bg(context),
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
            children: _children(context, p),
          ),
        ),
      ),
    );
  }

  List<Widget> _children(BuildContext context, AppPalette p) {
    final widgets = <Widget>[];
    var rows = <PolicyItem>[];

    // たまった表の行を、1枚のカードにまとめる
    void addCard() {
      if (rows.isEmpty) return;
      widgets.add(_card(context, p, rows));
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
          size: 16,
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

  // 表の行（灰色の箱には入れず、細い線で区切って並べる）
  Widget _card(BuildContext context, AppPalette p, List<PolicyItem> rows) {
    final line = Divider(
      height: 1,
      thickness: 0.5,
      color: HomeTone.line(context),
    );

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          line,
          for (int i = 0; i < rows.length; i++) ...[
            if (i > 0) line,
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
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
                        fontSize: 13,
                        height: 1.6,
                      ),
                    ),
                ],
              ),
            ),
          ],
          line,
        ],
      ),
    );
  }
}
