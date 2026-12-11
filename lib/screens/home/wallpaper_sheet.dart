// ======================================================================
// 【部品】ホームの壁紙をえらぶ（下から出る画面）
//
// 主な関数: showWallpaperSheet
// 開き方: ホーム画面の上の、壁紙のマーク
// ======================================================================

import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:image_picker/image_picker.dart';
import 'package:study_support_app/services/home_wallpaper.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/error_dialog.dart';

Future<void> showWallpaperSheet(BuildContext context) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return;

  final hasPhoto = HomeWallpaper.path.value != null;

  final picked = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: HomeTone.bg(context),
    isScrollControlled: true,
    // 上の角は16（テーマ）。上に、つまむ所を出す
    showDragHandle: true,
    builder: (sheetContext) {
      final p = sheetContext.pal;

      Widget row(String value, IconData icon, String title, String note) {
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 17),
          leading: AppIcon(icon, color: AppColors.primary),
          title: Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: p.text,
            ),
          ),
          subtitle: Text(
            note,
            style: TextStyle(fontSize: 14, color: p.secondary),
          ),
          onTap: () => Navigator.pop(sheetContext, value),
        );
      }

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(17, 0, 17, 8),
                child: Text(
                  'ホームの壁紙',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: p.text,
                  ),
                ),
              ),
              row(
                'photo',
                AppIcons.image,
                hasPhoto ? '別の写真に変える' : '写真をえらぶ',
                '勉強した分だけ、白黒の写真に色がついていきます。ほかの人には見えません',
              ),
              if (hasPhoto)
                row(
                  'city',
                  AppIcons.buildings,
                  '街の灯りにもどす',
                  '勉強するほど、街に灯りがともります',
                ),
            ],
          ),
        ),
      );
    },
  );

  if (picked == 'city') {
    await HomeWallpaper.clear(uid);
    return;
  }
  if (picked != 'photo') return;

  try {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1800,
      maxHeight: 1800,
      imageQuality: 85,
    );
    if (photo == null) return;

    await HomeWallpaper.set(uid, File(photo.path));
  } catch (e) {
    debugPrint('壁紙を設定できませんでした: $e');
    if (context.mounted) {
      await showErrorDialog(context, '壁紙を設定できませんでした。もう一度ためしてください。');
    }
  }
}
