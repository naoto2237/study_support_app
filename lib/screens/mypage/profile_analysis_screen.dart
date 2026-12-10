// ======================================================================
// 【画面】プロフィール分析
//
// 主なクラス: ProfileAnalysisScreen
// 開き方: マイページの「プロフィール分析」
// ・プロフィールを見た人の数（合計・今週・今月）
// ・応援された数（合計・今週・今月）
// ・友達の数
// ・記録のしくみは profile_activity.dart
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:study_support_app/screens/mypage/profile_activity.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';

class ProfileAnalysisScreen extends StatelessWidget {
  final String userId;

  const ProfileAnalysisScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pal.card,

      appBar: AppBar(
        // 戻る矢印のすぐ右に画面の名前を出す（ほかの画面と同じ位置）
        titleSpacing: 0,
        backgroundColor: context.pal.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,

        leading: IconButton(
          icon: AppIcon(AppIcons.arrowLeft, color: context.pal.text),
          onPressed: () {
            Navigator.pop(context);
          },
        ),

        title: Text(
          'プロフィール分析',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: context.pal.text,
          ),
        ),
      ),

      body: ListView(
        padding: EdgeInsets.fromLTRB(17, 4, 17, 32),
        children: [
          // ------------------------------------------
          // プロフィールを見た人
          // ------------------------------------------
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: ProfileActivity.viewsOf(userId).snapshots(),
            builder: (context, snapshot) {
              final docs = snapshot.data?.docs ?? [];

              final now = DateTime.now();
              final weekStart = ProfileActivity.weekStartOf(now);
              final monthStart = ProfileActivity.monthStartOf(now);

              int week = 0;
              int month = 0;

              for (final doc in docs) {
                final time = doc.data()['lastViewedAt'];

                // 書きこんだ直後で、まだ時刻が入っていないときは「今」とみなす
                final viewedAt = time is Timestamp ? time.toDate() : now;

                if (!viewedAt.isBefore(weekStart)) week++;
                if (!viewedAt.isBefore(monthStart)) month++;
              }

              return _StatCard(
                icon: AppIcons.eye,
                title: 'プロフィールを見た人',
                blue: true,
                total: docs.length,
                week: week,
                month: month,
                unit: '人',
                note: '同じ人が何度見ても、1人と数えます',
                isLoading: !snapshot.hasData && !snapshot.hasError,
                hasError: snapshot.hasError,
              );
            },
          ),

          SizedBox(height: 14),

          // ------------------------------------------
          // 応援された数
          // ------------------------------------------
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: ProfileActivity.cheersOf(userId).snapshots(),
            builder: (context, snapshot) {
              final docs = snapshot.data?.docs ?? [];

              final now = DateTime.now();
              final weekStart = ProfileActivity.dateIdOf(
                ProfileActivity.weekStartOf(now),
              );
              final monthStart = ProfileActivity.dateIdOf(
                ProfileActivity.monthStartOf(now),
              );

              int week = 0;
              int month = 0;

              // date は "2026-11-16" の形なので、文字のままくらべられる
              for (final doc in docs) {
                final date = (doc.data()['date'] ?? '').toString();

                if (date.compareTo(weekStart) >= 0) week++;
                if (date.compareTo(monthStart) >= 0) month++;
              }

              return _StatCard(
                icon: AppIcons.heart,
                title: '応援された数',
                iconColor: AppColors.red,
                total: docs.length,
                week: week,
                month: month,
                unit: '回',
                note: '応援は、1人につき1日1回までです',
                isLoading: !snapshot.hasData && !snapshot.hasError,
                hasError: snapshot.hasError,
              );
            },
          ),

          SizedBox(height: 14),

          // ------------------------------------------
          // 友達
          // ------------------------------------------
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .doc(userId)
                .collection('friends')
                .snapshots(),
            builder: (context, snapshot) {
              return _StatCard(
                icon: AppIcons.users,
                title: '友達',
                iconColor: AppColors.green,
                total: snapshot.data?.docs.length ?? 0,
                unit: '人',
                isLoading: !snapshot.hasData && !snapshot.hasError,
                hasError: snapshot.hasError,
              );
            },
          ),
        ],
      ),
    );
  }
}

// ======================================================
// 数を出すカード
// 上に見出し、まん中に合計、下に今週・今月（あるときだけ）
// ======================================================

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final int total;
  final int? week;
  final int? month;
  final String unit;
  final String? note;
  final bool isLoading;
  final bool hasError;

  // 見出しのアイコンの色（ふだんは青。数字の色は変えない）
  final Color? iconColor;

  // 青いカードにするか（いちばん上の1枚だけ）
  final bool blue;

  const _StatCard({
    required this.icon,
    required this.title,
    required this.total,
    required this.unit,
    this.week,
    this.month,
    this.note,
    this.isLoading = false,
    this.hasError = false,
    this.iconColor,
    this.blue = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final text = blue ? Colors.white : p.text;
    final sub = blue ? Colors.white : p.secondary;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        color: blue ? AppColors.primary : p.field,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 見出し
          Row(
            children: [
              SizedBox(
                width: 26,
                child: AppIcon(
                  icon,
                  size: 22,
                  color: iconColor ?? AppColors.primary,
                ),
              ),
              SizedBox(width: 10),
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: text,
                ),
              ),
            ],
          ),

          SizedBox(height: 14),

          if (hasError)
            Text('読み込めませんでした', style: TextStyle(fontSize: 14, color: sub))
          else ...[
            // 合計
            _Number(
              value: isLoading ? '-' : '$total',
              unit: unit,
              size: 40,
              color: text,
              unitColor: sub,
            ),

            // 今週・今月
            if (week != null && month != null) ...[
              SizedBox(height: 12),
              Container(
                padding: EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: blue ? AppColors.primaryDeep : p.card,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _PeriodItem(
                        label: '今週',
                        color: blue ? Colors.white : AppColors.primary,
                        subColor: sub,
                        value: isLoading ? '-' : '$week',
                        unit: unit,
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 28,
                      color: blue ? Colors.white24 : p.divider,
                    ),
                    Expanded(
                      child: _PeriodItem(
                        label: '今月',
                        color: blue ? Colors.white : AppColors.primary,
                        subColor: sub,
                        value: isLoading ? '-' : '$month',
                        unit: unit,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],

          if (note != null) ...[
            SizedBox(height: 10),
            Text(
              note!,
              style: TextStyle(
                fontSize: 12,
                color: blue ? Colors.white : p.secondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PeriodItem extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Color? color;
  final Color subColor;

  const _PeriodItem({
    required this.subColor,
    required this.label,
    required this.value,
    required this.unit,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 12.5, color: subColor)),
        const SizedBox(height: 2),
        _Number(
          value: value,
          unit: unit,
          size: 19,
          color: color ?? AppColors.primary,
          unitColor: subColor,
        ),
      ],
    );
  }
}

// 数字と単位（「12人」）
class _Number extends StatelessWidget {
  final String value;
  final String unit;
  final double size;
  final Color color;
  final Color unitColor;

  const _Number({
    required this.value,
    required this.unit,
    required this.size,
    required this.color,
    required this.unitColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: size,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
        const SizedBox(width: 2),
        Text(
          unit,
          style: TextStyle(
            fontSize: size * 0.42,
            fontWeight: FontWeight.bold,
            color: unitColor,
          ),
        ),
      ],
    );
  }
}
