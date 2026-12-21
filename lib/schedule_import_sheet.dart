import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import 'controllers/schedule_controller.dart';
import 'fy/fy.dart';
import 'models.dart';
import 'schedule/jwxt_schedule_parser.dart';
import 'schedule/scu_online_schedule_service.dart';
import 'schedule/scheduled_course.dart';
import 'widgets.dart';

/// 打开课表导入面板；成功返回生成的课表条目数。
Future<int?> showScheduleImportSheet(
  BuildContext context, {
  required ScheduleController schedule,
  ScuOnlineScheduleService? service,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: FyColors.panel,
    barrierColor: Colors.black.withValues(alpha: 0.7),
    shape: const FyCutBorder(topLeft: Fy.cutLarge),
    clipBehavior: Clip.antiAlias,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.94,
      child: ScheduleImportSheet(schedule: schedule, service: service),
    ),
  );
}

class ScheduleImportSheet extends StatefulWidget {
  const ScheduleImportSheet({super.key, required this.schedule, this.service});

  final ScheduleController schedule;
  final ScuOnlineScheduleService? service;

  @override
  State<ScheduleImportSheet> createState() => _ScheduleImportSheetState();
}

class _ScheduleImportSheetState extends State<ScheduleImportSheet> {
  static const _guide =
      '1. 浏览器登录教务系统 zhjw.scu.edu.cn，进入「选课管理 → 本学期课表」。\n'
      '2. 按 F12 打开开发者工具，切到 Network（网络），刷新页面或切换学期。\n'
      '3. 找到包含 xkxx 的响应（如 calendarSemesterCurriculum 接口），点击 Response 全选复制。\n'
      '4. 粘贴到下方输入框，点击「校验并预览」确认无误后保存。';

  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  late final TextEditingController _jsonController;
  late final ScuOnlineScheduleService _service;
  late final bool _ownsService;

  String _mode = 'online';
  bool _busy = false;
  bool _obscurePassword = true;
  String? _status;
  String? _error;
  List<ScuSemesterOption> _semesters = const [];
  String? _selectedSemester;
  List<ScheduledCourse>? _parsed;
  int _parsedEntries = 0;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController();
    _passwordController = TextEditingController();
    _jsonController = TextEditingController();
    _ownsService = widget.service == null;
    _service = widget.service ?? ScuOnlineScheduleService();
    unawaited(_service.initialize().catchError((_) {}));
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _jsonController.dispose();
    if (_ownsService) _service.close();
    super.dispose();
  }

  void _resetFeedback() {
    _status = null;
    _error = null;
  }

  Future<void> _switchMode(String mode) async {
    if (_mode == mode || _busy) return;
    setState(() {
      _mode = mode;
      _parsed = null;
      _parsedEntries = 0;
      _resetFeedback();
    });
  }

  Future<void> _login() async {
    if (_busy) return;
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) {
      setState(() {
        _error = '请输入学号和密码。';
        _status = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _parsed = null;
      _parsedEntries = 0;
      _semesters = const [];
      _selectedSemester = null;
      _error = null;
      _status = '正在本机识别验证码并登录统一认证…';
    });
    try {
      final semesters = await _service.loginAndFetchSemesters(
        username: username,
        password: password,
        // Android 版默认不保存教务密码；每次导入仅本次登录使用。
        rememberPassword: false,
        autoRenew: false,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _semesters = semesters;
        _selectedSemester = semesters.isEmpty
            ? null
            : semesters
                  .firstWhere(
                    (item) => item.selected,
                    orElse: () => semesters.first,
                  )
                  .value;
        _status = semesters.isEmpty
            ? '登录成功，但没有可选学期，请稍后重试或改用 JSON 导入。'
            : '已登录并获取学期列表；请选择要导入的学期。';
      });
    } on ScuOnlineScheduleException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = null;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = null;
        _error = '登录失败：$error';
      });
    }
  }

  Future<void> _fetchOnline() async {
    if (_busy) return;
    final semester = _selectedSemester;
    if (semester == null) {
      setState(() {
        _error = '请先登录并选择一个学期。';
        _status = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _parsed = null;
      _parsedEntries = 0;
      _error = null;
      _status = '正在拉取所选学期课表…';
    });
    try {
      final data = await _service.fetchSchedule(semester);
      final courses = JwxtScheduleParser.parse(jsonEncode(data));
      final entries = ScheduleController.coursesFromScheduled(courses);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _parsed = courses;
        _parsedEntries = entries.length;
        _status = '已获取 ${courses.length} 门课程，将生成 ${entries.length} 条课表安排。';
      });
    } on ScuOnlineScheduleException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = null;
        _error = error.message;
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = null;
        _error = '教务课表数据格式无效：${error.message}';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = null;
        _error = '拉取课表失败：$error';
      });
    }
  }

  Future<void> _pasteJson() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted) return;
      final text = data?.text ?? '';
      if (text.trim().isEmpty) {
        setState(() {
          _error = '剪贴板里没有文本。';
          _status = null;
        });
        return;
      }
      _jsonController.text = text;
      setState(() {
        _parsed = null;
        _parsedEntries = 0;
        _resetFeedback();
        _status = '已从剪贴板粘贴，请点击「校验并预览」。';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '读取剪贴板失败：$error';
        _status = null;
      });
    }
  }

  void _previewJson() {
    final text = _jsonController.text.trim();
    if (text.isEmpty) {
      setState(() {
        _parsed = null;
        _parsedEntries = 0;
        _error = '请先粘贴包含 xkxx 的教务 JSON。';
        _status = null;
      });
      return;
    }
    try {
      final courses = JwxtScheduleParser.parse(text);
      final entries = ScheduleController.coursesFromScheduled(courses);
      setState(() {
        _parsed = courses;
        _parsedEntries = entries.length;
        _error = null;
        _status = '校验通过：${courses.length} 门课程，将生成 ${entries.length} 条课表安排。';
      });
    } on FormatException catch (error) {
      setState(() {
        _parsed = null;
        _parsedEntries = 0;
        _status = null;
        _error = '校验失败：${error.message}';
      });
    }
  }

  Future<void> _save() async {
    final courses = _parsed;
    if (courses == null || _busy) return;
    if (widget.schedule.courses.isNotEmpty) {
      final confirmed = await showFyConfirm(
        context,
        title: '替换当前课表？',
        en: 'REPLACE SCHEDULE',
        body:
            '保存后将用这份课表（$_parsedEntries 条安排）替换本机已有的 '
            '${widget.schedule.courses.length} 条课程。此操作不可撤销。',
        confirmText: '替换',
        cancelText: '取消',
        danger: true,
      );
      if (confirmed != true || !mounted) return;
    }
    try {
      final count = await widget.schedule.importScheduledCourses(courses);
      if (!mounted) return;
      Navigator.of(context).pop(count);
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() {
        _status = null;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return AnimatedPadding(
      duration: const Duration(milliseconds: 160),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FyEyebrow('IMPORT / SCU JWXT', slash: true),
                      const SizedBox(height: 2),
                      Text(
                        '导入教务课表',
                        style: FyType.body(
                          19,
                          color: FyColors.ink,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                FyIconAction(
                  icon: Icons.close_rounded,
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: FySegmented(
              options: const ['在线教务', 'JSON 粘贴'],
              current: _mode == 'online' ? 0 : 1,
              onChanged: (index) => _switchMode(index == 0 ? 'online' : 'json'),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
              child: FyCome(
                key: ValueKey(_mode),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_mode == 'online')
                      ..._onlineFields(context)
                    else
                      ..._jsonFields(context),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      _Banner(text: _error!, danger: true),
                    ],
                    if (_status != null) ...[
                      const SizedBox(height: 10),
                      _Banner(text: _status!, danger: false),
                    ],
                    if (_parsed != null) ...[
                      const SizedBox(height: 12),
                      FyPower(
                        child: _PreviewCard(
                          courses: _parsed!,
                          entries: _parsedEntries,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Text(
                      '会保留课程名、老师、地点、星期、节次与教务教学周；'
                      '在课表页设置开学日期后，按教学周/结课时间显示当日课表，结课后自动隐藏。'
                      '导入只保存在本机。',
                      style: FyType.body(11, color: FyColors.dim, height: 1.55),
                    ),
                  ],
                ),
              ),
            ),
          ),
          DecoratedBox(
            decoration: const BoxDecoration(
              color: FyColors.panel,
              border: Border(top: BorderSide(color: FyColors.rule)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _parsed == null
                            ? '先预览再保存'
                            : '${_parsed!.length} 门课程 · $_parsedEntries 条安排',
                        style: FyType.mono(10.5, color: FyColors.gray),
                      ),
                    ),
                    FyButton(
                      '保存导入',
                      icon: Icons.save_alt_rounded,
                      onPressed: _parsed == null || _busy ? null : _save,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _onlineFields(BuildContext context) {
    return [
      const FyNotice(
        '与桌面版相同的川大教务导入：统一认证使用 HTTPS + SM2 加密密码，'
        '验证码在本机 OCR 识别。密码仅用于本次登录，不保存在手机。',
        tone: FyTone.ok,
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _usernameController,
        enabled: !_busy,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.next,
        style: FyType.body(15, color: FyColors.ink),
        decoration: const InputDecoration(
          labelText: '统一认证学号',
          hintText: '请输入川大学号',
          prefixIcon: Icon(Icons.badge_outlined, size: 19),
        ),
      ),
      const SizedBox(height: 9),
      TextField(
        controller: _passwordController,
        enabled: !_busy,
        obscureText: _obscurePassword,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _login(),
        style: FyType.body(15, color: FyColors.ink),
        decoration: InputDecoration(
          labelText: '统一认证密码',
          hintText: '仅用于本次登录，不保存',
          prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19),
          suffixIcon: IconButton(
            tooltip: _obscurePassword ? '显示密码' : '隐藏密码',
            onPressed: () =>
                setState(() => _obscurePassword = !_obscurePassword),
            icon: Icon(
              _obscurePassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 19,
            ),
          ),
        ),
      ),
      const SizedBox(height: 11),
      FyButton(
        _busy ? '处理中…' : '登录并获取学期',
        icon: Icons.login_rounded,
        busy: _busy,
        expand: true,
        onPressed: _busy ? null : _login,
      ),
      if (_semesters.isNotEmpty) ...[
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: ValueKey('semester-$_selectedSemester'),
          initialValue: _selectedSemester,
          isExpanded: true,
          dropdownColor: FyColors.panel2,
          style: FyType.body(14, color: FyColors.ink),
          decoration: const InputDecoration(
            labelText: '要导入的学期',
            prefixIcon: Icon(Icons.calendar_month_outlined, size: 19),
          ),
          items: [
            for (final item in _semesters)
              DropdownMenuItem(
                value: item.value,
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: _busy
              ? null
              : (value) {
                  setState(() {
                    _selectedSemester = value;
                    _parsed = null;
                    _parsedEntries = 0;
                    _resetFeedback();
                  });
                },
        ),
        const SizedBox(height: 10),
        FyButton(
          '拉取课表并预览',
          kind: FyButtonKind.ghost,
          icon: Icons.download_for_offline_outlined,
          expand: true,
          onPressed: _busy ? null : _fetchOnline,
        ),
      ],
    ];
  }

  List<Widget> _jsonFields(BuildContext context) {
    return [
      Text(
        '备选方案（数据仅保存在本机，导入会替换当前课表）。导出步骤：\n$_guide',
        style: FyType.body(11.5, color: FyColors.gray, height: 1.6),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _jsonController,
        enabled: !_busy,
        minLines: 4,
        maxLines: 7,
        style: FyType.mono(11.5, color: FyColors.ink, height: 1.45),
        onChanged: (_) {
          if (_parsed != null || _error != null || _status != null) {
            setState(() {
              _parsed = null;
              _parsedEntries = 0;
              _resetFeedback();
            });
          }
        },
        decoration: const InputDecoration(
          hintText: '在此粘贴包含 xkxx 的 JSON',
          alignLabelWithHint: true,
        ),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 9,
        runSpacing: 8,
        children: [
          FyButton(
            '从剪贴板粘贴',
            kind: FyButtonKind.ghost,
            icon: Icons.content_paste_rounded,
            onPressed: _busy ? null : _pasteJson,
          ),
          FyButton(
            '校验并预览',
            icon: Icons.fact_check_outlined,
            onPressed: _busy ? null : _previewJson,
          ),
        ],
      ),
    ];
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.danger});

  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return FyNotice(text, tone: danger ? FyTone.danger : FyTone.info);
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.courses, required this.entries});

  final List<ScheduledCourse> courses;
  final int entries;

  String _meetingSummary(CourseMeeting meeting) {
    final day = kWeekdayLabels[meeting.dayOfWeek - 1];
    final sections = '第${meeting.startSection}-${meeting.endSection}节';
    final weeks = meeting.weeks.isEmpty
        ? ''
        : ' · ${meeting.weeks.length} 个教学周';
    final place = meeting.location.isEmpty ? '' : ' · ${meeting.location}';
    return '$day $sections$weeks$place';
  }

  @override
  Widget build(BuildContext context) {
    const limit = 8;
    final shown = courses.take(limit).toList();
    return FyCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FyPill(
                label: '预览 · ${courses.length} 门课程',
                color: FyColors.ok,
                background: FyColors.okSoft,
              ),
              const Spacer(),
              Text('$entries 条安排', style: FyType.mono(10, color: FyColors.dim)),
            ],
          ),
          const SizedBox(height: 10),
          for (final course in shown) ...[
            Text(
              course.name,
              style: FyType.body(
                13.5,
                color: FyColors.ink,
                weight: FontWeight.w600,
              ),
            ),
            if (course.teacher.isNotEmpty)
              Text(
                course.teacher,
                style: FyType.body(11.5, color: FyColors.dim),
              ),
            const SizedBox(height: 3),
            for (final meeting in course.meetings)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  _meetingSummary(meeting),
                  style: FyType.body(11.5, color: FyColors.gray, height: 1.45),
                ),
              ),
            const SizedBox(height: 8),
          ],
          if (courses.length > limit)
            Text(
              '另有 ${courses.length - limit} 门课程，保存后可在课表中查看。',
              style: FyType.body(11.5, color: FyColors.dim),
            ),
        ],
      ),
    );
  }
}
