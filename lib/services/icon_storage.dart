// ======================================================================
// 【しくみ】プロフィールのアイコン画像を ImageKit に置く・消す
//
// 主な関数: IconStorage.upload / IconStorage.deleteOld
// 使う画面: profile_edit_screen.dart（アイコンの変更）／account_deleter.dart（アカウントを消すとき）
// ・Cloudflare Worker（cloudflare/imagekit-worker.js）に、ログインの証明（IDトークン）を送る
//   → Worker は、ログインしている本人のファイル名（uid_….png）にだけ、アップロードしてよい合図を出す
// ・アイコンを変えたら、前のアイコンは消す（ImageKit に古い画像がたまらないように）
// ======================================================================

import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class IconStorage {
  IconStorage._();

  static const _workerUrl =
      "https://study-support-imagekit.naototomita930.workers.dev/";
  static const _uploadUrl = "https://upload.imagekit.io/api/v2/files/upload";
  static const _folder = "profile_icons";

  // ログインの証明をつけたヘッダー
  static Future<Map<String, String>> _headers(User user) async {
    final idToken = await user.getIdToken();
    return {
      "Content-Type": "application/json",
      "Authorization": "Bearer $idToken",
    };
  }

  // 画像を上げて、その URL を返す（うまくいかないときは throw）
  static Future<String> upload(File imageFile) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception("ユーザーがログインしていません");
    }

    // 毎回ちがうファイル名にする（Worker は「uid_数字.png」だけ許す）
    final fileName = "${user.uid}_${DateTime.now().millisecondsSinceEpoch}.png";

    // ① Worker から、アップロードしてよい合図（JWT）をもらう
    final authResponse = await http
        .post(
          Uri.parse(_workerUrl),
          headers: await _headers(user),
          body: jsonEncode({
            "uploadPayload": {
              "fileName": fileName,
              "folder": _folder,
              "useUniqueFileName": "false",
            },
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (authResponse.statusCode != 200) {
      throw Exception("ImageKit認証情報の取得に失敗しました: ${authResponse.statusCode}");
    }

    final token = jsonDecode(authResponse.body)["token"];
    if (token == null || token.toString().isEmpty) {
      throw Exception("ImageKit tokenが取得できませんでした");
    }

    // ② ImageKit に上げる（合図と同じ名前・フォルダで送る）
    final request = http.MultipartRequest("POST", Uri.parse(_uploadUrl))
      ..headers["Accept"] = "application/json"
      ..files.add(await http.MultipartFile.fromPath("file", imageFile.path))
      ..fields["fileName"] = fileName
      ..fields["token"] = token.toString()
      ..fields["folder"] = _folder
      ..fields["useUniqueFileName"] = "false";

    final response = await request.send().timeout(const Duration(seconds: 40));
    final responseBody = await response.stream.bytesToString().timeout(
      const Duration(seconds: 20),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        "ImageKitアップロード失敗: ${response.statusCode}\n$responseBody",
      );
    }

    final url = jsonDecode(responseBody)["url"];
    if (url == null || url.toString().isEmpty) {
      throw Exception("ImageKitから画像URLを取得できませんでした");
    }

    return url.toString();
  }

  // 前のアイコンを消す（ImageKit の profile_icons にある自分の画像のときだけ）
  // 消せなくても、アプリの動きには関係ないので、エラーは出さない
  static Future<void> deleteOld(String? url) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || url == null || url.isEmpty) return;
    if (!url.contains("/$_folder/${user.uid}_")) return;

    try {
      final response = await http.post(
        Uri.parse("${_workerUrl}delete"),
        headers: await _headers(user),
        body: jsonEncode({"url": url}),
      );
      if (response.statusCode != 200) {
        debugPrint("前のアイコンを消せませんでした: ${response.statusCode}");
      }
    } catch (e) {
      debugPrint("前のアイコンを消せませんでした: $e");
    }
  }
}
