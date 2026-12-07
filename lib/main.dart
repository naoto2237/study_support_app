// ======================================================================
// アプリの入口
//
// 主なクラス: MyApp / AppStartScreen / MainNavigationScreen
// ・main()：Firebase の初期化、ダークモードの読み込み、タイマー通知の準備
// ・MyApp：テーマ（ライト／ダーク）と日本語設定
// ・AppStartScreen：ログインと登録の状態を見て、最初の画面を決める
// ・MainNavigationScreen：下のタブ（ホーム／AIサポート／Link／学習記録／マイページ）
// ・アプリ全体で共有する値：isDarkModeNotifier, dailyTargetHours,
//   todayStudySeconds, weeklyStudySeconds, currentDay
// ======================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/screens/home/home_screen.dart';
import 'package:study_support_app/screens/ai_support/ai_screen.dart';
import 'package:study_support_app/screens/link/link_screen.dart';
import 'package:study_support_app/screens/record/record_screen.dart';
import 'package:study_support_app/screens/mypage/mypage_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:study_support_app/firebase_options.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/screens/start/splash_screen.dart';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/services/current_subject.dart';
import 'package:study_support_app/services/block_list.dart';

// アプリ全体で共有するダークモードの状態変数（初期値: false = ライト）
final ValueNotifier<bool> isDarkModeNotifier = ValueNotifier<bool>(false);

// 目標時間も共有できるように保持
final ValueNotifier<double> dailyTargetHours = ValueNotifier<double>(0.0);

// 今日の学習時間
final ValueNotifier<int> todayStudySeconds = ValueNotifier<int>(0);

// 今日の学習時間を、保存ずみの記録から読みこみ終わったか
// （終わるまでは、学習記録の画面で数字の代わりに「--」を出す）
final ValueNotifier<bool> todayStudyLoaded = ValueNotifier<bool>(false);

// 今週の学習時間
final ValueNotifier<int> weeklyStudySeconds = ValueNotifier<int>(0);

// 今日の日付（時刻は 0:00）。
// ホーム画面が日付の変わり目に気づいたら新しい日付に変える。
// 学習記録の画面などは、これが変わったら集計を読み直す。
final ValueNotifier<DateTime> currentDay = ValueNotifier<DateTime>(
  DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day),
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb) {
    FlutterForegroundTask.initCommunicationPort();
  }

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // App Check（本物のこのアプリからのアクセスかを、Firebase が確かめるしくみ）
  // AI（firebase_ai）は、これがないと断られる。
  // ・作っている途中（debug）：テスト用の確かめ方。起動するとログに
  //   「debug secret」が出るので、Firebase のコンソールの App Check に登録する
  // ・公開する版（release）：Google Play の確かめ方（Play Integrity）
  // ・パソコン版（Web）では使わない（Web 用の設定（reCAPTCHA）がないと、起動で止まるため）
  if (!kIsWeb) {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleDeviceCheckProvider(),
    );
  }

  await _restoreDarkMode();

  // ブロックした人の一覧を、ログインしている間ずっと見ておく
  BlockList.start();

  // 前にえらんだ教科（タイマーの上の「教科をえらぶ」）を読みこむ
  await CurrentSubject.load();

  if (!kIsWeb) {
    initForegroundService();
  }

  runApp(const MyApp());
}

// ======================================================================
// ダークモードの保存と読み込み
// ・前に選んだモードを、起動したときに読み込む（アプリを終了しても戻らない）
// ・設定画面などでモードが変わったら、そのたびにスマホに保存する
// ======================================================================
const _darkModeKey = 'isDarkMode';

Future<void> _restoreDarkMode() async {
  final prefs = await SharedPreferences.getInstance();

  isDarkModeNotifier.value = prefs.getBool(_darkModeKey) ?? false;

  isDarkModeNotifier.addListener(() {
    prefs.setBool(_darkModeKey, isDarkModeNotifier.value);
  });
}

void initForegroundService() {
  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: 'study_timer',
      channelName: '学習タイマー',
      channelDescription: '学習タイマーの実行状況を表示します。',
      channelImportance: NotificationChannelImportance.LOW,
      priority: NotificationPriority.LOW,
      onlyAlertOnce: true,
    ),
    iosNotificationOptions: const IOSNotificationOptions(
      showNotification: false,
      playSound: false,
    ),
    foregroundTaskOptions: ForegroundTaskOptions(
      eventAction: ForegroundTaskEventAction.repeat(100),
      stopWithTask: false,
      allowWakeLock: true,
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // ValueListenableBuilderでアプリ全体（MaterialApp）を囲み、
    // ダークモードが切り替わった瞬間にアプリ全体を再ビルドして黒ベースに反映させます
    return ValueListenableBuilder<bool>(
      valueListenable: isDarkModeNotifier,
      builder: (context, isDark, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Study Support App',

          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],

          supportedLocales: const [Locale('ja')],

          // ライト用テーマとダーク用テーマを切り替える設定
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,

          // ライトモード時のテーマ
          theme: ThemeData(
            useMaterial3: true,
            // 標準の部品（ボタン・くるくる回る印など）の色のもとになる色
            colorSchemeSeed: AppColors.primary,
            brightness: Brightness.light,
            textTheme: GoogleFonts.notoSansJpTextTheme(),
            // 「…」を押すと出るメニュー（カードと同じ色・角丸）
            popupMenuTheme: PopupMenuThemeData(
              color: Colors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            progressIndicatorTheme: const ProgressIndicatorThemeData(
              color: AppColors.primary,
            ),
            textSelectionTheme: const TextSelectionThemeData(
              cursorColor: AppColors.primary,
              selectionColor: AppColors.selection,
              selectionHandleColor: AppColors.primary,
            ),
          ),

          // ダークモード時（黒ベース）のテーマ
          darkTheme: ThemeData(
            useMaterial3: true,
            // 決めておかないと、標準の部品が紫になる
            colorSchemeSeed: AppColors.primary,
            brightness: Brightness.dark,
            // 「…」を押すと出るメニュー（カードより少し明るい色・角丸）
            popupMenuTheme: PopupMenuThemeData(
              color: const Color(0xFF2A2A2A),
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            scaffoldBackgroundColor: const Color(0xFF121212),
            // 全体の背景を黒ベースに

            // ダークモード時のボトムナビゲーションの色を統一
            bottomNavigationBarTheme: const BottomNavigationBarThemeData(
              backgroundColor: Color(0xFF1E1E1E),
              selectedItemColor: AppColors.primary,
              unselectedItemColor: Colors.white60,
            ),

            textTheme: GoogleFonts.notoSansJpTextTheme(
              ThemeData.dark().textTheme, // ダークモード用の文字色を適用
            ),
            progressIndicatorTheme: const ProgressIndicatorThemeData(
              color: AppColors.primary,
            ),
            textSelectionTheme: const TextSelectionThemeData(
              cursorColor: AppColors.primary,
              selectionColor: AppColors.selection,
              selectionHandleColor: AppColors.primary,
            ),
          ),

          home: const AppStartScreen(),
        );
      },
    );
  }
}

class AppStartScreen extends StatelessWidget {
  const AppStartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const SplashScreen();
    }

    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasData && snapshot.data!.exists) {
          return const MainNavigationScreen();
        }

        return const SplashScreen();
      },
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;

  late AnimationController _controller;
  late Animation<double> _animation;
  int _animatedIndex = -1;

  List<Widget> get _screens => [
    const HomeScreen(),

    const AiScreen(),
    const LinkScreen(),
    const RecordScreen(),
    const MypageScreen(),
  ];

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 77),
    );

    _animation = Tween<double>(
      begin: 1.0,
      end: 1.12,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _controller.reverse();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _changeTab(int index) {
    setState(() {
      _selectedIndex = index;
      _animatedIndex = index;
    });

    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    // Flutterのテーマから現在の明るさを直接取得（確実に連動します）
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : null,
      body: IndexedStack(index: _selectedIndex, children: _screens),
      bottomNavigationBar: Material(
        color: barColor,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                width: 0.5,
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 60,
              child: Row(
                children: [
                  navItem(
                    icon: Icons.home,
                    label: "ホーム",
                    index: 0,
                    isDark: isDark,
                  ),
                  navItem(
                    icon: Icons.auto_awesome,
                    label: "AIサポート",
                    index: 1,
                    isDark: isDark,
                  ),
                  navItem(
                    icon: Icons.diversity_3,
                    label: "Link",
                    index: 2,
                    isDark: isDark,
                  ),
                  navItem(
                    icon: Icons.bar_chart,
                    label: "学習記録",
                    index: 3,
                    isDark: isDark,
                  ),
                  navItem(
                    icon: Icons.person,
                    label: "マイページ",
                    index: 4,
                    isDark: isDark,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget navItem({
    required IconData icon,
    required String label,
    required int index,
    required bool isDark,
  }) {
    final selected = _selectedIndex == index;

    // 選択中・非選択中の色をダークモードに応じて分岐
    final selectedColor = AppColors.primary;
    final unselectedColor = isDark ? Colors.white60 : const Color(0xFFB5B5B5);
    final unselectedTextCol = isDark ? Colors.white60 : const Color(0xFF9E9E9E);

    return Expanded(
      child: InkWell(
        onTap: () => _changeTab(index),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, child) {
            return Transform.scale(
              scale: _animatedIndex == index ? _animation.value : 1.0,
              child: child,
            );
          },
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Icon(
                  icon,
                  size: 27,
                  color: selected ? selectedColor : unselectedColor,
                ),
              ),
              const SizedBox(height: 0),
              Text(
                label,
                style: GoogleFonts.notoSansJp(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.2,
                  color: selected ? selectedColor : unselectedTextCol,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
