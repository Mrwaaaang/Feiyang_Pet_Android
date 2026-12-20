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
  });

  final String id;
  final String name;
  final String location;
  final String teacher;
  final int weekday;
  final int startSection;
  final int endSection;
  final int colorIndex;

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
  }) => Course(
    id: id ?? this.id,
    name: name ?? this.name,
    location: location ?? this.location,
    teacher: teacher ?? this.teacher,
    weekday: weekday ?? this.weekday,
    startSection: startSection ?? this.startSection,
    endSection: endSection ?? this.endSection,
    colorIndex: colorIndex ?? this.colorIndex,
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
