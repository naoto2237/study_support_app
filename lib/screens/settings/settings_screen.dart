// ======================================================================
// 【画面】設定
//
// 主なクラス: SettingsScreen
// 開き方: マイページの設定アイコン
// ・ダークモード（行のスイッチで、その場で切りかえる）
// ・学習記録の公開／非公開（行のスイッチで、その場で切りかえて保存する）
// ・使い方ガイド（tutorial_screen.dart を開く）
// ・ログアウト（確かめてから、サインアウトして初回登録画面へ）
// ・見た目はほかの画面とそろえて、枠や線を使わず、白い面に直接並べる
// ・旧ファイル名: setting_screen.dart
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/services/save_or_queue.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/services/session_cleanup.dart';
import 'package:study_support_app/theme/app_field.dart';
import 'package:study_support_app/main.dart'; // main.dart の isDarkModeNotifier を使う
import 'package:study_support_app/screens/start/welcome_screen.dart';
import 'package:study_support_app/screens/start/tutorial_screen.dart';
import 'package:study_support_app/screens/settings/blocked_users_screen.dart';
import 'package:study_support_app/screens/settings/privacy_policy_screen.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/error_dialog.dart';
import 'package:study_support_app/services/account_deleter.dart';
import 'package:study_support_app/services/google_account.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // 学習記録を公開しているか
  bool _isPublic = true;

  // 公開設定を読み込み中か・保存中か
  bool _isLoadingPrivacy = true;
  bool _isSavingPrivacy = false;

  // 友達以外からのメッセージを受け取るか（users の allowNonFriendMessages。はじめはオフ）
  bool _allowMessages = false;
  bool _isSavingMessages = false;

  // ログアウトなど、危ない操作の赤
  static Color get _red => AppColors.red;

  @override
  void initState() {
    super.initState();
    _loadPrivacySetting();
  }

  // 友達以外からのメッセージの設定を、すぐに保存する
  // （失敗したときは、何も出さずにスイッチを元に戻す）
  Future<void> _setAllowMessages(bool value) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return;

    final previous = _allowMessages;

    setState(() {
      _allowMessages = value;
      _isSavingMessages = true;
    });

    try {
      await saveOrQueue(
        FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'allowNonFriendMessages': value,
        }, SetOptions(merge: true)),
      );
    } catch (e) {
      debugPrint('メッセージの設定の保存に失敗しました: $e');

      if (mounted) setState(() => _allowMessages = previous);
    } finally {
      if (mounted) setState(() => _isSavingMessages = false);
    }
  }

  // ==============================================================
  // 公開設定の読み込み・保存
  // ==============================================================

  Future<void> _loadPrivacySetting() async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user != null) {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();

        final data = doc.data();

        if (data != null && mounted) {
          setState(() {
            if (data.containsKey('isPublic')) {
              _isPublic = data['isPublic'] == true;
            }
            _allowMessages = data['allowNonFriendMessages'] == true;
          });
        }
      }
    } catch (e) {
      debugPrint('公開設定の取得に失敗しました: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingPrivacy = false;
        });
      }
    }
  }

  // スイッチを切りかえたら、すぐに保存する
  // （失敗したときは、スイッチを元に戻す）
  Future<void> _setPublic(bool value) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return;

    final previous = _isPublic;

    setState(() {
      _isPublic = value;
      _isSavingPrivacy = true;
    });

    try {
      await saveOrQueue(
        FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'isPublic': value,
        }, SetOptions(merge: true)),
      );
    } catch (e) {
      debugPrint('公開設定の保存に失敗しました: $e');

      if (!mounted) return;

      // スイッチが元に戻るので、それで保存できなかったことがわかる
      setState(() {
        _isPublic = previous;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSavingPrivacy = false;
        });
      }
    }
  }

  // ==============================================================
  // ログアウト（確かめてから）
  // ==============================================================

  Future<void> _confirmLogout() async {
    final p = context.pal;

    // Google と連携していない（名前のないアカウントの）ときは、ログアウトすると
    // 二度と戻れない。そのため、ログアウトさせずに、先に連携をすすめる
    if (!GoogleAccount.isLinked) {
      final link = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: p.card,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Text(
              '先に Google と連携してください',
              style: TextStyle(
                color: p.text,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: Text(
              'Google と連携していないため、今ログアウトすると、'
              'このアカウントには二度と戻れません。\n'
              '連携すると、「Google で続ける」から、いつでも戻れます。',
              style: TextStyle(color: p.secondary, fontSize: 14, height: 1.5),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text('キャンセル', style: TextStyle(color: p.secondary)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(
                  'Google と連携する',
                  style: TextStyle(
                    color: AppColors.primaryInk,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          );
        },
      );

      if (link == true) await _linkGoogle();
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: p.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            'ログアウトしますか？',
            style: TextStyle(
              color: p.text,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            'もう一度使うときは、はじめの画面の「Google で続ける」から戻れます。',
            style: TextStyle(color: p.secondary, fontSize: 14, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text('キャンセル', style: TextStyle(color: p.secondary)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                'ログアウト',
                style: TextStyle(color: _red, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );

    if (ok != true || !mounted) return;

    // 終わるまで、待っている印を出す（ほかのところは押せない）
    final navigator = Navigator.of(context, rootNavigator: true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: p.card,
          surfaceTintColor: Colors.transparent,
          content: Row(
            children: [
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: 16),
              Text(
                'ログアウトしています…',
                style: TextStyle(color: p.text, fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );

    try {
      await SessionCleanup.before();
      await GoogleAccount.signOut();
      await SessionCleanup.after();

      if (!mounted) return;

      // はじめの画面（ゲストか Google かをえらぶ）へ。それまでの画面は、すべて閉じる
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (_) => false,
      );
    } catch (e, stackTrace) {
      debugPrint('ログアウトに失敗しました: $e');
      debugPrint(stackTrace.toString());

      if (!mounted) return;
      navigator.pop();
      showErrorDialog(context, 'ログアウトできませんでした。\nもう一度お試しください。');
    }
  }

  // ==============================================================
  // Google と連携（今のアカウントとデータを、そのまま Google にひもづける）
  // ==============================================================

  bool _isLinking = false;

  Future<void> _linkGoogle() async {
    if (_isLinking) return;

    setState(() => _isLinking = true);

    try {
      await GoogleAccount.link();
    } on GoogleAccountException catch (e) {
      if (mounted) showErrorDialog(context, e.message);
    } catch (e) {
      debugPrint('Google と連携できませんでした: $e');
      if (mounted) {
        showErrorDialog(context, 'Google と連携できませんでした。\nもう一度お試しください。');
      }
    } finally {
      // 連携できたかどうかで、行の見た目が変わるので、描き直す
      if (mounted) setState(() => _isLinking = false);
    }
  }

  // ==============================================================
  // アカウントを削除（確かめてから。元に戻せない）
  // 消すものは account_deleter.dart
  // ==============================================================

  Future<void> _confirmDeleteAccount() async {
    final p = context.pal;

    // 自分のユーザーID（これを入れてもらってから消す。まちがって消さないように）
    String myUserId = '';
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .get();
        myUserId = (doc.data()?['userId'] ?? '').toString();
      }
    } catch (e) {
      debugPrint('ユーザーIDを読めませんでした: $e');
    }

    if (!mounted) return;

    if (myUserId.isEmpty) {
      showErrorDialog(context, 'アカウントの情報を読みこめませんでした。\n通信の状態を確かめて、もう一度お試しください。');
      return;
    }

    // 入力欄の「@」は自動でつく。自分で「@」を打っても、同じにあつかう
    String normalize(String text) {
      final t = text.trim();
      return t.replaceFirst(RegExp(r'^@+'), '');
    }

    final controller = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final matched = normalize(controller.text) == normalize(myUserId);

            return AlertDialog(
              backgroundColor: p.card,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: Text(
                'アカウントを削除',
                style: TextStyle(
                  color: p.text,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '学習記録・友達・チャット・AIの履歴・作ったルームなど、'
                    'すべてのデータが消えます。消したデータは、元に戻せません。',
                    style: TextStyle(
                      color: p.secondary,
                      fontSize: 13.5,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    // ユーザーIDそのものは出さない（自分で思い出して入れてもらう）
                    '確かめのため、あなたのユーザーIDを入れてください',
                    style: TextStyle(
                      color: p.text,
                      fontSize: 13.5,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    onChanged: (_) => setDialogState(() {}),
                    style: TextStyle(color: p.text, fontSize: 15),
                    decoration: appFieldDecoration(context, '').copyWith(
                      // はじめから「@」を出しておく（自分で打たなくてよい）
                      prefixIcon: Padding(
                        padding: const EdgeInsets.only(left: 18, right: 2),
                        child: Text(
                          '@',
                          style: TextStyle(
                            color: p.secondary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 0,
                        minHeight: 0,
                      ),
                      // 「@」のすぐ右から文字が始まるよう、左の余白は小さく
                      contentPadding: const EdgeInsets.fromLTRB(2, 15, 18, 15),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(appFieldRadius),
                        borderSide: BorderSide(color: _red, width: 1.5),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text('キャンセル', style: TextStyle(color: p.secondary)),
                ),
                // ユーザーIDが合ったときだけ押せる
                TextButton(
                  onPressed: matched
                      ? () => Navigator.pop(dialogContext, true)
                      : null,
                  child: Text(
                    '削除する',
                    style: TextStyle(
                      color: matched ? _red : p.muted,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    // 閉じるうごきが終わってから片付ける（すぐ片付けると、閉じる途中の入力欄がこわれる）
    Future.delayed(const Duration(milliseconds: 400), controller.dispose);

    if (ok != true || !mounted) return;

    // 消している間は、くるくるを出して、ほかの操作をできなくする
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      ),
    );

    try {
      final deleted = await AccountDeleter.deleteMyAccount();

      if (!mounted) return;

      // Google の本人確認を閉じたときは、何も消さずに戻る
      if (!deleted) {
        Navigator.of(context).pop();
        return;
      }

      // はじめの画面（ゲストか Google かをえらぶ）へ。それまでの画面は、すべて閉じる
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (_) => false,
      );
    } catch (e, stackTrace) {
      debugPrint('アカウントの削除に失敗しました: $e');
      debugPrint(stackTrace.toString());

      if (!mounted) return;

      // くるくるを閉じてから知らせる
      Navigator.of(context).pop();

      showErrorDialog(
        context,
        e is GoogleAccountException
            ? e.message
            : 'アカウントを削除できませんでした。\n通信の状態を確かめて、もう一度お試しください。',
      );
    }
  }

  // ==============================================================
  // 共通の部品
  // ==============================================================

  // 行の左のアイコン（色つきの丸は置かず、線のアイコンだけ）
  Widget _iconBox(IconData icon, {Color? color}) {
    return SizedBox(
      width: 28,
      child: AppIcon(icon, size: 24, color: color ?? AppColors.primary),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 0, 17, 6),
      child: Text(
        title,
        style: TextStyle(
          color: context.pal.text,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // 行のまとまり（枠や線は使わず、白い面に直接並べる）
  Widget _card(List<Widget> rows) => Column(children: rows);

  // 設定の1行（左にアイコン、まん中に名前と説明、右にスイッチか「>」）
  Widget _row({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
    Color? color,
    // アイコンだけの色（中身に合わせて使い分ける。ふだんは青）
    Color? iconColor,
  }) {
    final p = context.pal;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 11),
        child: Row(
          children: [
            _iconBox(icon, color: color ?? iconColor),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: color ?? p.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(color: p.secondary, fontSize: 12.5),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            ?trailing,
          ],
        ),
      ),
    );
  }

  // 色の見本の丸
  Widget _colorDot(ThemeColor c, {double size = 40}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.shown(c),
        shape: BoxShape.circle,
        // 暗い画面でも、丸のふちが背景にとけないようにする
        border: AppColors.isDark
            ? Border.all(color: Colors.white24, width: 1)
            : null,
      ),
    );
  }

  // テーマの色をえらぶ（下から出る画面。押すと、その場でアプリ全体の色が変わる）
  Future<void> _pickThemeColor() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.pal.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return ValueListenableBuilder<ThemeColor>(
          valueListenable: AppColors.choice,
          builder: (sheetContext, now, _) {
            final p = sheetContext.pal;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(17, 24, 17, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'テーマの色',
                      style: TextStyle(
                        color: p.text,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'ボタン・選んでいるタブ・グラフ・ホームの景色の色が変わります',
                      style: TextStyle(color: p.secondary, fontSize: 13),
                    ),
                    const SizedBox(height: 20),
                    // 1段に3つずつ、同じ幅で並べる（小さいスマホでも、ばらばらにならない）
                    LayoutBuilder(
                      builder: (context, box) {
                        final width = (box.maxWidth - 8 * 2) / 3;

                        return Wrap(
                          spacing: 8,
                          runSpacing: 16,
                          children: [
                            for (final c in ThemeColor.all)
                              _colorChoice(
                                c,
                                width: width,
                                selected: c.id == now.id,
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // 色の見本1つ（丸と名前。えらんでいる色には、白いチェックと外側の輪）
  Widget _colorChoice(
    ThemeColor c, {
    required double width,
    required bool selected,
  }) {
    final p = context.pal;

    return Semantics(
      button: true,
      selected: selected,
      label: c.name,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => AppColors.choice.value = c,
        child: SizedBox(
          width: width,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? (AppColors.isDark ? Colors.white : AppColors.shown(c))
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    _colorDot(c),
                    if (selected)
                      const AppIcon(
                        AppIcons.check,
                        color: Colors.white,
                        size: 22,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                c.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? p.text : p.secondary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _switch(bool value, ValueChanged<bool>? onChanged) {
    return Switch(
      value: value,
      onChanged: onChanged,
      activeThumbColor: Colors.white,
      activeTrackColor: AppColors.primary,
      // オフのときは、うすい灰色の面に白い丸（枠は出さない）
      inactiveThumbColor: Colors.white,
      inactiveTrackColor: context.pal.isDark
          ? Colors.white24
          : const Color(0xFFC9D0D8),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    );
  }

  // ==============================================================
  // build
  // ==============================================================

  @override
  Widget build(BuildContext context) {
    // ダークモードを切りかえたら、この画面もすぐ描き直す
    return ValueListenableBuilder<bool>(
      valueListenable: isDarkModeNotifier,
      builder: (context, isDark, child) {
        final p = context.pal;

        return Scaffold(
          backgroundColor: p.card,
          appBar: AppBar(
            // 戻る矢印のすぐ右に画面の名前を出す（ほかの画面と同じ位置）
            titleSpacing: 0,
            title: Text(
              '設定',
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
          body: ListView(
            padding: const EdgeInsets.fromLTRB(0, 8, 0, 32),
            children: [
              // ------------------------------------------
              // アプリの設定
              // ------------------------------------------
              _sectionTitle('アプリの設定'),
              _card([
                _row(
                  icon: AppIcons.moon,
                  title: 'ダークモード',
                  subtitle: isDark ? '暗い色の画面にしています' : '明るい色の画面にしています',
                  trailing: _switch(
                    isDark,
                    (value) => isDarkModeNotifier.value = value,
                  ),
                  onTap: () => isDarkModeNotifier.value = !isDark,
                ),
                _row(
                  icon: AppIcons.palette,
                  title: 'テーマの色',
                  subtitle: 'いまの色：${AppColors.choice.value.name}',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _colorDot(AppColors.choice.value, size: 20),
                      const SizedBox(width: 4),
                      AppIcon(AppIcons.caretRight, color: p.muted, size: 24),
                    ],
                  ),
                  onTap: _pickThemeColor,
                ),
                _row(
                  icon: _isPublic ? AppIcons.lockOpen : AppIcons.lock,
                  title: '学習記録を公開する',
                  iconColor: AppColors.green,
                  subtitle: _isLoadingPrivacy
                      ? '読み込み中…'
                      : (_isPublic
                            ? '他のユーザーも、あなたの学習記録を見られます'
                            : '学習記録は、あなただけが見られます'),
                  trailing: _switch(
                    _isPublic,
                    (_isLoadingPrivacy || _isSavingPrivacy) ? null : _setPublic,
                  ),
                  onTap: (_isLoadingPrivacy || _isSavingPrivacy)
                      ? null
                      : () => _setPublic(!_isPublic),
                ),
                _row(
                  icon: AppIcons.chatCircle,
                  title: '友達以外からのメッセージ',
                  iconColor: AppColors.orange,
                  subtitle: _isLoadingPrivacy
                      ? '読み込み中…'
                      : (_allowMessages
                            ? '友達でない人も、あなたにメッセージを送れます'
                            : 'メッセージを送れるのは、友達だけです'),
                  trailing: _switch(
                    _allowMessages,
                    (_isLoadingPrivacy || _isSavingMessages)
                        ? null
                        : _setAllowMessages,
                  ),
                  onTap: (_isLoadingPrivacy || _isSavingMessages)
                      ? null
                      : () => _setAllowMessages(!_allowMessages),
                ),
                _row(
                  icon: AppIcons.prohibit,
                  title: 'ブロックした人',
                  iconColor: AppColors.red,
                  subtitle: 'ブロックの解除はここから',
                  trailing: AppIcon(
                    AppIcons.caretRight,
                    color: p.muted,
                    size: 24,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BlockedUsersScreen(),
                    ),
                  ),
                ),
              ]),

              const SizedBox(height: 26),

              // ------------------------------------------
              // アプリについて
              // ------------------------------------------
              _sectionTitle('アプリについて'),
              _card([
                _row(
                  icon: AppIcons.question,
                  title: '使い方ガイド',
                  subtitle: 'それぞれの画面でできること',
                  trailing: AppIcon(
                    AppIcons.caretRight,
                    color: p.muted,
                    size: 24,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const TutorialScreen(fromSettings: true),
                    ),
                  ),
                ),
                _row(
                  icon: AppIcons.shieldCheck,
                  title: 'プライバシーポリシー',
                  iconColor: AppColors.green,
                  subtitle: '集める情報と、その使い方',
                  trailing: AppIcon(
                    AppIcons.caretRight,
                    color: p.muted,
                    size: 24,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PrivacyPolicyScreen(),
                    ),
                  ),
                ),
              ]),

              const SizedBox(height: 26),

              // ------------------------------------------
              // アカウント
              // ------------------------------------------
              _sectionTitle('アカウント'),
              _card([
                // Google と連携（連携ずみなら、メールアドレスを出すだけ）
                if (GoogleAccount.isLinked)
                  _row(
                    icon: AppIcons.shieldCheck,
                    title: 'Google と連携ずみ',
                    iconColor: AppColors.green,
                    subtitle: GoogleAccount.email.isNotEmpty
                        ? GoogleAccount.email
                        : '機種を変えても、「Google で続ける」で戻れます',
                  )
                else
                  _row(
                    icon: AppIcons.link,
                    title: 'Google と連携',
                    subtitle: '機種を変えても、データを引きつげるようにします',
                    onTap: _isLinking ? null : _linkGoogle,
                    trailing: _isLinking
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          )
                        : null,
                  ),
                _row(
                  icon: AppIcons.signOut,
                  title: 'ログアウト',
                  color: _red,
                  onTap: _confirmLogout,
                ),
                _row(
                  icon: AppIcons.trash,
                  title: 'アカウントを削除',
                  subtitle: 'すべてのデータを消して、アプリをやめます',
                  color: _red,
                  onTap: _confirmDeleteAccount,
                ),
              ]),
            ],
          ),
        );
      },
    );
  }
}
