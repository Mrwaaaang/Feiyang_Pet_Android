import 'package:feiyang_pet_android/app_theme.dart';
import 'package:feiyang_pet_android/fy/fy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('飞扬工业风主题携带 FyPalette 深色语义色与 40px 方格 token', () {
    final theme = buildFyTheme();
    final palette = theme.extension<FyPalette>();
    expect(palette, isNotNull);
    expect(palette!.accent, const Color(0xFFFF5340));
    expect(palette.paper, const Color(0xFF0D0D0F));
    expect(palette.ok, const Color(0xFF3ECF8E));
    expect(Fy.gridStep, 40);
    expect(Fy.cut, 9);
  });

  testWidgets('FyIn 在系统要求减少动效时直接透传终态，不保留裁切动画', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFyTheme(),
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: const Scaffold(body: FyIn(child: Text('已显示'))),
        ),
      ),
    );
    expect(find.text('已显示'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(FyIn), matching: find.byType(Opacity)),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Fy 组件动效：分块入场、按钮擦入与分段滑块均能响应并落到终态', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var selected = 0;
    var presses = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFyTheme(),
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FyIn(child: Text('动画块')),
                  const SizedBox(height: 12),
                  FyButton('测试按钮', onPressed: () => presses++),
                  const SizedBox(height: 12),
                  FySegmented(
                    options: const ['第一段', '第二段'],
                    current: selected,
                    onChanged: (index) => setState(() => selected = index),
                  ),
                  const SizedBox(height: 12),
                  const FyProgress(value: 0.5),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    // 入场动画播放中：FyReveal 通过 Opacity/ClipRect 擦入，块已经可被查找。
    expect(find.text('动画块'), findsOneWidget);
    expect(find.byType(FyIn), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);

    // FyButton：按下擦入 + 点击回调（TickerProvider 兼容多个控制器）。
    await tester.tap(find.text('测试按钮'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(presses, 1);

    // FySegmented 的 FySlidingSelector：滑块 280ms 用 Transform 移到右侧。
    double maxOffset() => tester
        .widgetList<Transform>(
          find.descendant(
            of: find.byType(FySegmented),
            matching: find.byType(Transform),
          ),
        )
        .map((widget) => widget.transform.storage[12])
        .reduce((a, b) => a > b ? a : b);
    final startOffset = maxOffset();
    await tester.tap(find.text('第二段'));
    await tester.pump();
    expect(selected, 1);
    await tester.pump(const Duration(milliseconds: 100));
    final midOffset = maxOffset();
    // 动画进行到一半时确实在途中：不是首帧瞬移到终点，也不是完全不动。
    expect(midOffset, greaterThan(startOffset + 0.5));
    expect(midOffset, lessThan(startOffset + 100));
    await tester.pump(const Duration(milliseconds: 250));
    final endOffset = maxOffset();
    expect(endOffset, greaterThan(startOffset + 100));
    expect(endOffset, greaterThan(midOffset));
    expect(
      tester
          .widgetList<TweenAnimationBuilder<double>>(
            find.descendant(
              of: find.byType(FySegmented),
              matching: find.byType(TweenAnimationBuilder<double>),
            ),
          )
          .any((widget) => widget.tween.end == 1.0),
      isTrue,
    );
    expect(find.text('第二段'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('FyMotionScope：激活 epoch 会重播 FyIn/FySettle，但不重建子树状态', (
    tester,
  ) async {
    final epoch = ValueNotifier<int>(0);
    addTearDown(epoch.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFyTheme(),
        home: FyMotionScope(
          epoch: epoch,
          child: const Scaffold(
            body: Column(
              children: [
                FyIn(child: _StateProbe()),
                SizedBox(height: 8),
                FySettle('9876', style: TextStyle(fontSize: 30)),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));
    final before = tester
        .stateList<_StateProbeState>(find.byType(_StateProbe))
        .toList();
    expect(before, hasLength(1));
    before.single.bump();
    await tester.pump();
    expect(find.text('count=1'), findsOneWidget);
    expect(find.text('9876'), findsOneWidget);
    double probeOpacity() => tester
        .widget<Opacity>(
          find.descendant(
            of: find.byType(FyIn),
            matching: find.byType(Opacity),
          ),
        )
        .opacity;
    expect(probeOpacity(), 1.0);

    // 模拟标签页被重新激活：只广播 epoch，不重建 StateProbe。
    epoch.value++;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(probeOpacity(), lessThan(1.0));
    expect(probeOpacity(), greaterThanOrEqualTo(0.0));
    // FySettle 回到乱码过渡中（不是直接保持终态）。
    final scrambling = tester
        .widget<Text>(
          find.descendant(
            of: find.byType(FySettle),
            matching: find.byType(Text),
          ),
        )
        .data;
    expect(scrambling, isNot('9876'));
    expect(find.text('count=1'), findsOneWidget);
    final after = tester
        .stateList<_StateProbeState>(find.byType(_StateProbe))
        .toList();
    expect(identical(before.single, after.single), isTrue);

    await tester.pump(const Duration(milliseconds: 900));
    expect(probeOpacity(), 1.0);
    expect(find.text('9876'), findsOneWidget);
    expect(find.text('count=1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('入场动画到位后不重建子树：FyIn / FyDrive 内的状态不会闪掉', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFyTheme(),
        home: const Scaffold(
          body: Column(
            children: [
              FyIn(child: _StateProbe()),
              SizedBox(height: 8),
              FyDrive(child: _StateProbe()),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    final early = tester
        .stateList<_StateProbeState>(find.byType(_StateProbe))
        .toList();
    expect(early, hasLength(2));
    early[0].bump();
    early[1].bump();
    await tester.pump();
    expect(find.text('count=1'), findsNWidgets(2));

    // 播完到终态后，两个 State 必须还是原来那两个对象，计数不能被重建归零。
    await tester.pump(const Duration(milliseconds: 800));
    final done = tester
        .stateList<_StateProbeState>(find.byType(_StateProbe))
        .toList();
    expect(done, hasLength(2));
    expect(identical(early[0], done[0]), isTrue);
    expect(identical(early[1], done[1]), isTrue);
    expect(find.text('count=1'), findsNWidgets(2));
    // FyIn 到位后仍保留同一层 Opacity 包装（只是 opacity=1），不切回裸 child。
    expect(
      find.descendant(of: find.byType(FyIn), matching: find.byType(Opacity)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(FyDrive),
        matching: find.byType(ClipRect),
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });
}

class _StateProbe extends StatefulWidget {
  const _StateProbe();

  @override
  State<_StateProbe> createState() => _StateProbeState();
}

class _StateProbeState extends State<_StateProbe> {
  int count = 0;

  void bump() => setState(() => count++);

  @override
  Widget build(BuildContext context) => Text('count=$count');
}
