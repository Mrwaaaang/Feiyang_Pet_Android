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

    // FySegmented 的 FySlidingSelector：滑块 280ms 从左侧移到右侧。
    await tester.tap(find.text('第二段'));
    await tester.pump();
    expect(selected, 1);
    await tester.pump(const Duration(milliseconds: 350));
    final slider = tester.widget<AnimatedPositioned>(
      find.descendant(
        of: find.byType(FySegmented),
        matching: find.byType(AnimatedPositioned),
      ),
    );
    expect(slider.left, greaterThan(100));
    expect(find.text('第二段'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
