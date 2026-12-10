// ======================================================================
// 【画面】相手側が見るプロフィール画面
//
// 主なクラス: UserProfileScreen
// 開き方: ユーザー検索・Q&A・ルーム・チャットなどで、人をタップ（openUserProfile）
// ・中身はマイページ画面（mypage_screen.dart）を相手の ID で表示しているだけ
// ・旧ファイル名: profile_screen.dart
// ======================================================================

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:study_support_app/screens/mypage/mypage_screen.dart';

// 人を押したときに、その人のページを開く（自分や、だれか分からないときは開かない）
void openUserProfile(BuildContext context, String userId) {
  if (userId.isEmpty || userId == FirebaseAuth.instance.currentUser?.uid) {
    return;
  }

  FocusScope.of(context).unfocus();
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => UserProfileScreen(userId: userId)),
  );
}

class UserProfileScreen extends StatelessWidget {
  final String userId;

  const UserProfileScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return MypageScreen(targetUserId: userId);
  }
}
