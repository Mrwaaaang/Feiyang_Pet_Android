import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';
import 'controllers/chat_controller.dart';
import 'controllers/focus_controller.dart';
import 'controllers/schedule_controller.dart';
import 'controllers/update_controller.dart';
import 'fy/fy.dart';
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

  void _selectTab(int index) {
    if (index == _index) return;
    HapticFeedback.selectionClick();
    setState(() => _index = index);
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
      builder: (context, child) => ColoredBox(
        color: FyColors.paper,
        child: FyGround(child: child ?? const SizedBox.shrink()),
      ),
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
                    backgroundColor: Colors.transparent,
                    body: _FyTabStage(
                      index: _index,
                      child: IndexedStack(
                        index: _index,
                        children: [
                          _FyTabPage(
                            active: _index == 0,
                            child: HomePage(
                              focus: _focus,
                              schedule: _schedule,
                              chat: _chat,
                              onNavigate: _selectTab,
                              onStartFocus: _startFocusFromHome,
                            ),
                          ),
                          _FyTabPage(
                            active: _index == 1,
                            child: ChatPage(chat: _chat),
                          ),
                          _FyTabPage(
                            active: _index == 2,
                            child: FocusPage(focus: _focus),
                          ),
                          _FyTabPage(
                            active: _index == 3,
                            child: SchedulePage(schedule: _schedule),
                          ),
                          _FyTabPage(
                            active: _index == 4,
                            child: ProfilePage(chat: _chat, update: _updates),
                          ),
                        ],
                      ),
                    ),
                    bottomNavigationBar: keyboardOpen
                        ? null
                        : _BottomNav(index: _index, onChanged: _selectTab),
                  ),
                );
              },
            )
          : Scaffold(
              backgroundColor: Colors.transparent,
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipPath(
                        clipper: const ShapeBorderClipper(
                          shape: FyCutBorder(topLeft: Fy.cutLarge),
                        ),
                        child: Image.asset(
                          'assets/images/app_icon.png',
                          width: 108,
                          height: 108,
                        ),
                      ),
                      const SizedBox(height: 18),
                      FyBrand(
                        en: 'FEIYANG',
                        zh: '飞扬娘 · 随身版',
                        eyebrow: 'MOBILE COMPANION',
                        size: 32,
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
                        FyButton(
                          '重试',
                          onPressed: () {
                            setState(() => _initError = null);
                            unawaited(_initialize());
                          },
                        ),
                      ] else
                        const SizedBox(width: 200, child: FyProgress()),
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
    return FyTabBar(
      items: const [
        FyTabItem(en: 'TODAY', zh: '今日'),
        FyTabItem(en: 'CHAT', zh: '聊天'),
        FyTabItem(en: 'FOCUS', zh: '专注'),
        FyTabItem(en: 'SCHEDULE', zh: '课表'),
        FyTabItem(en: 'PROFILE', zh: '我的'),
      ],
      current: index,
      onTap: onChanged,
    );
  }
}

/// 底部标签页的机械快门擦入。
///
/// 页面树（IndexedStack）始终是同一个子树，不因切换标签而更换 key：
/// 这样聊天输入、滚动位置、课表选中星期等状态都不会被重建，也不会在
/// 动画收尾时重新挂载图片造成闪一下。控制器只负责裁切当前这张稳定的画面。
class _FyTabStage extends StatefulWidget {
  const _FyTabStage({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_FyTabStage> createState() => _FyTabStageState();
}

class _FyTabStageState extends State<_FyTabStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: 1,
  );

  @override
  void didUpdateWidget(covariant _FyTabStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index == oldWidget.index) return;
    final duration = Fy.d(context, Fy.shutter);
    if (duration == Duration.zero) {
      _controller.stop();
      _controller.value = 1;
      return;
    }
    _controller.duration = duration;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final accent = FyPalette.of(context).accent;
    return AnimatedBuilder(
      animation: _controller,
      // child 缓存同一个 IndexedStack，不重建页面状态。
      child: widget.child,
      builder: (context, child) {
        final t = reduceMotion
            ? 1.0
            : Fy.mech.transform(_controller.value.clamp(0.0, 1.0).toDouble());
        final done = t >= 1;
        return Stack(
          fit: StackFit.expand,
          children: [
            // 快门门：右侧斜边 18px，随门落下逐渐变直。
            ClipPath(
              clipper: done ? null : _FyTabShutterClipper(t),
              child: child!,
            ),
            // 门沿 3px 红线随门移动并淡出；到位后 painter 不画任何东西。
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _FyTabShutterEdgePainter(done ? 1 : t, accent),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 单个底部标签页：保留页面 State，同时给页内 FyReveal/FySettle 提供
/// 每次被激活就 +1 的 epoch；非激活页暂停 Ticker，避免后台空转。
class _FyTabPage extends StatefulWidget {
  const _FyTabPage({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<_FyTabPage> createState() => _FyTabPageState();
}

class _FyTabPageState extends State<_FyTabPage> {
  final ValueNotifier<int> _epoch = ValueNotifier<int>(0);

  @override
  void didUpdateWidget(covariant _FyTabPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      // 等 TickerMode(enabled: true) 在本帧落到子树之后再广播 epoch，
      // 保证重播的 ticker 立即处于可运行状态。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.active) _epoch.value++;
      });
    }
  }

  @override
  void dispose() {
    _epoch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TickerMode(
      enabled: widget.active,
      child: FyMotionScope(epoch: _epoch, child: widget.child),
    );
  }
}

class _FyTabShutterClipper extends CustomClipper<Path> {
  const _FyTabShutterClipper(this.t);

  final double t;

  @override
  Path getClip(Size size) {
    final x = size.width * t;
    final slant = 18 * (1 - t);
    return Path()
      ..moveTo(0, 0)
      ..lineTo(x + slant, 0)
      ..lineTo(x, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant _FyTabShutterClipper oldClipper) =>
      oldClipper.t != t;
}

class _FyTabShutterEdgePainter extends CustomPainter {
  const _FyTabShutterEdgePainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final x = size.width * t;
    final slant = 18 * (1 - t);
    final paint = Paint()
      ..color = color.withValues(alpha: (1 - t).clamp(0.0, 0.9).toDouble())
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(x + slant, 0), Offset(x, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant _FyTabShutterEdgePainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.color != color;
}
