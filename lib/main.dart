import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';
import 'controllers/chat_controller.dart';
import 'controllers/focus_controller.dart';
import 'controllers/schedule_controller.dart';
import 'controllers/update_controller.dart';
import 'models.dart';
import 'pages/chat_page.dart';
import 'pages/focus_page.dart';
import 'pages/home_page.dart';
import 'pages/profile_page.dart';
import 'pages/schedule_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: FyColors.panel,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const FeiyangMobileApp());
}

class FeiyangMobileApp extends StatefulWidget {
  const FeiyangMobileApp({super.key});

  @override
  State<FeiyangMobileApp> createState() => _FeiyangMobileAppState();
}

class _FeiyangMobileAppState extends State<FeiyangMobileApp>
    with WidgetsBindingObserver {
  final FocusController _focus = FocusController();
  final ScheduleController _schedule = ScheduleController();
  final ChatController _chat = ChatController();
  final UpdateController _updates = UpdateController();
  int _index = 0;
  bool _ready = false;
  String? _initError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    try {
      await Future.wait([
        _focus.init(),
        _schedule.init(),
        _chat.init(),
        _updates.init(),
      ]);
      if (mounted) setState(() => _ready = true);
    } catch (e) {
      if (mounted) setState(() => _initError = e.toString());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _focus.tick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focus.dispose();
    _schedule.dispose();
    _chat.dispose();
    _updates.dispose();
    super.dispose();
  }

  void _startFocusFromHome() {
    if (_focus.phase == FocusPhase.idle) {
      _focus.start();
    }
    setState(() => _index = 2);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '飞扬娘 · 随身版',
      debugShowCheckedModeBanner: false,
      theme: buildFyTheme(),
      home: _ready
          ? Builder(
              builder: (context) {
                final keyboardOpen =
                    MediaQuery.viewInsetsOf(context).bottom > 80;
                return PopScope(
                  canPop: _index == 0,
                  onPopInvokedWithResult: (didPop, result) {
                    if (!didPop && _index != 0) {
                      setState(() => _index = 0);
                    }
                  },
                  child: Scaffold(
                    resizeToAvoidBottomInset: true,
                    body: IndexedStack(
                      index: _index,
                      children: [
                        HomePage(
                          focus: _focus,
                          schedule: _schedule,
                          chat: _chat,
                          onNavigate: (i) => setState(() => _index = i),
                          onStartFocus: _startFocusFromHome,
                        ),
                        ChatPage(chat: _chat),
                        FocusPage(focus: _focus),
                        SchedulePage(schedule: _schedule),
                        ProfilePage(chat: _chat, update: _updates),
                      ],
                    ),
                    bottomNavigationBar: keyboardOpen
                        ? null
                        : _BottomNav(
                            index: _index,
                            onChanged: (i) => setState(() => _index = i),
                          ),
                  ),
                );
              },
            )
          : Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: Image.asset(
                          'assets/images/app_icon.png',
                          width: 108,
                          height: 108,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        '飞扬娘 · 随身版',
                        style: FyType.body(
                          21,
                          color: FyColors.ink,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'OFFLINE COMPANION',
                        style: FyType.mono(
                          10,
                          color: FyColors.dim,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 22),
                      if (_initError != null) ...[
                        Text(
                          '初始化失败：$_initError',
                          textAlign: TextAlign.center,
                          style: FyType.body(12.5, color: FyColors.gray),
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: () {
                            setState(() => _initError = null);
                            unawaited(_initialize());
                          },
                          child: const Text('重试'),
                        ),
                      ] else
                        const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.4),
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: FyColors.panel,
        border: Border(top: BorderSide(color: FyColors.rule)),
      ),
      child: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: onChanged,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.wb_sunny_outlined),
            selectedIcon: Icon(Icons.wb_sunny_rounded),
            label: '今日',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: '聊天',
          ),
          NavigationDestination(
            icon: Icon(Icons.timer_outlined),
            selectedIcon: Icon(Icons.timer_rounded),
            label: '专注',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: '课表',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: '我的',
          ),
        ],
      ),
    );
  }
}
