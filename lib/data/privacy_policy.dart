// ======================================================================
// 【データ】プライバシーポリシーの文
//
// 使う画面: privacy_policy_screen.dart（設定 → プライバシーポリシー）
// ・ウェブのページ（hosting/privacy.html）と同じ文。Google Play にはウェブのほうを登録する
// ・直すときは、両方を直す（ちがっていると test/privacy_policy_test.dart が失敗する）
// ======================================================================

enum PolicyKind { heading, subheading, text, bullet, row }

class PolicyItem {
  final PolicyKind kind;
  final String text;

  // 表の行の中身（1つ、または「使いみち」と「送る情報」の2つ）
  final List<String> cells;

  const PolicyItem.heading(this.text)
    : kind = PolicyKind.heading,
      cells = const [];
  const PolicyItem.subheading(this.text)
    : kind = PolicyKind.subheading,
      cells = const [];
  const PolicyItem.text(this.text) : kind = PolicyKind.text, cells = const [];
  const PolicyItem.bullet(this.text)
    : kind = PolicyKind.bullet,
      cells = const [];
  const PolicyItem.row(this.text, this.cells) : kind = PolicyKind.row;
}

const List<PolicyItem> privacyPolicy = [
  PolicyItem.text('制定日：2026年12月7日'),
  PolicyItem.text(
    'Study Link（以下「運営者」）は、学習サポートアプリ「Study Link」（以下「本アプリ」）での、利用者の情報のあつかいを、次のとおり定めます。',
  ),
  PolicyItem.heading('1. 集める情報'),
  PolicyItem.row('アカウント', [
    '本アプリが割り当てる識別番号。Google でログイン・連携したときは、Google アカウントのメールアドレス、名前、プロフィール画像の URL など',
  ]),
  PolicyItem.row('プロフィール', ['名前、ユーザーID、学年・職種、学習目標、コメント、アイコン画像、自由項目']),
  PolicyItem.row('学習の記録', ['学習した日と時間、教科、目標時間、目標を達成した日数、学習中かどうか、学習計画（やること、試験の日）']),
  PolicyItem.row('書いたもの', ['チャットのメッセージ、Q&A の質問・回答・返信、ルームの情報・メッセージ・共有ノート']),
  PolicyItem.row('AIサポート', ['AI に送った文章と画像、AI の回答']),
  PolicyItem.row('ほかの利用者とのつながり', ['友達、友達申請、応援、プロフィールを見た記録、ブロック、通知']),
  PolicyItem.row('報告', ['報告した人とされた人、理由、報告された投稿の内容']),
  PolicyItem.row('通信や端末の情報', [
    'IP アドレス、端末や OS の種類、不正な利用を防ぐための確認の情報など（第4条のサービスが自動で取得するもの）',
  ]),
  PolicyItem.text(
    '写真は、利用者がえらんだもの、または撮ったものだけを使います。位置情報と連絡先（電話帳）は集めません。広告と、利用の分析のためのツールは使っていません。',
  ),
  PolicyItem.text(
    'タイマーの状態、えらんだ教科、ルームの壁紙などの設定と、AIサポートを使う前にえらんだ年齢の区分は、利用者の端末の中に保存します。',
  ),
  PolicyItem.heading('2. 使う目的'),
  PolicyItem.bullet('ログイン、学習の記録と集計、ほかの利用者との比較や交流など、本アプリの機能を提供するため'),
  PolicyItem.bullet('AI が質問に答えたり、学習計画を作ったりするため'),
  PolicyItem.bullet('報告への対応、迷惑行為や不正な利用の防止のため'),
  PolicyItem.bullet('問い合わせへの対応と、不具合の修正・改善のため'),
  PolicyItem.heading('3. ほかの利用者に見える情報'),
  PolicyItem.text('次の情報は、ログインしているほかの利用者（ゲストをふくみます）に見えることがあります。'),
  PolicyItem.bullet('プロフィール、友達の一覧、応援された数、目標を達成した日数、学習中かどうか'),
  PolicyItem.bullet(
    '学習の記録（設定の「学習記録を公開する」をオフにすると、ほかの人から見えなくなります。オフにしても、目標を達成した日数は見えます）',
  ),
  PolicyItem.bullet('Q&A に書いたもの'),
  PolicyItem.bullet('ルームの名前・説明・タグ・メンバー（ルームのメッセージと共有ノートは、メンバーだけが見られます）'),
  PolicyItem.text(
    '1対1のチャットは、送った人と受け取った人だけが本アプリで見られます。AI との会話は、本人だけが本アプリで見られます。ただし、運営者は、報告への対応や不具合の調査などに必要なとき、保存された内容を確認することがあります。',
  ),
  PolicyItem.text('住所、電話番号、学校名など、個人が分かる情報は書かないようお願いします。'),
  PolicyItem.heading('4. 外部のサービスの利用'),
  PolicyItem.text(
    '本アプリは、次のサービスを使い、必要な情報を送ります。情報は、米国など日本の外にあるサーバーであつかわれることがあります。',
  ),
  PolicyItem.row('Firebase（Google）', [
    'ログイン、データの保存、不正な利用の防止',
    '第1条の情報（アイコン画像と、AI に送る画像をのぞく）',
  ]),
  PolicyItem.row('Google Fonts（Google）', ['文字の表示', 'IP アドレスなどの通信の情報']),
  PolicyItem.row('ImageKit', ['アイコン画像の保存と表示', 'アイコン画像、識別番号、通信の情報']),
  PolicyItem.row('Cloudflare', [
    'アイコン画像を送る人の確認、AIサポートの回答と回数の管理',
    'ログインの証明（識別番号や、Google 連携時のメールアドレスなどをふくみます）、AI に送った文章と画像、その会話の直近のやりとり、AI を使った回数、通信の情報',
  ]),
  PolicyItem.subheading('AIサポートについて'),
  PolicyItem.text(
    '回答は、人ではなく AI（Gemma 4）が作ります。この AI は、Cloudflare 社のサービス（Workers AI）の中で動きます。AI に送った文章・画像と回答は、Cloudflare の方針により、AI の学習には使われず、Cloudflare には保存されません。文章と回答は、AI の履歴として Firebase に保存します。名前、連絡先、顔写真など、個人が分かる情報や、人に知られたくない情報は送らないでください。',
  ),
  PolicyItem.text('AI の回答は、回答の下の「報告」から運営者に知らせることができます。'),
  PolicyItem.text('AI に送った画像は、本アプリの履歴には保存しません。'),
  PolicyItem.heading('5. 第三者への提供'),
  PolicyItem.text(
    '運営者は、利用者の情報を売りません。第3条・第4条の場合、利用者の同意がある場合、法令にもとづく場合、人の生命・身体・財産を守るために必要な場合をのぞき、第三者に提供しません。',
  ),
  PolicyItem.heading('6. 安全のための対策'),
  PolicyItem.text(
    '通信は暗号化しています。また、利用者ごとに、読み書きできるデータを制限しています。ただし、完全な安全を保証するものではありません。',
  ),
  PolicyItem.heading('7. 保存する期間と削除'),
  PolicyItem.text(
    '情報は、利用者が消すか、アカウントを削除するまで保存します。アカウントは、アプリの「設定」→「アカウントを削除」で、いつでも削除できます。アプリを使えないときは、アカウント削除の案内から依頼できます。',
  ),
  PolicyItem.text(
    'アカウントを削除すると、プロフィール、アイコン画像、学習の記録、AI の履歴、自分の側のチャット、友達、自分が作ったルーム、Q&A に書いたものなどを削除します。次のものは残ることがあります。',
  ),
  PolicyItem.bullet('チャットの相手の側にある、やりとりの記録'),
  PolicyItem.bullet('ほかの人のルームに書いたメッセージと共有ノート'),
  PolicyItem.bullet('相手の側にある、応援・プロフィールを見た記録・通知'),
  PolicyItem.bullet('以前の形式で保存された、ほかの人の質問への回答・返信'),
  PolicyItem.bullet('報告の記録（迷惑行為への対応のため）と、AI を使った回数の記録'),
  PolicyItem.bullet('外部のサービスが、それぞれの決まりで保存する記録やバックアップ'),
  PolicyItem.text(
    '残ったものの削除を希望するときは、第10条の連絡先に知らせてください。ゲストのままログアウトしたり、アプリを消したりしても、データは自動では消えません。先にアカウントを削除してください。',
  ),
  PolicyItem.heading('8. 利用者の権利'),
  PolicyItem.text(
    '利用者は、自分の情報の開示、訂正、削除、利用の停止などを求めることができます。運営者は、本人であることを確認したうえで、法令にしたがって対応します。',
  ),
  PolicyItem.heading('9. 年齢'),
  PolicyItem.text(
    '本アプリは、中学生以上の方を対象としています。AIサポートは、13歳以上の方だけが使えます。18歳未満の方は、保護者の方と確かめてから使ってください。',
  ),
  PolicyItem.heading('10. 問い合わせ先'),
  PolicyItem.text('運営者：Study Link\nメール：studylinkapp.support@gmail.com'),
  PolicyItem.heading('11. 変更'),
  PolicyItem.text('このポリシーを変えるときは、このページでお知らせします。大事な変更は、アプリの中でもお知らせします。'),
];
