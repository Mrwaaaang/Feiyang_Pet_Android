import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'fy_colors.dart';
import 'fy_marks.dart';
import 'fy_tokens.dart';

/// 页面激活信号：每个底部标签页有自己的 [epoch]。
///
/// 当某个标签从后台被切回前台时，[_FyTabPage] 会把该页的 epoch +1；页内的
/// [FyReveal] 与 [FySettle] 在 didChangeDependencies 里看到新 epoch 后执行
/// `forward(from: 0)` —— 仅重播动画，不重建子树，输入/滚动/选中状态全部保留。
/// 配合 TickerMode，后台页面不会白白跑动画。
class FyMotionScope extends InheritedNotifier<ValueNotifier<int>> {
  const FyMotionScope({
    super.key,
    required ValueNotifier<int> epoch,
    required super.child,
  }) : super(notifier: epoch);
}

/// 入场动效的基础件：用裁切露出一部分内容，同时可带位移和淡入。
/// 只动裁切、位移、透明度，不动布局。系统要求减少动效时直接到终态。
///
/// 页面一般不直接用它，而是用下面的预设：[FyIn]、[FyPower]、[FyCome]、[FyDrive]。
class FyReveal extends StatefulWidget {
  const FyReveal({
    super.key,
    required this.child,
    this.duration = Fy.come,
    this.delay = Duration.zero,
    this.curve = Fy.snap,
    this.axis = Axis.horizontal,
    this.slide = 12,
    this.fade = true,
  });

  final Widget child;
  final Duration duration;
  final Duration delay;
  final Curve curve;
  final Axis axis;
  final double slide;
  final bool fade;

  @override
  State<FyReveal> createState() => _FyRevealState();
}

class _FyRevealState extends State<FyReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  CurvedAnimation? _curve;
  bool _started = false;
  int _seenEpoch = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final epoch = context
        .dependOnInheritedWidgetOfExactType<FyMotionScope>()
        ?.notifier
        ?.value;
    if (!_started) {
      _started = true;
      _seenEpoch = epoch ?? 0;
      _beginReveal();
      return;
    }
    if (epoch != null && epoch != _seenEpoch) {
      _seenEpoch = epoch;
      // 仅重播控制器；子树、图片与输入框的 State 不动，不会闪回。
      if (_curve != null) _controller.forward(from: 0);
    }
  }

  void _beginReveal() {
    final duration = Fy.d(context, widget.duration);
    final delay = Fy.d(context, widget.delay);
    if (duration == Duration.zero) {
      _controller.value = 1;
      return;
    }
    final total = duration + delay;
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        delay.inMicroseconds / total.inMicroseconds,
        1,
        curve: widget.curve,
      ),
    );
    _controller.duration = total;
    _controller.forward();
  }

  @override
  void dispose() {
    _curve?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = _curve;
    // 减少动效时没有动画：从第一次构建起就原样透传
    if (curve == null) return widget.child;
    // 树形从头到尾保持不变：哪怕动画已经到位，也保留同一层
    // ClipRect → Transform → Opacity。不要在本分支换成 `return child`：
    // 那会在最后一帧换掉子树结构，导致图片、输入框、正在播的动画
    // 重新挂载，肉眼就是一次闪烁。到位后只是把偏移归零、clipper 置空。
    return AnimatedBuilder(
      animation: curve,
      builder: (context, child) {
        final t = curve.value.clamp(0.0, 1.0).toDouble();
        final rest = 1 - t;
        return ClipRect(
          clipper: t >= 1 ? null : FyFractionClipper(t, axis: widget.axis),
          child: Transform.translate(
            offset: widget.axis == Axis.horizontal
                ? Offset(-widget.slide * rest, 0)
                : Offset(0, -widget.slide * rest),
            child: widget.fade ? Opacity(opacity: t, child: child) : child!,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// 入场序号的上限：同一组超过六个时不再往后推，保证整段序列不超过 1 秒。
const int _maxStagger = 8;

/// 页面分块入场（`.ef-in`）：从左移入并淡入，相邻块依次晚 60ms。
class FyIn extends StatelessWidget {
  const FyIn({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) =>
      FyReveal(delay: Fy.comeStep * math.min(index, 4), child: child);
}

/// 通电：从上往下展开，用于打开总览时的看板行，每块晚 40ms。
class FyPower extends StatelessWidget {
  const FyPower({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) => FyReveal(
    duration: Fy.power,
    delay: Fy.staggerBlock * math.min(index, _maxStagger),
    curve: Fy.mech,
    axis: Axis.vertical,
    slide: 0,
    child: child,
  );
}

/// 逐行亮起：切换列表内容时，看得见的行依次出现，每行晚 38ms。
class FyCome extends StatelessWidget {
  const FyCome({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) => FyReveal(
    duration: Fy.comeRow,
    delay: Fy.staggerRow * math.min(index, _maxStagger),
    slide: 8,
    child: child,
  );
}

/// 擦入：一块内容从左往右盖出来，不带位移。提示条用 280ms + [Fy.mech]。
class FyDrive extends StatelessWidget {
  const FyDrive({
    super.key,
    required this.child,
    this.duration = Fy.drive,
    this.curve = Fy.snap,
    this.delay = Duration.zero,
  });

  final Widget child;
  final Duration duration;
  final Curve curve;
  final Duration delay;

  @override
  Widget build(BuildContext context) => FyReveal(
    duration: duration,
    curve: curve,
    delay: delay,
    slide: 0,
    fade: false,
    child: child,
  );
}

/// 大数字落定：打开页面时数字先乱码、再从左到右逐位锁定，只做一次。
/// 非数字字符原样显示。
class FySettle extends StatefulWidget {
  const FySettle(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  State<FySettle> createState() => _FySettleState();
}

class _FySettleState extends State<FySettle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  bool _started = false;
  int _seenEpoch = 0;

  static final RegExp _digit = RegExp(r'\d');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final epoch = context
        .dependOnInheritedWidgetOfExactType<FyMotionScope>()
        ?.notifier
        ?.value;
    if (!_started) {
      _started = true;
      _seenEpoch = epoch ?? 0;
      _controller.duration = Fy.d(context, Fy.settle);
      _controller.forward();
      return;
    }
    if (epoch != null && epoch != _seenEpoch) {
      _seenEpoch = epoch;
      final duration = Fy.d(context, Fy.settle);
      if (duration == Duration.zero) {
        _controller.value = 1;
      } else {
        _controller.duration = duration;
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) =>
        Text(_frame(_controller.value), style: widget.style),
  );

  String _frame(double t) {
    final text = widget.text;
    if (t >= 1 || text.isEmpty) return text;
    final chars = text.characters.toList();
    // 每 1/30 进度换一批随机数字，位与位之间用固定偏移，避免整串同步跳动
    final seed = (t * 30).floor();
    final buffer = StringBuffer();
    for (var i = 0; i < chars.length; i++) {
      final ch = chars[i];
      if (t >= i / chars.length || !_digit.hasMatch(ch)) {
        buffer.write(ch);
      } else {
        buffer.write((seed * 31 + i * 7) % 10);
      }
    }
    return buffer.toString();
  }
}

/// 换页快门：新页从右侧被一扇斜切的门推入，慢起硬停；返回时反向推出。
/// 旧页不动，被新页盖住。系统要求减少动效时直接切换。
class FyShutterTransitionsBuilder extends PageTransitionsBuilder {
  const FyShutterTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _Shutter(animation: animation, child: child);
}

class _Shutter extends StatelessWidget {
  const _Shutter({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    builder: (context, child) {
      // 退出用翻转的 mech：慢慢松开，然后关上
      final t = animation.status == AnimationStatus.reverse
          ? Fy.mech.flipped.transform(animation.value)
          : Fy.mech.transform(animation.value);
      if (t >= 1) return child!;
      return LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 0.0;
          final dx = width * (1 - t);
          // 斜边随门一起落直：行进中上下沿相差 2×slant，到位时归零
          final slant = 18.0 * (1 - t);
          final blade = FyPalette.of(context).accent;
          return Stack(
            children: [
              ClipPath(
                clipper: _ShutterClipper(dx, slant),
                child: Transform.translate(offset: Offset(dx, 0), child: child),
              ),
              // 门沿：一道强调色斜线，落位时淡出
              if (slant > 0.5)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _BladePainter(dx, slant, blade, 1 - t),
                    ),
                  ),
                ),
            ],
          );
        },
      );
    },
    child: child,
  );
}

class _ShutterClipper extends CustomClipper<Path> {
  const _ShutterClipper(this.dx, this.slant);

  final double dx;
  final double slant;

  @override
  Path getClip(Size size) => Path()
    ..moveTo(dx + slant, 0)
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(dx - slant, size.height)
    ..close();

  @override
  bool shouldReclip(_ShutterClipper old) => old.dx != dx || old.slant != slant;
}

class _BladePainter extends CustomPainter {
  _BladePainter(this.dx, this.slant, this.color, this.opacity);

  final double dx;
  final double slant;
  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    const w = 3.0;
    canvas.drawPath(
      Path()
        ..moveTo(dx + slant, 0)
        ..lineTo(dx + slant + w, 0)
        ..lineTo(dx - slant + w, size.height)
        ..lineTo(dx - slant, size.height)
        ..close(),
      Paint()..color = color.withValues(alpha: color.a * opacity),
    );
  }

  @override
  bool shouldRepaint(_BladePainter old) =>
      old.dx != dx || old.slant != slant || old.opacity != opacity;
}

/// 新页面统一走这条路由：快门转场，进场 500ms、返场 360ms。
class FyPageRoute<T> extends MaterialPageRoute<T> {
  FyPageRoute({required super.builder, super.settings, super.fullscreenDialog});

  @override
  Duration get transitionDuration =>
      Fy.reduceMotion ? Duration.zero : Fy.shutterIn;

  @override
  Duration get reverseTransitionDuration =>
      Fy.reduceMotion ? Duration.zero : Fy.shutter;
}

/// 推入一个页面。
Future<T?> pushFyPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(FyPageRoute(builder: (_) => page));

/// 首访三色条：朱红 / 结构黄（警戒纹）/ 墨白，自左扫入，右端斜切随行进落直。
///
/// 三条起点依次晚 45ms、终点对齐在 600ms（600 / 555 / 510ms，mech）。
/// 用在一次访问的第一屏字标下方，宽度约 160，左对齐；播完保持终态。
/// 减少动效时直接显示完整的三条。
class FyTriStrip extends StatefulWidget {
  const FyTriStrip({super.key, this.width = 160});

  /// 色条总宽。默认 160，贴在字标下方做结构标识，不通栏。
  final double width;

  @override
  State<FyTriStrip> createState() => _FyTriStripState();
}

class _FyTriStripState extends State<FyTriStrip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Fy.settle,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final duration = Fy.d(context, Fy.settle);
    if (duration == Duration.zero) {
      _controller.value = 1;
    } else {
      _controller.duration = duration;
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FyPalette.of(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => SizedBox(
        width: widget.width,
        height: 13,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _StripLane(
              t: _controller.value,
              delay: 0,
              height: 4,
              color: c.accent,
              c: c,
            ),
            const SizedBox(height: 2),
            _StripLane(
              t: _controller.value,
              delay: 0.075,
              height: 2,
              color: c.mark,
              c: c,
              hatched: true,
            ),
            const SizedBox(height: 2),
            _StripLane(
              t: _controller.value,
              delay: 0.15,
              height: 1,
              color: c.ink2,
              c: c,
            ),
          ],
        ),
      ),
    );
  }
}

class _StripLane extends StatelessWidget {
  const _StripLane({
    required this.t,
    required this.delay,
    required this.height,
    required this.color,
    required this.c,
    this.hatched = false,
  });

  final double t;
  final double delay;
  final double height;
  final Color color;
  final FyPalette c;
  final bool hatched;

  @override
  Widget build(BuildContext context) {
    final p = ((t - delay) / (1 - delay)).clamp(0.0, 1.0);
    final k = Fy.mech.transform(p);
    return ClipPath(
      clipper: _StripClipper(k),
      child: SizedBox(
        height: height,
        child: ColoredBox(
          color: color,
          child: hatched
              ? FyHatch(color: c.onAccent, alpha: 0.75, step: 5)
              : null,
        ),
      ),
    );
  }
}

/// 自左露出，同时右端斜切随 k 落直（18px → 0）。
class _StripClipper extends CustomClipper<Path> {
  const _StripClipper(this.k);

  final double k;

  @override
  Path getClip(Size size) {
    final right = size.width * k;
    final slant = 18 * (1 - k);
    return Path()
      ..moveTo(0, 0)
      ..lineTo(right, 0)
      ..lineTo(right - slant, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_StripClipper old) => old.k != k;
}
