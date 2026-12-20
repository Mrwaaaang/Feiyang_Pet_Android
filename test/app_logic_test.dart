import 'package:feiyang_pet_android/controllers/focus_controller.dart';
import 'package:feiyang_pet_android/controllers/schedule_controller.dart';
import 'package:feiyang_pet_android/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('课表节次与容量格式化', () {
    expect(sectionRange(1, 2), '08:00–09:40');
    expect(sectionRange(5, 6), '14:00–15:40');
    expect(formatBytes(806058400), '768.7 MB');
    expect(kWeekdayLabels.length, 7);
  });

  test('课表：预置示例、查下一节课、增删改并持久化', () async {
    final schedule = ScheduleController();
    await schedule.init();
    expect(schedule.courses.length, 6);
    expect(schedule.coursesForWeekday(1).map((c) => c.name), [
      '高等数学（上）',
      '大学英语',
    ]);
    final monday7 = DateTime(2026, 12, 21, 7, 0);
    expect(schedule.nextUpcoming(monday7)?.name, '高等数学（上）');
    final monday10 = DateTime(2026, 12, 21, 10, 0);
    expect(schedule.nextUpcoming(monday10)?.name, '大学英语');
    final mondayNoon = DateTime(2026, 12, 21, 12, 0);
    expect(schedule.nextUpcoming(mondayNoon), isNull);

    const added = Course(
      id: 'custom-1',
      name: '线性代数',
      location: '江安一教 B101',
      weekday: 6,
      startSection: 3,
      endSection: 4,
      colorIndex: 2,
    );
    await schedule.addCourse(added);
    expect(schedule.coursesForWeekday(6).single.name, '线性代数');
    await schedule.updateCourse(
      added.copyWith(name: '线性代数（荣誉）', startSection: 5, endSection: 6),
    );
    expect(schedule.coursesForWeekday(6).single.name, '线性代数（荣誉）');
    expect(schedule.coursesForWeekday(6).single.timeRange, '14:00–15:40');

    final reloaded = ScheduleController();
    await reloaded.init();
    expect(reloaded.courses.length, 7);
    expect(reloaded.coursesForWeekday(6).single.location, '江安一教 B101');
    await reloaded.deleteCourse('custom-1');
    expect(reloaded.coursesForWeekday(6), isEmpty);
    reloaded.dispose();
    schedule.dispose();
  });

  test('专注：完成一轮自动进入休息并计入统计，切后台后按真实时间结算', () async {
    var now = DateTime(2026, 12, 21, 9, 0);
    final focus = FocusController(clock: () => now, useTimer: false);
    await focus.init();
    expect(focus.phase, FocusPhase.idle);
    expect(focus.remainingSeconds, 25 * 60);

    focus.setFocusMinutes(15);
    expect(focus.focusMinutes, 15);
    expect(focus.remainingSeconds, 15 * 60);
    focus.start();
    expect(focus.running, isTrue);
    expect(focus.phase, FocusPhase.focus);

    now = now.add(const Duration(minutes: 5));
    focus.tick();
    expect(focus.remainingSeconds, 10 * 60);
    focus.pause();
    expect(focus.running, isFalse);
    expect(focus.remainingSeconds, 10 * 60);
    now = now.add(const Duration(minutes: 3));
    focus.tick();
    expect(focus.remainingSeconds, 10 * 60);
    focus.resume();
    now = now.add(const Duration(minutes: 10));
    focus.tick();
    expect(focus.phase, FocusPhase.breakTime);
    expect(focus.running, isTrue);
    expect(focus.todayRounds, 1);
    expect(focus.todayFocusSeconds, 15 * 60);
    expect(focus.remainingSeconds, 5 * 60);

    now = now.add(const Duration(minutes: 5));
    focus.tick();
    expect(focus.phase, FocusPhase.idle);
    expect(focus.running, isFalse);
    expect(focus.remainingSeconds, 15 * 60);

    final reloaded = FocusController(clock: () => now, useTimer: false);
    await reloaded.init();
    expect(reloaded.todayRounds, 1);
    expect(reloaded.todayFocusSeconds, 15 * 60);
    expect(reloaded.focusMinutes, 15);
    reloaded.dispose();

    // 中途结束本轮不计入完成统计。
    focus.start();
    now = now.add(const Duration(minutes: 2));
    focus.stop();
    expect(focus.phase, FocusPhase.idle);
    expect(focus.todayRounds, 1);
    focus.dispose();
  });
}
