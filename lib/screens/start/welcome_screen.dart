// ======================================================================
// 【画面】はじめの画面（ゲストではじめるか、Google で続けるかをえらぶ）
//
// 主なクラス: WelcomeScreen
// 開き方: 起動画面（splash_screen.dart）／設定画面（ログアウト・アカウント削除のあと）
// ・「Google で続ける」
//     前に使っていた Google アカウント → そのアカウントに戻って、ホームへ
//     はじめての Google アカウント   → 連携した状態で、プロフィール入力（onboarding_screen.dart）へ
// ・「ゲストではじめる」
//     名前のないアカウント（匿名ログイン）で、プロフィール入力へ
//     （あとから、設定の「Google と連携」で連携できる）
// ・うまくいかなかったことは、ボタンの上に赤い文字で出す
// ======================================================================

import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:study_support_app/main.dart' show MainNavigationScreen;
import 'package:study_support_app/screens/start/onboarding_screen.dart';
import 'package:study_support_app/services/google_account.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/screens/settings/privacy_policy_screen.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  static Color get _blue => AppColors.primary;

  // どちらのボタンを処理中か（処理中は、両方とも押せない）
  bool _isGoogleBusy = false;
  bool _isGuestBusy = false;

  String? _errorText;

  bool get _isBusy => _isGoogleBusy || _isGuestBusy;

  // プロフィール入力へ
  void _goToProfile() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const OnboardingScreen()));
  }

  // ======================================================
  // Google で続ける
  // ======================================================

  Future<void> _continueWithGoogle() async {
    if (_isBusy) return;

    setState(() {
      _isGoogleBusy = true;
      _errorText = null;
    });

    try {
      final registered = await GoogleAccount.signIn();

      if (!mounted) return;

      // アカウントをえらばずに閉じた
      if (registered == null) return;

      if (registered) {
        // 前に使っていたアカウントに戻れたので、そのままホームへ
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
          (_) => false,
        );
        return;
      }

      // はじめての Google アカウント → プロフィールを入れてもらう
      _goToProfile();
    } on GoogleAccountException catch (e) {
      if (mounted) setState(() => _errorText = e.message);
    } catch (e) {
      debugPrint("Google で続けられませんでした: $e");
      if (mounted) {
        setState(() => _errorText = "Google でログインできませんでした。もう一度お試しください");
      }
    } finally {
      if (mounted) setState(() => _isGoogleBusy = false);
    }
  }

  // ======================================================
  // ゲストではじめる
  // ======================================================

  Future<void> _startAsGuest() async {
    if (_isBusy) return;

    setState(() {
      _isGuestBusy = true;
      _errorText = null;
    });

    try {
      // まだログインしていなければ、名前のないアカウントを作る
      if (FirebaseAuth.instance.currentUser == null) {
        await FirebaseAuth.instance.signInAnonymously();
      }

      if (!mounted) return;

      _goToProfile();
    } catch (e) {
      debugPrint("ゲストではじめられませんでした: $e");
      if (mounted) {
        setState(() => _errorText = "はじめられませんでした。通信の状態を確かめて、もう一度お試しください");
      }
    } finally {
      if (mounted) setState(() => _isGuestBusy = false);
    }
  }

  // ======================================================
  // 見た目
  // ======================================================

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: p.card,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            // パソコンの広い画面でも、横に広がりすぎないようにする
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(17, 24, 17, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ------------------------------------------
                  // アプリの名前とひとこと
                  // ------------------------------------------
                  Container(
                    padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                    decoration: BoxDecoration(
                      color: _blue,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // アプリのアイコン（まわりの余白が広い絵なので、少し大きくして入れる）
                        Container(
                          width: 72,
                          height: 72,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Transform.scale(
                            scale: 1.25,
                            child: Image.asset(
                              "assets/images/app_icon4.png",
                              cacheWidth: 360,
                            ),
                          ),
                        ),
                        const SizedBox(height: 64),
                        Text(
                          "Study Link",
                          style: GoogleFonts.outfit(
                            fontSize: 44,
                            height: 1.1,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 12),
                        // 文字を大きくしていても、変なところで改行しないように
                        const FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            "勉強の時間を記録して、\n友達といっしょにがんばろう",
                            softWrap: false,
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.6,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  if (_errorText != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        _errorText!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.red,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                  // ------------------------------------------
                  // Google で続ける（おすすめ）
                  // ------------------------------------------
                  SizedBox(
                    height: 54,
                    child: ElevatedButton.icon(
                      onPressed: _isBusy ? null : _continueWithGoogle,
                      icon: _isGoogleBusy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const _GoogleMark(),
                      label: const Text(
                        "Google で続ける",
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _blue,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: _blue.withValues(alpha: 0.6),
                        disabledForegroundColor: Colors.white,
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "機種を変えても、データを引きつげます。\n前に使っていたアカウントにも戻れます",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: p.secondary,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ------------------------------------------
                  // ゲストではじめる
                  // ------------------------------------------
                  SizedBox(
                    height: 54,
                    child: OutlinedButton.icon(
                      onPressed: _isBusy ? null : _startAsGuest,
                      icon: _isGuestBusy
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: _blue,
                              ),
                            )
                          : const AppIcon(AppIcons.user),
                      label: const Text(
                        "ゲストではじめる",
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.primaryText,
                        backgroundColor: p.primarySoft,
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "あとから、設定で Google と連携できます",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: p.secondary),
                  ),
                  const SizedBox(height: 20),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PrivacyPolicyScreen(),
                      ),
                    ),
                    style: TextButton.styleFrom(foregroundColor: p.primaryText),
                    child: const Text(
                      "プライバシーポリシー",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Google の「G」の印（白い丸の中に、4色の G）
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      padding: const EdgeInsets.all(6),
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: CustomPaint(painter: _GoogleMarkPainter()),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.2;
    final rect = (Offset.zero & size).deflate(stroke / 2);

    void arc(Color color, double from, double to) {
      const degree = 3.1415926535 / 180;
      canvas.drawArc(
        rect,
        from * degree,
        (to - from) * degree,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = color,
      );
    }

    // 右から時計まわり：青 → 緑 → 黄 → 赤
    arc(const Color(0xFF4285F4), 0, 46);
    arc(const Color(0xFF34A853), 46, 150);
    arc(const Color(0xFFFBBC05), 150, 208);
    arc(const Color(0xFFEA4335), 208, 316);

    // まん中から右へのびる横の棒
    canvas.drawRect(
      Rect.fromLTRB(
        size.width * 0.5,
        size.height * 0.4,
        size.width,
        size.height * 0.4 + stroke,
      ),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
