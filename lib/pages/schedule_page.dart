import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../controllers/schedule_controller.dart';
import '../models.dart';
import '../schedule_import_sheet.dart';
import '../widgets.dart';

const List<Color> _courseColors = [
  FyColors.accentWarm,
  Color(0xFFB7A0FF),
  FyColors.info,
  FyColors.ok,
  FyColors.work,
  Color(0xFFFF8FB8),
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
      builder: (_) => _CourseEditor(
        schedule: schedule,
        course: course,
        initialWeekday: _weekday,
      ),
    );
    if (result == null || !mounted) return;
    if (result.delete && course != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('删除这门课？'),
          content: Text(
            '将从本机课表中移除「${course.name}」，此操作不可撤销。',
            style: FyType.body(14, color: FyColors.gray, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('删除'),
            ),
          ],
        ),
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('恢复示例课表？'),
        content: Text(
          '会替换当前课表为 6 门示例课程，你添加的课程将被清除。',
          style: FyType.body(14, color: FyColors.gray, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('恢复示例'),
          ),
        ],
      ),
    );
    if (confirmed == true) await schedule.restoreSamples();
  }

  Future<void> _openImport() async {
    final count = await showScheduleImportSheet(context, schedule: schedule);
    if (count == null || !mounted) return;
    setState(() => _weekday = DateTime.now().weekday);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('已导入 $count 条课表安排，保存在本机。')));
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
        final courses = schedule.coursesForWeekday(_weekday);
        final currentMinutes = now.hour * 60 + now.minute;
        return FyPageBody(
          title: '课表',
          subtitle: 'SCHEDULE · OFFLINE',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: _openImport,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                icon: const Icon(Icons.file_download_outlined, size: 17),
                label: const Text('导入'),
              ),
              const SizedBox(width: 6),
              FilledButton.icon(
                onPressed: () => _openEditor(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('添加'),
              ),
            ],
          ),
          children: [
            Row(
              children: [
                for (var i = 1; i <= 7; i++) ...[
                  Expanded(
                    child: _DayTab(
                      weekday: i,
                      dayNumber: monday.add(Duration(days: i - 1)).day,
                      selected: _weekday == i,
                      isToday: now.weekday == i,
                      onTap: () => setState(() => _weekday = i),
                    ),
                  ),
                  if (i != 7) const SizedBox(width: 5),
                ],
              ],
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
              FyCard(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: FyEmptyState(
                  icon: Icons.event_available_outlined,
                  title: '这一天还没有课',
                  description: '点「添加」安排一门课程，或者享受没有课的自由时间。',
                  action: OutlinedButton.icon(
                    onPressed: () => _openEditor(),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('添加课程'),
                  ),
                ),
              )
            else
              for (final course in courses) ...[
                _CourseCard(
                  course: course,
                  color:
                      _courseColors[course.colorIndex % _courseColors.length],
                  ongoing:
                      _weekday == now.weekday &&
                      sectionStartMinutes(course.startSection) <=
                          currentMinutes &&
                      sectionEndMinutes(course.endSection) > currentMinutes,
                  onTap: () => _openEditor(course: course),
                ),
                const SizedBox(height: 9),
              ],
            const SizedBox(height: 8),
            FyCard(
              padding: const EdgeInsets.all(13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: FyColors.dim,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '首次打开预置了一份示例课表，点课程可编辑或删除。节次时间：上午 08:00 开始，下午 14:00 开始，晚上 19:00 开始；数据只保存在本机。',
                      style: FyType.body(
                        11.5,
                        color: FyColors.dim,
                        height: 1.55,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton.icon(
                onPressed: _restoreSamples,
                icon: const Icon(Icons.restart_alt_rounded, size: 16),
                label: const Text('恢复示例课表'),
                style: TextButton.styleFrom(foregroundColor: FyColors.dim),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DayTab extends StatelessWidget {
  const _DayTab({
    required this.weekday,
    required this.dayNumber,
    required this.selected,
    required this.isToday,
    required this.onTap,
  });

  final int weekday;
  final int dayNumber;
  final bool selected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? FyColors.onAccent : FyColors.ink;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Ink(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? FyColors.accent : FyColors.panel,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? FyColors.accent : FyColors.rule,
            ),
          ),
          child: Column(
            children: [
              Text(
                kWeekdayShort[weekday - 1],
                style: FyType.body(
                  12,
                  color: selected ? FyColors.onAccent : FyColors.gray,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '$dayNumber',
                style: FyType.display(
                  17,
                  color: fg,
                  weight: FontWeight.w700,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 3),
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isToday
                      ? (selected ? FyColors.onAccent : FyColors.accent)
                      : Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.course,
    required this.color,
    required this.ongoing,
    required this.onTap,
  });

  final Course course;
  final Color color;
  final bool ongoing;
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
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(18),
                ),
              ),
            ),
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
                  TextButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pop(const _EditorResult.delete()),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('删除'),
                    style: TextButton.styleFrom(
                      foregroundColor: FyColors.accentWarm,
                    ),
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
            Text('星期', style: FyType.mono(10.5, color: FyColors.gray)),
            const SizedBox(height: 7),
            Row(
              children: [
                for (var i = 1; i <= 7; i++) ...[
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _weekday = i),
                      child: Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _weekday == i
                              ? FyColors.accent
                              : FyColors.panel2,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _weekday == i
                                ? FyColors.accent
                                : FyColors.rule,
                          ),
                        ),
                        child: Text(
                          kWeekdayShort[i - 1],
                          style: FyType.body(
                            13,
                            color: _weekday == i
                                ? FyColors.onAccent
                                : FyColors.ink2,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (i != 7) const SizedBox(width: 5),
                ],
              ],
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
                        borderRadius: BorderRadius.circular(10),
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
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(editing ? '保存修改' : '添加到课表'),
            ),
          ],
        ),
      ),
    );
  }
}
