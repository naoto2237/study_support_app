// ======================================================================
// アプリの入口
//
// 主なクラス: MyApp / AppStartScreen / MainNavigationScreen
// ・main()：Firebase の初期化、ダークモードの読み込み、タイマー通知の準備
// ・MyApp：テーマ（ライト／ダーク）と日本語設定
// ・AppStartScreen：ログインと登録の状態を見て、最初の画面を決める
// ・MainNavigationScreen：下のタブ（ホーム／学習計画／Link／学習記録／マイページ）
// ・アプリ全体で共有する値：isDarkModeNotifier, dailyTargetHours,
//   todayStudySeconds, weeklyStudySeconds, currentDay
// ======================================================================

import 'dart:async';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/screens/home/home_screen.dart';
import 'package:study_support_app/screens/plan/plan_screen.dart';
import 'package:study_support_app/screens/link/link_screen.dart';
import 'package:study_support_app/screens/record/record_screen.dart';
import 'package:study_support_app/screens/mypage/mypage_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:study_support_app/firebase_options.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/services/save_or_queue.dart';
import 'package:study_support_app/screens/start/splash_screen.dart';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/empty_message.dart';
import 'package:study_support_app/theme/error_dialog.dart';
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

  // アイコン（Phosphor Icons）のライセンスを、アプリのライセンス一覧に入れる
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Phosphor Icons',
    ], await rootBundle.loadString('assets/fonts/Phosphor-LICENSE.txt'));
  });

  if (!kIsWeb) {
    FlutterForegroundTask.initCommunicationPort();
  }

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // App Check（本物のこのアプリからのアクセスかを、Firebase が確かめるしくみ）
  // AIの中継（cloudflare/ai-worker）も、この証明を使う。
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

  AppColors.isDark = isDarkModeNotifier.value;

  isDarkModeNotifier.addListener(() {
    prefs.setBool(_darkModeKey, isDarkModeNotifier.value);

    // メインの色は、暗い画面では明るくするので、こちらも描きなおす
    AppColors.isDark = isDarkModeNotifier.value;
    _rebuildAll();
  });

  // メインの色（設定でえらんだ色）も、同じように覚えておく
  AppColors.choice.value = ThemeColor.byId(prefs.getString(_themeColorKey));

  AppColors.choice.addListener(() {
    prefs.setString(_themeColorKey, AppColors.choice.value.id);

    _rebuildAll();
  });
}

// 色はいろいろな画面で直接使っているので、開いている画面をすべて描きなおす
// （入力中の文字やスクロールの位置は、そのまま残る）
void _rebuildAll() {
  void rebuild(Element e) {
    e.markNeedsBuild();
    e.visitChildren(rebuild);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(rebuild);
}

const _themeColorKey = 'themeColor';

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
          title: 'Study Link',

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
            // 色の指定がないボタンなどの色を、えらんだ色そのものにする
            // （種の色だけだと、チャコールのような灰色からピンクが作られてしまう）
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.primary,
              brightness: Brightness.light,
            ).copyWith(primary: AppColors.primary, onPrimary: Colors.white),
            textTheme: GoogleFonts.notoSansJpTextTheme(),
            // 「…」を押すと出るメニュー（カードと同じ色・角丸）
            // 戻る矢印は、全画面で角の丸い形に
            actionIconTheme: ActionIconThemeData(
              backButtonIconBuilder: (_) => const AppIcon(AppIcons.arrowLeft),
            ),
            // 上の帯は、スクロールしても色や影を変えない
            appBarTheme: const AppBarTheme(
              scrolledUnderElevation: 0,
              surfaceTintColor: Colors.transparent,
            ),
            // たしかめる小さな画面・下から出る画面の角の丸さ
            dialogTheme: DialogThemeData(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            bottomSheetTheme: const BottomSheetThemeData(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
            ),
            popupMenuTheme: PopupMenuThemeData(
              color: Colors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            progressIndicatorTheme: ProgressIndicatorThemeData(
              color: AppColors.primary,
            ),
            textSelectionTheme: TextSelectionThemeData(
              cursorColor: AppColors.primary,
              selectionColor: AppColors.selection,
              selectionHandleColor: AppColors.primary,
            ),
            // 文字だけのボタン（「キャンセル」など）は、白の上で読みやすい濃い側の色
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryDeep,
              ),
            ),
          ),

          // ダークモード時（黒ベース）のテーマ
          darkTheme: ThemeData(
            useMaterial3: true,
            // 決めておかないと、標準の部品が紫になる
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.primary,
              brightness: Brightness.dark,
            ).copyWith(primary: AppColors.primary, onPrimary: Colors.white),
            // 「…」を押すと出るメニュー（カードより少し明るい色・角丸）
            // 戻る矢印は、全画面で角の丸い形に
            actionIconTheme: ActionIconThemeData(
              backButtonIconBuilder: (_) => const AppIcon(AppIcons.arrowLeft),
            ),
            // 上の帯は、スクロールしても色や影を変えない
            appBarTheme: const AppBarTheme(
              scrolledUnderElevation: 0,
              surfaceTintColor: Colors.transparent,
            ),
            // たしかめる小さな画面・下から出る画面の角の丸さ
            dialogTheme: DialogThemeData(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            bottomSheetTheme: const BottomSheetThemeData(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
            ),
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
            bottomNavigationBarTheme: BottomNavigationBarThemeData(
              backgroundColor: Color(0xFF1E1E1E),
              selectedItemColor: AppColors.navSelected,
              unselectedItemColor: Colors.white60,
            ),

            textTheme: GoogleFonts.notoSansJpTextTheme(
              ThemeData.dark().textTheme, // ダークモード用の文字色を適用
            ),
            progressIndicatorTheme: ProgressIndicatorThemeData(
              color: AppColors.primary,
            ),
            textSelectionTheme: TextSelectionThemeData(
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

class AppStartScreen extends StatefulWidget {
  const AppStartScreen({super.key});

  @override
  State<AppStartScreen> createState() => _AppStartScreenState();
}

class _AppStartScreenState extends State<AppStartScreen> {
  final _user = FirebaseAuth.instance.currentUser;

  late Future<bool> _registered = _checkRegistered();

  // 登録ずみか（圏外などで、たしかめられないときは例外）
  Future<bool> _checkRegistered() async {
    final ref = FirebaseFirestore.instance.collection('users').doc(_user?.uid);

    // スマホに残っていれば、待たずに始める
    try {
      final saved = await ref.get(const GetOptions(source: Source.cache));
      if (saved.exists) return true;
    } catch (_) {
      // 残っていない
    }

    return (await serverOnly(ref.get)).exists;
  }

  @override
  Widget build(BuildContext context) {
    if (_user == null) return const SplashScreen();

    return FutureBuilder<bool>(
      future: _registered,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // 読めないときに最初の画面を出すと、登録ずみの人が登録しなおしてしまう
        if (snapshot.hasError) return _buildRetry(context);

        return snapshot.data == true
            ? const MainNavigationScreen()
            : const SplashScreen();
      },
    );
  }

  Widget _buildRetry(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pal.card,
      body: SafeArea(
        child: Column(
          children: [
            const Expanded(
              child: EmptyMessage(
                icon: AppIcons.wifiSlash,
                text: '読みこめませんでした',
                subText: '通信の状態を確かめて、もう一度お試しください',
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(17, 0, 17, 24),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () {
                    setState(() {
                      _registered = _checkRegistered();
                    });
                  },
                  child: const Text(
                    'もう一度',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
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

    const PlanScreen(),
    const LinkScreen(),
    const RecordScreen(),
    const MypageScreen(),
  ];

  @override
  void initState() {
    super.initState();

    // 圏外で先へ進んだあとに保存が断られたら、知らせる
    saveFailedLater.addListener(_onSaveFailedLater);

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
    saveFailedLater.removeListener(_onSaveFailedLater);
    _controller.dispose();
    super.dispose();
  }

  // 知らせている途中は、もう1つ出さない
  bool _showingSaveFailed = false;

  Future<void> _onSaveFailedLater() async {
    if (_showingSaveFailed || !mounted) return;

    _showingSaveFailed = true;
    await showErrorDialog(context, '保存できなかった内容があります。\n通信の状態を確かめて、もう一度お試しください。');
    _showingSaveFailed = false;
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
                    icon: AppIcons.house,
                    selectedIcon: AppIcons.houseFill,
                    label: "ホーム",
                    index: 0,
                    isDark: isDark,
                  ),
                  navItem(
                    icon: AppIcons.calendarBlank,
                    selectedIcon: AppIcons.calendarBlankFill,
                    label: "学習計画",
                    index: 1,
                    isDark: isDark,
                  ),
                  navItem(
                    icon: AppIcons.usersThree,
                    selectedIcon: AppIcons.usersThreeFill,
                    label: "Link",
                    index: 2,
                    isDark: isDark,
                  ),
                  navItem(
                    icon: AppIcons.chartBar,
                    selectedIcon: AppIcons.chartBarFill,
                    label: "学習記録",
                    index: 3,
                    isDark: isDark,
                  ),
                  navItem(
                    icon: AppIcons.user,
                    selectedIcon: AppIcons.userFill,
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
    required IconData selectedIcon,
    required String label,
    required int index,
    required bool isDark,
  }) {
    final selected = _selectedIndex == index;

    // 選択中・非選択中の色をダークモードに応じて分岐
    // 選んでいるものはテーマの色で、アイコンは塗り、名前は太字
    // ほかは灰色の線のアイコン
    final selectedColor = AppColors.navSelected;
    final unselectedColor = AppColors.navUnselectedIcon;
    final unselectedTextCol = AppColors.navUnselectedText;

    return Expanded(
      // 画面の読み上げで、ボタンであることと、選んでいるかが伝わるように
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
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
                  child: AppIcon(
                    selected ? selectedIcon : icon,
                    size: 26,
                    color: selected ? selectedColor : unselectedColor,
                  ),
                ),
                const SizedBox(height: 0),
                Text(
                  label,
                  // スマホの文字を大きくしていても、2行にならないように
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.15),
                  style: GoogleFonts.notoSansJp(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    letterSpacing: -0.2,
                    color: selected ? selectedColor : unselectedTextCol,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
