import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../app_theme.dart';
import '../controllers/schedule_controller.dart';
import '../fy/fy.dart';
import '../models.dart';
import '../schedule_import_sheet.dart';
import '../widgets.dart';

const List<Color> _courseColors = [
  FyColors.accentWarm,
  FyColors.info,
  FyColors.work,
  FyColors.ok,
  FyColors.warn,
  FyColors.gray,
];

class SchedulePage extends StatefulWidget {
  const SchedulePage({super.key, required this.schedule});

  final ScheduleController schedule;

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  late int _weekday;
  bool _initialized = false;

  ScheduleController get schedule => widget.schedule;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _weekday = DateTime.now().weekday;
      _initialized = true;
    }
  }

  Future<void> _openEditor({Course? course}) async {
    final result = await showModalBottomSheet<_EditorResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: FyColors.panel,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      shape: const FyCutBorder(topLeft: Fy.cutLarge),
      clipBehavior: Clip.antiAlias,
      builder: (_) => _CourseEditor(
        schedule: schedule,
        course: course,
        initialWeekday: _weekday,
      ),
    );
    if (result == null || !mounted) return;
    if (result.delete && course != null) {
      final confirmed = await showFyConfirm(
        context,
        title: '删除这门课？',
        en: 'DELETE COURSE',
        body: '将从本机课表中移除「${course.name}」，此操作不可撤销。',
        confirmText: '删除',
        cancelText: '取消',
        danger: true,
      );
      if (confirmed == true) {
        await schedule.deleteCourse(course.id);
      }
      return;
    }
    final saved = result.course;
    if (saved == null) return;
    if (course == null) {
      await schedule.addCourse(saved);
    } else {
      await schedule.updateCourse(saved);
    }
    setState(() => _weekday = saved.weekday);
  }

  Future<void> _restoreSamples() async {
    final confirmed = await showFyConfirm(
      context,
      title: '恢复示例课表？',
      en: 'RESTORE SAMPLE',
      body: '会替换当前课表为 6 门示例课程，你添加的课程将被清除。',
      confirmText: '恢复示例',
      cancelText: '取消',
      danger: true,
    );
    if (confirmed == true) await schedule.restoreSamples();
  }

  Future<void> _openImport() async {
    final count = await showScheduleImportSheet(context, schedule: schedule);
    if (count == null || !mounted) return;
    setState(() => _weekday = DateTime.now().weekday);
    showFyToast(
      context,
      schedule.semesterStartDate == null
          ? '已导入 $count 条课表安排；请设置开学日期，按结课时间显示当日课表。'
          : '已导入 $count 条课表安排，保存在本机。',
      tone: FyTone.ok,
      bottomOffset: 92,
    );
  }

  Future<void> _pickSemesterStartDate(DateTime now) async {
    final current = schedule.semesterStartDate;
    final picked = await showFyDatePicker(
      context,
      initial: current ?? now,
      first: DateTime(now.year - 2),
      last: DateTime(now.year + 2, 12, 31),
    );
    if (picked == null || !mounted) return;
    await schedule.setSemesterStartDate(picked);
    if (!mounted) return;
    showFyToast(
      context,
      '开学日期已设为 ${picked.year}年${picked.month}月${picked.day}日，将按教学周/结课时间显示当日课表。',
      tone: FyTone.ok,
      bottomOffset: 92,
    );
  }

  String? _courseMeta(Course course) {
    if (!course.hasTeachingWeeks) return null;
    final end = course.endDateFor(schedule.semesterStartDate);
    return '${course.weeksLabel}${end == null ? '' : ' · 结课 ${end.month}月${end.day}日'}';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: schedule,
      builder: (context, _) {
        final now = DateTime.now();
        final monday = DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(Duration(days: now.weekday - 1));
        final selectedDate = monday.add(Duration(days: _weekday - 1));
        final courses = schedule.coursesForDate(selectedDate);
        final currentMinutes = now.hour * 60 + now.minute;
        final startDate = schedule.semesterStartDate;
        final teachingWeek = schedule.teachingWeekFor(now);
        final hasImportedWeeks = schedule.courses.any(
          (course) => course.hasTeachingWeeks,
        );
        final startDateLabel = startDate == null
            ? ''
            : '${startDate.year}年${startDate.month}月${startDate.day}日';
        return FyPageBody(
          title: '课表',
          subtitle: 'SCHEDULE',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FyButton(
                '导入',
                kind: FyButtonKind.ghost,
                icon: Icons.file_download_outlined,
                onPressed: _openImport,
              ),
              const SizedBox(width: 6),
              FyButton(
                '添加',
                icon: Icons.add_rounded,
                onPressed: () => _openEditor(),
              ),
            ],
          ),
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: FyColors.panel2,
                border: Border.all(color: FyColors.rule),
              ),
              child: SizedBox(
                height: 58,
                child: FySlidingSelector(
                  count: 7,
                  current: _weekday - 1,
                  inset: 3,
                  onSelect: (i) {
                    if (i + 1 == _weekday) return;
                    HapticFeedback.selectionClick();
                    setState(() => _weekday = i + 1);
                  },
                  itemBuilder: (context, i) {
                    final day = i + 1;
                    final on = day == _weekday;
                    final today = now.weekday == day;
                    return TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: on ? 1.0 : 0.0,
                        end: on ? 1.0 : 0.0,
                      ),
                      duration: Fy.d(context, Fy.wipe),
                      curve: Fy.ease,
                      builder: (context, v, _) => Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            kWeekdayShort[i],
                            style: FyType.body(
                              11,
                              color: Color.lerp(
                                FyColors.gray,
                                FyColors.onAccent,
                                v,
                              )!,
                              weight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${monday.add(Duration(days: i)).day}',
                            style: FyType.display(
                              17,
                              color: Color.lerp(
                                FyColors.ink,
                                FyColors.onAccent,
                                v,
                              )!,
                              weight: FontWeight.w700,
                              height: 1.05,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            today ? 'TODAY' : ' ',
                            style: FyType.mono(
                              6.5,
                              color: Color.lerp(
                                FyColors.accentInk,
                                FyColors.onAccent,
                                v,
                              )!,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            FyNotice(
              startDate == null
                  ? hasImportedWeeks
                        ? '已导入教学周：设置开学日期后，将按结课时间只显示当日仍在上的课程。'
                        : '设置开学日期后，可按教学周与结课时间显示当日课表。'
                  : teachingWeek == null
                  ? '开学日期：$startDateLabel · 尚未到第 1 教学周。'
                  : '开学日期：$startDateLabel · 当前第 $teachingWeek 教学周（周日换周）· 已按结课时间筛选当日课表。',
              tone: startDate == null && hasImportedWeeks
                  ? FyTone.warn
                  : FyTone.info,
              actionLabel: startDate == null ? '设置' : '修改',
              onTap: () => _pickSemesterStartDate(now),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  '${selectedDate.month}月${selectedDate.day}日 · ${kWeekdayLabels[_weekday - 1]}',
                  style: FyType.body(
                    15,
                    color: FyColors.ink,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                if (_weekday == now.weekday) const FyPill(label: '今天'),
                const Spacer(),
                Text(
                  courses.isEmpty ? '没有课' : '${courses.length} 门课',
                  style: FyType.mono(10.5, color: FyColors.dim),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (courses.isEmpty)
              FyCome(
                key: ValueKey('day-empty-$_weekday'),
                child: FyEmpty(
                  '这一天还没有课',
                  subtitle: '点「添加」安排一门课程，或者享受没有课的自由时间。',
                  action: FyButton(
                    '添加课程',
                    kind: FyButtonKind.ghost,
                    icon: Icons.add_rounded,
                    onPressed: () => _openEditor(),
                  ),
                ),
              )
            else
              Column(
                children: [
                  for (var ci = 0; ci < courses.length; ci++) ...[
                    FyCome(
                      key: ValueKey('day-$_weekday-${courses[ci].id}'),
                      index: ci,
                      child: _CourseCard(
                        key: ValueKey('course-${courses[ci].id}'),
                        course: courses[ci],
                        color:
                            _courseColors[courses[ci].colorIndex %
                                _courseColors.length],
                        ongoing:
                            _weekday == now.weekday &&
                            sectionStartMinutes(courses[ci].startSection) <=
                                currentMinutes &&
                            sectionEndMinutes(courses[ci].endSection) >
                                currentMinutes,
                        meta: _courseMeta(courses[ci]),
                        onTap: () => _openEditor(course: courses[ci]),
                      ),
                    ),
                    if (ci != courses.length - 1) const SizedBox(height: 9),
                  ],
                ],
              ),
            const SizedBox(height: 8),
            const FyNotice(
              '点课程可编辑或删除。导入课程会保留教学周：设置开学日期后，首页与课表只显示当天仍在上的课，结课后自动隐藏；手工课程默认每周都上。节次时间：上午 08:00 开始，下午 14:00 开始，晚上 19:00 开始；数据只保存在本机。',
              tone: FyTone.info,
            ),
            const SizedBox(height: 6),
            Center(
              child: FyButton(
                '恢复示例课表',
                kind: FyButtonKind.ghost,
                icon: Icons.restart_alt_rounded,
                onPressed: _restoreSamples,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    super.key,
    required this.course,
    required this.color,
    required this.ongoing,
    this.meta,
    required this.onTap,
  });

  final Course course;
  final Color color;
  final bool ongoing;
  final String? meta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FyCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      color: ongoing ? FyColors.panel2 : FyColors.panel,
      borderColor: ongoing ? color.withValues(alpha: 0.5) : FyColors.rule,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(13, 13, 12, 13),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sectionRange(
                            course.startSection,
                            course.endSection,
                          ).split('–').first,
                          style: FyType.mono(
                            13,
                            color: color,
                            weight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '第${course.startSection}-${course.endSection}节',
                          style: FyType.mono(9, color: FyColors.dim),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  course.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: FyType.body(
                                    15,
                                    color: FyColors.ink,
                                    weight: FontWeight.w700,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                              if (ongoing) ...[
                                const SizedBox(width: 6),
                                FyPill(
                                  label: '进行中',
                                  color: color,
                                  background: color.withValues(alpha: 0.14),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Icon(
                                Icons.place_outlined,
                                size: 13,
                                color: FyColors.gray,
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  course.location.isEmpty
                                      ? '地点待定'
                                      : course.location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: FyType.body(12, color: FyColors.gray),
                                ),
                              ),
                            ],
                          ),
                          if (course.teacher.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              '${course.teacher} · ${course.timeRange}',
                              style: FyType.body(11.5, color: FyColors.dim),
                            ),
                          ],
                          if (meta != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              meta!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FyType.mono(10, color: FyColors.dim),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: FyColors.dim,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditorResult {
  const _EditorResult.save(this.course) : delete = false;
  const _EditorResult.delete() : course = null, delete = true;
  final Course? course;
  final bool delete;
}

class _CourseEditor extends StatefulWidget {
  const _CourseEditor({
    required this.schedule,
    this.course,
    required this.initialWeekday,
  });

  final ScheduleController schedule;
  final Course? course;
  final int initialWeekday;

  @override
  State<_CourseEditor> createState() => _CourseEditorState();
}

class _CourseEditorState extends State<_CourseEditor> {
  late final TextEditingController _name;
  late final TextEditingController _location;
  late final TextEditingController _teacher;
  late int _weekday;
  late int _startSection;
  late int _endSection;
  late int _colorIndex;
  late List<int> _weeks;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final c = widget.course;
    _name = TextEditingController(text: c?.name ?? '');
    _location = TextEditingController(text: c?.location ?? '');
    _teacher = TextEditingController(text: c?.teacher ?? '');
    _weekday = c?.weekday ?? widget.initialWeekday;
    _startSection = c?.startSection ?? 1;
    _endSection = c?.endSection ?? 2;
    _colorIndex = c?.colorIndex ?? 0;
    _weeks = c?.weeks ?? const <int>[];
  }

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    _teacher.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = '请填写课程名称');
      return;
    }
    final course = Course(
      id: widget.course?.id ?? widget.schedule.newCourseId(),
      name: name,
      location: _location.text.trim(),
      teacher: _teacher.text.trim(),
      weekday: _weekday,
      startSection: _startSection,
      endSection: _endSection < _startSection ? _startSection : _endSection,
      colorIndex: _colorIndex,
      weeks: _weeks,
    );
    Navigator.of(context).pop(_EditorResult.save(course));
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final editing = widget.course != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 2, 20, 18 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FyEyebrow('COURSE EDITOR', slash: true),
            const SizedBox(height: 3),
            Row(
              children: [
                Expanded(
                  child: Text(
                    editing ? '编辑课程' : '添加课程',
                    style: FyType.body(
                      19,
                      color: FyColors.ink,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
                if (editing)
                  FyButton(
                    '删除',
                    kind: FyButtonKind.danger,
                    icon: Icons.delete_outline_rounded,
                    onPressed: () =>
                        Navigator.of(context).pop(const _EditorResult.delete()),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              autofocus: !editing,
              maxLength: 40,
              style: FyType.body(15, color: FyColors.ink),
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
              decoration: InputDecoration(
                labelText: '课程名称',
                hintText: '例如：线性代数',
                errorText: _nameError,
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _location,
                    maxLength: 40,
                    style: FyType.body(15, color: FyColors.ink),
                    decoration: const InputDecoration(
                      labelText: '上课地点',
                      hintText: '例如：江安一教 A101',
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: TextField(
                    controller: _teacher,
                    maxLength: 20,
                    style: FyType.body(15, color: FyColors.ink),
                    decoration: const InputDecoration(
                      labelText: '老师（可选）',
                      hintText: '例如：王老师',
                      counterText: '',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_weeks.isNotEmpty) ...[
              Text(
                '教学周：${widget.course!.weeksLabel}（来自教务导入，结课后自动从当日课表隐藏）',
                style: FyType.mono(10.5, color: FyColors.dim),
              ),
              const SizedBox(height: 12),
            ],
            Text('星期', style: FyType.mono(10.5, color: FyColors.gray)),
            const SizedBox(height: 7),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: FyColors.panel2,
                border: Border.all(color: FyColors.rule),
              ),
              child: SizedBox(
                height: 38,
                child: FySlidingSelector(
                  count: 7,
                  current: _weekday - 1,
                  inset: 2,
                  onSelect: (i) => setState(() => _weekday = i + 1),
                  itemBuilder: (context, i) {
                    final on = _weekday == i + 1;
                    return TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: on ? 1.0 : 0.0,
                        end: on ? 1.0 : 0.0,
                      ),
                      duration: Fy.d(context, Fy.wipe),
                      curve: Fy.ease,
                      builder: (context, v, _) => Center(
                        child: Text(
                          kWeekdayShort[i],
                          style: FyType.body(
                            12.5,
                            color: Color.lerp(
                              FyColors.ink2,
                              FyColors.onAccent,
                              v,
                            )!,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('start-$_startSection'),
                    initialValue: _startSection,
                    isExpanded: true,
                    dropdownColor: FyColors.panel2,
                    style: FyType.body(14, color: FyColors.ink),
                    decoration: const InputDecoration(labelText: '开始节次'),
                    items: [
                      for (var i = 1; i <= 12; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text('第 $i 节 · ${kSectionStarts[i - 1]}'),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _startSection = value;
                        if (_endSection < _startSection) {
                          _endSection = _startSection;
                        }
                      });
                    },
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('end-$_endSection'),
                    initialValue: _endSection,
                    isExpanded: true,
                    dropdownColor: FyColors.panel2,
                    style: FyType.body(14, color: FyColors.ink),
                    decoration: const InputDecoration(labelText: '结束节次'),
                    items: [
                      for (var i = _startSection; i <= 12; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text('第 $i 节 · ${kSectionEnds[i - 1]}'),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _endSection = value);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '上课时间：${sectionRange(_startSection, _endSection)}',
              style: FyType.mono(10.5, color: FyColors.dim),
            ),
            const SizedBox(height: 14),
            Text('颜色标记', style: FyType.mono(10.5, color: FyColors.gray)),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < _courseColors.length; i++) ...[
                  GestureDetector(
                    onTap: () => setState(() => _colorIndex = i),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _courseColors[i],
                        border: Border.all(
                          color: _colorIndex == i
                              ? FyColors.ink
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: _colorIndex == i
                          ? const Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: FyColors.onAccent,
                            )
                          : null,
                    ),
                  ),
                  if (i != _courseColors.length - 1) const SizedBox(width: 9),
                ],
              ],
            ),
            const SizedBox(height: 18),
            FyButton(
              editing ? '保存修改' : '添加到课表',
              icon: Icons.check_rounded,
              expand: true,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
