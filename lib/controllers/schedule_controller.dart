import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

/// 离线课表：首次给出一份示例课表，用户可增删改并按星期查看。
class ScheduleController extends ChangeNotifier {
  static const _prefsKey = 'schedule.courses.v1';

  List<Course> _courses = const [];
  SharedPreferences? _prefs;
  bool _loaded = false;
  bool _disposed = false;

  List<Course> get courses => List.unmodifiable(_courses);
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
    _loaded = true;
    _notify();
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

  List<Course> coursesForWeekday(int weekday) {
    final result = _courses.where((c) => c.weekday == weekday).toList()
      ..sort((a, b) {
        final byStart = a.startSection.compareTo(b.startSection);
        return byStart != 0 ? byStart : a.name.compareTo(b.name);
      });
    return result;
  }

  List<Course> coursesForDate(DateTime time) => coursesForWeekday(time.weekday);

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
