import 'package:feiyang_pet_android/controllers/schedule_controller.dart';
import 'package:feiyang_pet_android/schedule/jwxt_schedule_parser.dart';
import 'package:feiyang_pet_android/schedule/scheduled_course.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const source = '''
{
  "xkxx": [
    {
      "course-1": {
        "courseName": "高等数学",
        "id": {"coureSequenceNumber": "01"},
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

  test('桌面 JwxtScheduleParser：解析课程、周位串、节次和教务字段拼写', () {
    final courses = JwxtScheduleParser.parse(source);
    expect(courses, hasLength(2));
    final math = courses.first;
    expect(math.name, '高等数学');
    expect(math.sequenceNumber, '01');
    expect(math.teacher, '张三');
    expect(math.meetings, hasLength(2));
    expect(math.meetings.first.weeks, [1, 3, 5]);
    expect(math.meetings.first.startSection, 3);
    expect(math.meetings.first.endSection, 4);
    expect(math.meetings.first.location, '江安校区 江安一教 A101');
  });

  test('拒绝不完整或无效的教务数据', () {
    expect(
      () => JwxtScheduleParser.parse('not json'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => JwxtScheduleParser.parse('{"xkxx": []}'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => JwxtScheduleParser.parse('''
{
  "xkxx": [
    {
      "course-1": {
        "courseName": "课程",
        "timeAndPlaceList": [{
          "classDay": 8,
          "classSessions": 1,
          "continuingSession": 2,
          "classWeek": "101"
        }]
      }
    }
  ]
}
'''),
      throwsA(isA<FormatException>()),
    );
  });

  test('教务课程转换为随身版课表并替换、持久化', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final controller = ScheduleController();
    await controller.init();
    expect(controller.courses, hasLength(6));

    final imported = JwxtScheduleParser.parse(source);
    final converted = ScheduleController.coursesFromScheduled(imported);
    // 高等数学 2 个上课安排 + 线性代数 1 个 = 3 条移动端课表条目。
    expect(converted, hasLength(3));
    expect(converted[0].name, '高等数学');
    expect(converted[0].weekday, 1);
    expect(converted[0].startSection, 3);
    expect(converted[0].endSection, 4);
    expect(converted[0].teacher, '张三');
    expect(converted[0].location, '江安校区 江安一教 A101');
    // 教学周不再丢失：高等数学第一次安排在第 1/3/5 周，第二次安排在第 1/3 周。
    expect(converted[0].weeks, [1, 3, 5]);
    expect(converted[0].weeksLabel, '第 1、3、5 周');
    expect(converted[1].weekday, 3);
    expect(converted[1].weeks, [1, 3]);
    expect(converted[2].name, '线性代数');
    expect(converted[2].weekday, 2);
    expect(converted[2].startSection, 5);
    expect(converted[2].endSection, 6);
    expect(converted[2].location, isEmpty);
    expect(converted[2].weeks, [1, 2, 3]);
    // 同一门课的不同上课安排使用相同颜色。
    expect(converted[0].colorIndex, converted[1].colorIndex);
    // id 唯一。
    expect(converted.map((e) => e.id).toSet(), hasLength(3));

    final count = await controller.importScheduledCourses(imported);
    expect(count, 3);
    expect(controller.courses, hasLength(3));
    expect(controller.coursesForWeekday(1).single.name, '高等数学');

    final restored = ScheduleController();
    await restored.init();
    expect(restored.courses, hasLength(3));
    expect(restored.coursesForWeekday(3).single.location, '江安校区 江安一教 B202');
    expect(restored.courses.first.weeks, [1, 3, 5]);
    controller.dispose();
    restored.dispose();
  });

  test('超出随身版 1–12 节课表范围的教务安排给出明确提示', () {
    const scheduled = [
      ScheduledCourse(
        name: '晚间实验',
        teacher: '王老师',
        sequenceNumber: '03',
        meetings: [
          CourseMeeting(
            dayOfWeek: 4,
            startSection: 12,
            endSection: 13,
            weeks: [1],
            location: '实验室',
          ),
        ],
      ),
    ];
    expect(
      () => ScheduleController.coursesFromScheduled(scheduled),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('超出随身版课表支持的 12 节范围'),
        ),
      ),
    );
  });
}
