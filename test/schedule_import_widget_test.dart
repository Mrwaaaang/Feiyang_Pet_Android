import 'package:feiyang_pet_android/app_theme.dart';
import 'package:feiyang_pet_android/controllers/schedule_controller.dart';
import 'package:feiyang_pet_android/fy/fy.dart';
import 'package:feiyang_pet_android/pages/schedule_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _sampleJson = '''
{
  "xkxx": [
    {
      "course-1": {
        "courseName": "高等数学",
        "attendClassTeacher": "张三",
        "timeAndPlaceList": [
          {
            "classDay": 1,
            "classSessions": 3,
            "continuingSession": 2,
            "teachingBuildingName": "江安一教",
            "classroomName": "A101",
            "campusName": "江安校区",
            "classWeek": "10101"
          },
          {
            "classDay": 3,
            "classSessions": 1,
            "continuingSession": 2,
            "teachingBuildingName": "江安一教",
            "classroomName": "B202",
            "campusName": "江安校区",
            "classWeek": "101"
          }
        ]
      }
    },
    {
      "course-2": {
        "courseName": "线性代数",
        "attendClassTeacher": "李老师",
        "timeAndPlaceList": [
          {
            "classDay": 2,
            "classSessions": 5,
            "continuingSession": 2,
            "classWeek": "111"
          }
        ]
      }
    }
  ]
}
''';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('课表导入面板：在线教务入口 + JSON 粘贴校验预览并替换课表', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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
    expect(find.text('导入'), findsOneWidget);
    await tester.tap(find.text('导入'));
    await tester.pumpAndSettle();
    expect(find.text('导入教务课表'), findsOneWidget);
    expect(find.text('在线教务'), findsOneWidget);
    expect(find.text('JSON 粘贴'), findsOneWidget);
    // 默认是在线教务：包含统一认证学号/密码与登录按钮，但不保存密码。
    expect(find.text('统一认证学号'), findsOneWidget);
    expect(find.text('统一认证密码'), findsOneWidget);
    expect(find.text('登录并获取学期'), findsOneWidget);
    expect(find.textContaining('不保存在手机'), findsOneWidget);

    await tester.tap(find.text('JSON 粘贴'));
    await tester.pumpAndSettle();
    expect(find.textContaining('选课管理 → 本学期课表'), findsOneWidget);
    expect(find.text('从剪贴板粘贴'), findsOneWidget);
    expect(find.text('校验并预览'), findsOneWidget);

    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.hintText == '在此粘贴包含 xkxx 的 JSON',
      ),
      _sampleJson,
    );
    await tester.tap(find.text('校验并预览'));
    await tester.pumpAndSettle();
    expect(find.text('预览 · 2 门课程'), findsOneWidget);
    expect(find.text('3 条安排'), findsOneWidget);
    expect(find.text('高等数学'), findsOneWidget);
    expect(find.text('线性代数'), findsOneWidget);
    expect(find.text('校验通过：2 门课程，将生成 3 条课表安排。'), findsOneWidget);

    await tester.tap(find.text('保存导入'));
    await tester.pumpAndSettle();
    expect(find.text('替换当前课表？'), findsOneWidget);
    await tester.tap(find.text('替换'));
    await tester.pumpAndSettle();

    expect(schedule.courses, hasLength(3));
    expect(schedule.coursesForWeekday(1).single.name, '高等数学');
    expect(schedule.coursesForWeekday(3).single.location, '江安校区 江安一教 B202');
    expect(find.textContaining('已导入 3 条课表安排'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('JSON 校验失败时给出桌面同款格式提示且不能保存', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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
    await tester.tap(find.text('导入'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('JSON 粘贴'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'not json');
    await tester.tap(find.text('校验并预览'));
    await tester.pumpAndSettle();
    expect(find.text('校验失败：内容不是有效的 JSON。'), findsOneWidget);
    expect(schedule.courses, hasLength(6), reason: '校验失败不应改动现有课表');
    final save = tester.widget<FyButton>(
      find.ancestor(of: find.text('保存导入'), matching: find.byType(FyButton)),
    );
    expect(save.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });
}
