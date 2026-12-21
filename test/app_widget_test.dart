import 'dart:io';

import 'package:feiyang_pet_android/app_theme.dart';
import 'package:feiyang_pet_android/controllers/chat_controller.dart';
import 'package:feiyang_pet_android/controllers/focus_controller.dart';
import 'package:feiyang_pet_android/controllers/schedule_controller.dart';
import 'package:feiyang_pet_android/fy/fy.dart';
import 'package:feiyang_pet_android/main.dart';
import 'package:feiyang_pet_android/pages/chat_page.dart';
import 'package:feiyang_pet_android/pages/focus_page.dart';
import 'package:feiyang_pet_android/pages/schedule_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.root);
  final String root;

  @override
  Future<String?> getApplicationSupportPath() async => root;
}

void main() {
  late Directory root;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    root = Directory.systemTemp.createTempSync('fy_mobile_test_');
    PathProviderPlatform.instance = _FakePathProvider(root.path);
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  testWidgets('手机壳应用启动并展示今日页和底部导航', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const FeiyangMobileApp());
    await tester.pump();
    // ChatController.init 会创建真实的应用私有目录，testWidgets 的 fake async
    // 需要用 runAsync 等待这类真实 I/O 完成。
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      if (find.text('飞扬娘').evaluate().isNotEmpty) break;
    }

    expect(find.text('飞扬娘'), findsOneWidget);
    expect(find.text('快捷开始'), findsOneWidget);
    expect(find.text('今日课程'), findsOneWidget);
    expect(find.text('今日'), findsOneWidget);
    expect(find.text('聊天'), findsOneWidget);
    expect(find.text('专注'), findsOneWidget);
    expect(find.text('课表'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('我的'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('软件更新'), findsOneWidget);
    expect(find.text('当前 v1.3.1（build 5）'), findsOneWidget);
    expect(find.text('与桌面版同地址'), findsOneWidget);
    expect(find.textContaining('feiyangup.misakamikoto.com.cn'), findsWidgets);
    expect(find.text('检查更新'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('聊天页空状态提示下载本地模型并打开模型面板', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final prefs = await SharedPreferences.getInstance();
    final chat = ChatController();
    await tester.runAsync(chat.init);
    addTearDown(chat.dispose);
    expect(prefs.getString('chat.modelPath'), isNull);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildFyTheme(),
        home: Scaffold(body: ChatPage(chat: chat)),
      ),
    );
    await tester.pump();
    expect(find.text('把飞扬娘装进口袋'), findsOneWidget);
    expect(find.textContaining('下载 Gemma 3 1B'), findsOneWidget);
    expect(find.text('导入 GGUF'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('专注页可开始计时并暂停，课表页可切换星期', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final focus = FocusController(useTimer: false);
    await focus.init();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFyTheme(),
        home: Scaffold(body: FocusPage(focus: focus)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('准备开始'), findsOneWidget);
    await tester.tap(find.text('开始专注'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(focus.running, isTrue);
    expect(find.text('专注中'), findsOneWidget);
    await tester.tap(find.text('暂停一下'));
    await tester.pump();
    expect(focus.running, isFalse);
    expect(focus.phase.name, 'focus');

    final schedule = ScheduleController();
    await schedule.init();
    addTearDown(schedule.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFyTheme(),
        home: Scaffold(body: SchedulePage(schedule: schedule)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('添加'), findsOneWidget);
    await tester.tap(find.text('二').first);
    await tester.pump();
    expect(find.text('计算机程序设计'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('切换底部标签不重建页面：课表选中星期在切换后仍然保留', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const FeiyangMobileApp());
    await tester.pump();
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      if (find.text('飞扬娘').evaluate().isNotEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 1000));
    final tabs = find.byType(FyTabBar);
    Finder tab(String label) =>
        find.descendant(of: tabs, matching: find.text(label));

    await tester.tap(tab('课表'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull, reason: '切换到课表后');
    await tester.tap(find.text('二').first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('计算机程序设计'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: '切换到周二后');

    await tester.tap(tab('今日'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: '切换到今日后');
    await tester.tap(tab('课表'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull, reason: '切回课表后');
    // 修复前标签切换会把整棵 IndexedStack 重建，课表回到今天（周一），
    // 周二课程消失；修复后 SchedulePage 的 _weekday 保持为 2。
    expect(find.text('计算机程序设计'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
