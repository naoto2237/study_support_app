// ======================================================================
// 【決まり】ユーザーID（登録とプロフィール編集で同じ決まりにする）
//
// 主な関数: normalizeUserId / userIdProblem
// ・保存する形は「@」から始まる。「@」は、打っても打たなくてもよい
// ======================================================================

// 保存する形（「@」から始まる）。空なら空のまま
String normalizeUserId(String text) {
  final body = userIdBody(text);
  return body.isEmpty ? '' : '@$body';
}

// 「@」をのぞいた部分
String userIdBody(String text) => text.trim().replaceFirst(RegExp(r'^@'), '');

// まちがいがあれば、その説明。なければ null
String? userIdProblem(String? text) {
  final body = userIdBody(text ?? '');
  if (body.isEmpty) return 'ユーザーIDを入れてください';
  if (body.length < 3) return '3文字以上にしてください';
  if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(body)) {
    return '英字・数字・_（アンダーバー）だけ使えます';
  }
  return null;
}
