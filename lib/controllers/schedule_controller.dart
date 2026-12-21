import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import '../schedule/scheduled_course.dart';

/// 离线课表：首次给出一份示例课表，用户可增删改并按星期查看。
class ScheduleController extends ChangeNotifier {
  static const _prefsKey = 'schedule.courses.v1';
  static const _kSemesterStartDate = 'schedule.semesterStartDate';

  List<Course> _courses = const [];
  DateTime? _semesterStartDate;
  SharedPreferences? _prefs;
  bool _loaded = false;
  bool _disposed = false;

  List<Course> get courses => List.unmodifiable(_courses);
  DateTime? get semesterStartDate => _semesterStartDate;
  bool get loaded => _loaded;

  static List<Course> sampleCourses() => const [
    Course(
      id: 'sample-1',
      name: '高等数学（上）',
      location: '江安一教 A101',
      teacher: '王老师',
      weekday: 1,
      startSection: 1,
      endSection: 2,
      colorIndex: 0,
    ),
    Course(
      id: 'sample-2',
      name: '大学英语',
      location: '江安综合楼 B203',
      teacher: '李老师',
      weekday: 1,
      startSection: 3,
      endSection: 4,
      colorIndex: 3,
    ),
    Course(
      id: 'sample-3',
      name: '计算机程序设计',
      location: '江安二基楼 C302',
      teacher: '陈老师',
      weekday: 2,
      startSection: 5,
      endSection: 6,
      colorIndex: 2,
    ),
    Course(
      id: 'sample-4',
      name: '大学物理',
      location: '江安一教 A202',
      teacher: '周老师',
      weekday: 3,
      startSection: 3,
      endSection: 4,
      colorIndex: 1,
    ),
    Course(
      id: 'sample-5',
      name: '体育（羽毛球）',
      location: '江安体育馆',
      teacher: '刘老师',
      weekday: 4,
      startSection: 7,
      endSection: 8,
      colorIndex: 4,
    ),
    Course(
      id: 'sample-6',
      name: '形势与政策',
      location: '江安综合楼 C101',
      teacher: '张老师',
      weekday: 5,
      startSection: 1,
      endSection: 2,
      colorIndex: 5,
    ),
  ];

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_prefsKey);
    if (raw == null) {
      _courses = List<Course>.of(sampleCourses());
      await _save();
    } else {
      _courses = List<Course>.of(Course.decodeList(raw));
    }
    final storedStartDate = _prefs!.getString(_kSemesterStartDate);
    if (storedStartDate != null) {
      final parsed = DateTime.tryParse(storedStartDate);
      if (parsed != null) {
        _semesterStartDate = DateTime(parsed.year, parsed.month, parsed.day);
      }
    }
    _loaded = true;
    _notify();
  }

  /// 设置学期开始日期（用于把日期换算为教学周，进而按结课周筛选当日课表）。
  Future<void> setSemesterStartDate(DateTime date) async {
    final day = DateTime(date.year, date.month, date.day);
    _semesterStartDate = day;
    _notify();
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.setString(
      _kSemesterStartDate,
      '${day.year.toString().padLeft(4, '0')}-'
          '${day.month.toString().padLeft(2, '0')}-'
          '${day.day.toString().padLeft(2, '0')}',
    );
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _save() async {
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.setString(
      _prefsKey,
      jsonEncode([for (final course in _courses) course.toJson()]),
    );
  }

  List<Course> _sortedCourses(Iterable<Course> source) {
    final result = source.toList()
      ..sort((a, b) {
        final byStart = a.startSection.compareTo(b.startSection);
        return byStart != 0 ? byStart : a.name.compareTo(b.name);
      });
    return result;
  }

  /// 某星期的全部课程（不做教学周过滤；课表页/设置页展示用）。
  List<Course> coursesForWeekday(int weekday) {
    return _sortedCourses(_courses.where((c) => c.weekday == weekday));
  }

  /// 给定日期所在的教学周（与桌面版一致：开学日期所在周为第 1 周，周日换周）。
  ///
  /// 尚未设置开学日期或日期早于第 1 周时返回 null。
  int? teachingWeekFor(DateTime date) {
    final start = _semesterStartDate;
    if (start == null) return null;
    final anchor = start.subtract(Duration(days: start.weekday % 7));
    final target = DateTime(date.year, date.month, date.day);
    final days = target.difference(anchor).inDays;
    if (days < 0) return null;
    return days ~/ 7 + 1;
  }

  /// 课程在 [date] 当天是否仍然开设（按教务导入的结课周筛选）。
  ///
  /// - 手工/示例课程没有教学周（[Course.weeks] 为空）：每周都上；
  /// - 导入课程带教学周：设置了开学日期后，仅在该日期对应教学周在
  ///   [Course.weeks] 内时显示；结课周之后的日期不再出现；
  /// - 尚未设置开学日期或旧数据没有教学周时，回退为按星期显示（页面会提示设置开学日期）。
  bool isCourseActiveOn(Course course, DateTime date) {
    if (!course.hasTeachingWeeks) return true;
    if (_semesterStartDate == null) return true;
    final week = teachingWeekFor(date);
    return week != null && course.weeks.contains(week);
  }

  /// 某一天（当日）实际要上的课：按星期 + 教学周/结课时间过滤，并按开始节次排序。
  List<Course> coursesForDate(DateTime time) {
    return _sortedCourses(
      _courses.where(
        (c) => c.weekday == time.weekday && isCourseActiveOn(c, time),
      ),
    );
  }

  /// 今天还没结束的课程（按开始节次排序）。
  List<Course> upcomingForDate(DateTime time) {
    final current = time.hour * 60 + time.minute;
    return coursesForDate(time)
        .where((c) => sectionEndMinutes(c.endSection) > current)
        .toList();
  }

  /// 今天最近的一节未结束课程；没有则返回 null。
  Course? nextUpcoming(DateTime time) {
    final list = upcomingForDate(time);
    return list.isEmpty ? null : list.first;
  }

  Future<void> addCourse(Course course) async {
    _courses = [..._courses, course];
    _notify();
    await _save();
  }

  Future<void> updateCourse(Course course) async {
    _courses = [
      for (final item in _courses) item.id == course.id ? course : item,
    ];
    _notify();
    await _save();
  }

  Future<void> deleteCourse(String id) async {
    _courses = _courses.where((item) => item.id != id).toList();
    _notify();
    await _save();
  }

  Future<void> restoreSamples() async {
    _courses = List<Course>.of(sampleCourses());
    _notify();
    await _save();
  }

  /// 把桌面版 `ScheduledCourse`（教务 xkxx 格式）转换为随身版课表条目。
  /// 每一条「星期 + 节次 + 地点」的上课安排转为一条可编辑的 Course；
  /// 同名课程共用颜色；保留每条安排的教学周（决定开课/结课时间）。
  static List<Course> coursesFromScheduled(List<ScheduledCourse> imported) {
    final result = <Course>[];
    var serial = 0;
    final stamp = DateTime.now().microsecondsSinceEpoch;
    for (final course in imported) {
      if (course.name.trim().isEmpty) continue;
      final colorIndex =
          course.name.codeUnits.fold<int>(0, (sum, unit) => sum + unit) % 6;
      for (final meeting in course.meetings) {
        if (meeting.dayOfWeek < 1 || meeting.dayOfWeek > 7) {
          throw FormatException('课程「${course.name}」的星期数据无效。');
        }
        if (meeting.startSection < 1 ||
            meeting.startSection > kSectionStarts.length ||
            meeting.endSection < meeting.startSection ||
            meeting.endSection > kSectionEnds.length) {
          throw FormatException(
            '课程「${course.name}」的上课节次（${meeting.startSection}–'
            '${meeting.endSection}）超出随身版课表支持的 '
            '${kSectionStarts.length} 节范围。',
          );
        }
        result.add(
          Course(
            id: 'imported-$stamp-${serial++}',
            name: course.name.trim(),
            location: meeting.location.trim(),
            teacher: course.teacher.trim(),
            weekday: meeting.dayOfWeek,
            startSection: meeting.startSection,
            endSection: meeting.endSection,
            colorIndex: colorIndex,
            weeks: List<int>.unmodifiable(
              (meeting.weeks.where((w) => w >= 1 && w <= 60).toSet().toList()
                ..sort()),
            ),
          ),
        );
      }
    }
    if (result.isEmpty) {
      throw const FormatException('没有可导入的上课安排。');
    }
    return result;
  }

  /// 用导入的教务课表替换本机课表，返回生成的课表条目数。
  Future<int> importScheduledCourses(List<ScheduledCourse> imported) async {
    final converted = coursesFromScheduled(imported);
    _courses = converted;
    _notify();
    await _save();
    return converted.length;
  }

  Future<void> replaceAllCourses(List<Course> courses) async {
    _courses = List<Course>.of(courses);
    _notify();
    await _save();
  }

  /// 新建课程的 id：基于当前时间戳与随机数，足够在本机唯一。
  String newCourseId() {
    final random = math.Random();
    return 'c-${DateTime.now().microsecondsSinceEpoch}-${random.nextInt(9999)}';
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
