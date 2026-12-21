import 'package:feiyang_pet_android/controllers/schedule_controller.dart';
import 'package:feiyang_pet_android/models.dart';
import 'package:feiyang_pet_android/schedule/scheduled_course.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Course course({
    required String id,
    required String name,
    required int weekday,
    List<int> weeks = const <int>[],
    int startSection = 1,
    int endSection = 2,
  }) => Course(
    id: id,
    name: name,
    location: '江安一教',
    weekday: weekday,
    startSection: startSection,
    endSection: endSection,
    weeks: weeks,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('教学周解析/持久化：升序去重、旧数据无 weeks 仍可读', () {
    final imported = Course.fromJson({
      'id': 'imported-1',
      'name': '计算机网络',
      'location': '江安二基楼',
      'weekday': 1,
      'startSection': 3,
      'endSection': 4,
      'weeks': [16, 1, 8, 8, 0, 61, 'bad'],
    });
    expect(imported, isNotNull);
    expect(imported!.weeks, [1, 8, 16]);
    expect(imported.weeksLabel, '第 1、8、16 周');
    expect(imported.toJson()['weeks'], [1, 8, 16]);

    final legacy = Course.fromJson({
      'id': 'legacy',
      'name': '旧版手工课',
      'weekday': 2,
      'startSection': 1,
      'endSection': 2,
    });
    expect(legacy!.weeks, isEmpty);
    expect(legacy.hasTeachingWeeks, isFalse);
    expect(legacy.weeksLabel, '每周');
    expect(legacy.toJson().containsKey('weeks'), isFalse);
    // copyWith 保留教学周。
    expect(imported.copyWith(name: '计网').weeks, [1, 8, 16]);
  });

  test('开学日期→教学周（周日换周）与结课日期计算', () async {
    final controller = ScheduleController();
    await controller.init();
    // 清空示例并添加：周一 1-2 节第 1–2 周、周三 3-4 节第 1–3 周。
    await controller.replaceAllCourses([
      course(id: 'a', name: 'A', weekday: 1, weeks: const [1, 2]),
      course(id: 'b', name: 'B', weekday: 3, weeks: const [1, 2, 3],
          startSection: 3, endSection: 4),
      course(id: 'manual', name: '手工课', weekday: 1),
    ]);
    // 2026-09-07 是周一；以周日为起点，第 1 周为 09-06（周日）～09-12（周六）。
    await controller.setSemesterStartDate(DateTime(2026, 9, 7));
    expect(controller.teachingWeekFor(DateTime(2026, 9, 7)), 1);
    expect(controller.teachingWeekFor(DateTime(2026, 9, 13)), 2);
    expect(controller.teachingWeekFor(DateTime(2026, 9, 14)), 2);
    expect(controller.teachingWeekFor(DateTime(2026, 9, 21)), 3);
    expect(controller.teachingWeekFor(DateTime(2026, 9, 5)), isNull);

    expect(controller.courses.first.endDateFor(controller.semesterStartDate),
        DateTime(2026, 9, 14));
    expect(controller.courses[1].endDateFor(controller.semesterStartDate),
        DateTime(2026, 9, 23));

    // 第 2 周周一：A、手工课都还在（B 是周三的课）；第 2 周周三：B 仍在。
    expect(
      controller.coursesForDate(DateTime(2026, 9, 14)).map((c) => c.id),
      ['a', 'manual'],
    );
    expect(
      controller.coursesForDate(DateTime(2026, 9, 16)).map((c) => c.id),
      ['b'],
    );
    // 第 3 周周一：A 已在第 2 周结课，只剩手工课；周三 B 最后一次上课。
    expect(
      controller.coursesForDate(DateTime(2026, 9, 21)).map((c) => c.id),
      ['manual'],
    );
    expect(
      controller.coursesForDate(DateTime(2026, 9, 23)).map((c) => c.id),
      ['b'],
    );
    // 第 4 周：A、B 都已结课；周一只剩每周都上的手工课，周三没有课。
    expect(
      controller.coursesForDate(DateTime(2026, 9, 28)).map((c) => c.id),
      ['manual'],
    );
    expect(controller.coursesForDate(DateTime(2026, 9, 30)), isEmpty);
    // 学期开始前：带教学周的导入课程不出现；手工课仍按星期显示。
    expect(
      controller.coursesForDate(DateTime(2026, 8, 31)).map((c) => c.id),
      ['manual'],
    );
    // 课表页按星期查看仍然能看到全部课程（用于其他教学周的预览）。
    expect(controller.coursesForWeekday(1).map((c) => c.id), ['a', 'manual']);
  });

  test('下一节课/今日列表都按结课周过滤，且设置持久化', () async {
    final controller = ScheduleController();
    await controller.init();
    await controller.replaceAllCourses([
      course(id: 'ended', name: '已结课', weekday: 1, weeks: const [1]),
      course(id: 'active', name: '仍在上的课', weekday: 1,
          weeks: const [1, 2, 3], startSection: 3, endSection: 4),
      course(id: 'after', name: '已下课', weekday: 1,
          weeks: const [1, 2, 3], startSection: 1, endSection: 2),
    ]);
    await controller.setSemesterStartDate(DateTime(2026, 9, 7));
    // 第 2 周周一 09:50（第 1-2 节 09:40 已下课；第 3-4 节 10:00 尚未开始）。
    final now = DateTime(2026, 9, 14, 9, 50);
    expect(controller.coursesForDate(now).map((c) => c.id),
        isNot(contains('ended')));
    expect(controller.nextUpcoming(now)?.id, 'active');
    expect(controller.upcomingForDate(now).map((c) => c.id), ['active']);

    final restored = ScheduleController();
    await restored.init();
    expect(restored.semesterStartDate, DateTime(2026, 9, 7));
    expect(restored.nextUpcoming(now)?.id, 'active');
    expect(restored.coursesForDate(DateTime(2026, 9, 28)).map((c) => c.id),
        isEmpty);
    controller.dispose();
    restored.dispose();
  });

  test('教务导入按每条安排保留教学周，结课后不再出现在当日课表', () async {
    const scheduled = [
      ScheduledCourse(
        name: '短学期实验',
        teacher: '王老师',
        sequenceNumber: '01',
        meetings: [
          CourseMeeting(
            dayOfWeek: 1,
            startSection: 1,
            endSection: 2,
            weeks: [1, 2],
            location: '实验室',
          ),
          CourseMeeting(
            dayOfWeek: 1,
            startSection: 3,
            endSection: 4,
            weeks: [1, 2, 3],
            location: '实验室',
          ),
        ],
      ),
    ];
    final controller = ScheduleController();
    await controller.init();
    await controller.importScheduledCourses(scheduled);
    await controller.setSemesterStartDate(DateTime(2026, 9, 7));
    // 第 3 周周一：只有第二个安排（到第 3 周结课）还在；第一个安排已在第 2 周结课。
    final courses = controller.coursesForDate(DateTime(2026, 9, 21));
    expect(courses, hasLength(1));
    expect(courses.single.startSection, 3);
    expect(courses.single.weeks, [1, 2, 3]);
    expect(courses.single.endDateFor(controller.semesterStartDate),
        DateTime(2026, 9, 21));
    // 未设置开学日期时仍保留“按星期显示”的兼容回退。
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final legacy = ScheduleController();
    await legacy.init();
    await legacy.importScheduledCourses(scheduled);
    expect(legacy.coursesForDate(DateTime(2026, 9, 21)), hasLength(2));
    controller.dispose();
    legacy.dispose();
  });
}
