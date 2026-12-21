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
    await tester.tap(find.text('第二段'));
    await tester.pump();
    expect(selected, 1);
    await tester.pump(const Duration(milliseconds: 350));
    final offsets = tester
        .widgetList<Transform>(
          find.descendant(
            of: find.byType(FySegmented),
            matching: find.byType(Transform),
          ),
        )
        .map((widget) => widget.transform.storage[12])
        .toList();
    expect(offsets.any((dx) => dx > 100), isTrue);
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
