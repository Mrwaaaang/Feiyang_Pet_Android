import 'dart:convert';
import 'dart:typed_data';

/// 十二节课的起止时间（与桌面版/川大江安常用节次一致，可在课表页查看）。
const List<String> kSectionStarts = [
  '08:00',
  '08:55',
  '10:00',
  '10:55',
  '14:00',
  '14:55',
  '16:00',
  '16:55',
  '19:00',
  '19:55',
  '20:50',
  '21:45',
];

const List<String> kSectionEnds = [
  '08:45',
  '09:40',
  '10:45',
  '11:40',
  '14:45',
  '15:40',
  '16:45',
  '17:40',
  '19:45',
  '20:40',
  '21:35',
  '22:30',
];

const List<String> kWeekdayLabels = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
const List<String> kWeekdayShort = ['一', '二', '三', '四', '五', '六', '日'];

String sectionRange(int startSection, int endSection) {
  final s = (startSection - 1).clamp(0, 11);
  final e = (endSection - 1).clamp(0, 11);
  return '${kSectionStarts[s]}–${kSectionEnds[e]}';
}

int minutesOfHhmm(String value) {
  final parts = value.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}

int sectionStartMinutes(int section) =>
    minutesOfHhmm(kSectionStarts[(section - 1).clamp(0, 11)]);

int sectionEndMinutes(int section) =>
    minutesOfHhmm(kSectionEnds[(section - 1).clamp(0, 11)]);

/// 一门课程；weekday 1=周一 … 7=周日，节次 1..12。
class Course {
  const Course({
    required this.id,
    required this.name,
    required this.location,
    this.teacher = '',
    required this.weekday,
    required this.startSection,
    required this.endSection,
    this.colorIndex = 0,
    this.weeks = const <int>[],
  });

  final String id;
  final String name;
  final String location;
  final String teacher;
  final int weekday;
  final int startSection;
  final int endSection;
  final int colorIndex;

  /// 上课教学周（来自教务导入，升序去重）。空列表表示「每周都上」：
  /// 手工添加/示例课程和旧版本保存的课程没有教学周信息，保持原有按星期显示行为。
  final List<int> weeks;

  bool get hasTeachingWeeks => weeks.isNotEmpty;

  int? get firstWeek => hasTeachingWeeks ? weeks.first : null;
  int? get lastWeek => hasTeachingWeeks ? weeks.last : null;

  /// 例如「第 1–8 周」「第 1、3、5 周」；用于课表卡片与详情说明。
  String get weeksLabel {
    if (weeks.isEmpty) return '每周';
    final sorted = weeks.toSet().toList()..sort();
    final parts = <String>[];
    var start = sorted.first;
    var prev = sorted.first;
    for (var i = 1; i < sorted.length; i++) {
      final w = sorted[i];
      if (w == prev + 1) {
        prev = w;
        continue;
      }
      parts.add(start == prev ? '$start' : '$start–$prev');
      start = w;
      prev = w;
    }
    parts.add(start == prev ? '$start' : '$start–$prev');
    return '第 ${parts.join('、')} 周';
  }

  /// 按学期开始日期推算本门课的结课日期（最后一次上课的日期）。
  ///
  /// 与桌面版一致，教学周以周日为起点（周日换周）：开学日期所在周为第 1 周。
  /// 没有教学周或尚未设置开学日期时返回 null。
  DateTime? endDateFor(DateTime? semesterStartDate) {
    if (semesterStartDate == null || weeks.isEmpty) return null;
    final startDay = DateTime(
      semesterStartDate.year,
      semesterStartDate.month,
      semesterStartDate.day,
    );
    final anchor = startDay.subtract(Duration(days: startDay.weekday % 7));
    final dayOffset = weekday == 7 ? 0 : weekday;
    return anchor.add(Duration(days: (lastWeek! - 1) * 7 + dayOffset));
  }

  String get timeRange => sectionRange(startSection, endSection);
  String get sectionLabel => '第 $startSection–$endSection 节';

  Course copyWith({
    String? id,
    String? name,
    String? location,
    String? teacher,
    int? weekday,
    int? startSection,
    int? endSection,
    int? colorIndex,
    List<int>? weeks,
  }) => Course(
    id: id ?? this.id,
    name: name ?? this.name,
    location: location ?? this.location,
    teacher: teacher ?? this.teacher,
    weekday: weekday ?? this.weekday,
    startSection: startSection ?? this.startSection,
    endSection: endSection ?? this.endSection,
    colorIndex: colorIndex ?? this.colorIndex,
    weeks: weeks ?? this.weeks,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'location': location,
    'teacher': teacher,
    'weekday': weekday,
    'startSection': startSection,
    'endSection': endSection,
    'colorIndex': colorIndex,
    if (weeks.isNotEmpty) 'weeks': weeks,
  };

  static Course? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final weekday = raw['weekday'];
    final start = raw['startSection'];
    final end = raw['endSection'];
    if (id is! String ||
        name is! String ||
        weekday is! num ||
        start is! num ||
        end is! num) {
      return null;
    }
    final wd = weekday.toInt().clamp(1, 7);
    final s = start.toInt().clamp(1, 12);
    final e = end.toInt().clamp(s, 12);
    final rawWeeks = raw['weeks'];
    final weeks = <int>{};
    if (rawWeeks is List) {
      for (final item in rawWeeks) {
        if (item is num) {
          final week = item.toInt();
          if (week >= 1 && week <= 60) weeks.add(week);
        }
      }
    }
    final sortedWeeks = weeks.toList()..sort();
    return Course(
      id: id,
      name: name,
      location: raw['location'] is String ? raw['location'] as String : '',
      teacher: raw['teacher'] is String ? raw['teacher'] as String : '',
      weekday: wd,
      startSection: s,
      endSection: e,
      colorIndex: raw['colorIndex'] is num
          ? (raw['colorIndex'] as num).toInt().clamp(0, 5)
          : 0,
      weeks: List<int>.unmodifiable(sortedWeeks),
    );
  }

  static List<Course> decodeList(String? jsonText) {
    if (jsonText == null || jsonText.isEmpty) return const [];
    try {
      final decoded = jsonDecode(jsonText);
      if (decoded is! List) return const [];
      return [for (final item in decoded) ?Course.fromJson(item)];
    } catch (_) {
      return const [];
    }
  }
}

/// 对话气泡。streaming 为 true 时正在逐字增长；meta 为结束后的用时/状态。
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.fromUser,
    required this.text,
    this.meta,
    this.streaming = false,
    this.imageBytes,
    this.imageName,
  });

  final int id;
  final bool fromUser;
  final String text;
  final String? meta;
  final bool streaming;

  /// 用户消息附带的图片（已缩放为 JPEG）；助手消息为 null。
  final Uint8List? imageBytes;
  final String? imageName;

  ChatMessage copyWith({
    String? text,
    String? meta,
    bool? streaming,
    Uint8List? imageBytes,
    String? imageName,
  }) => ChatMessage(
    id: id,
    fromUser: fromUser,
    text: text ?? this.text,
    meta: meta ?? this.meta,
    streaming: streaming ?? this.streaming,
    imageBytes: imageBytes ?? this.imageBytes,
    imageName: imageName ?? this.imageName,
  );
}

enum FocusPhase { idle, focus, breakTime }

/// 把字节数格式化成易读大小。
String formatBytes(num bytes) {
  if (bytes < 1024) return '${bytes.toInt()} B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}
