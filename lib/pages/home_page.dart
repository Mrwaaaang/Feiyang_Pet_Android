import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../chat_sheets.dart';
import '../controllers/chat_controller.dart';
import '../controllers/focus_controller.dart';
import '../controllers/schedule_controller.dart';
import '../fy/fy.dart';
import '../model_catalog.dart';
import '../models.dart';
import '../widgets.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.focus,
    required this.schedule,
    required this.chat,
    required this.onNavigate,
    required this.onStartFocus,
  });

  final FocusController focus;
  final ScheduleController schedule;
  final ChatController chat;
  final ValueChanged<int> onNavigate;
  final VoidCallback onStartFocus;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([focus, schedule, chat]),
      builder: (context, _) {
        final now = DateTime.now();
        final todayCourses = schedule.coursesForDate(now);
        final minutes = (focus.todayFocusSeconds / 60).round();
        return FyPageBody(
          title: '飞扬娘',
          subtitle: 'OVERVIEW',
          trailing: ClipPath(
            clipper: const ShapeBorderClipper(
              shape: FyCutBorder.click(side: BorderSide(color: FyColors.rule)),
            ),
            child: Image.asset(
              'assets/images/app_icon.png',
              width: 44,
              height: 44,
              fit: BoxFit.cover,
            ),
          ),
          animateChildren: false,
          children: [
            FyPower(
              index: 0,
              child: _HeroPanel(focus: focus, now: now, chat: chat),
            ),
            const SizedBox(height: 14),
            FyIn(
              index: 1,
              child: FyPanel(
                padding: const EdgeInsets.fromLTRB(15, 13, 15, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: _Metric(
                        value: '${focus.todayRounds}',
                        label: '今日专注 · 轮',
                        unit: '轮',
                      ),
                    ),
                    Container(width: 1, height: 42, color: FyColors.rule),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _Metric(
                        value: '$minutes',
                        label: '专注时长 · 分钟',
                        unit: '分钟',
                      ),
                    ),
                    Container(width: 1, height: 42, color: FyColors.rule),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _Metric(
                        value: '${todayCourses.length}',
                        label: '今日课程 · 门',
                        unit: '门',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FyIn(
              index: 2,
              child: FyPressRow(
                onTap: () => onNavigate(3),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Container(width: 4, height: 34, color: FyColors.info),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FyEyebrow(
                            'NEXT CLASS',
                            slash: true,
                            color: FyColors.dim,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _nextCourseTitle(now),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: FyType.body(
                              15,
                              color: FyColors.ink,
                              weight: FontWeight.w700,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 0,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 150),
                        child: Text(
                          _nextCourseDetail(now),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: FyType.mono(10.5, color: FyColors.dim),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            FyIn(
              index: 3,
              child: FySection(
                en: 'QUICK ACTIONS',
                cn: '快捷开始',
                children: [
                  FyButton(
                    '开始专注',
                    icon: Icons.center_focus_strong_outlined,
                    expand: true,
                    onPressed: onStartFocus,
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Expanded(
                        child: FyButton(
                          '聊聊天',
                          kind: FyButtonKind.ghost,
                          icon: Icons.chat_bubble_outline_rounded,
                          expand: true,
                          onPressed: () => onNavigate(1),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FyButton(
                          '打开课表',
                          kind: FyButtonKind.ghost,
                          icon: Icons.calendar_today_outlined,
                          expand: true,
                          onPressed: () => onNavigate(3),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            FyIn(
              index: 4,
              child: FySection(
                en: 'TODAY\'S SCHEDULE',
                cn: '今日课程',
                trailing: FyButton(
                  '全部课表',
                  kind: FyButtonKind.ghost,
                  onPressed: () => onNavigate(3),
                ),
                children: [
                  _TodayCourses(
                    schedule: schedule,
                    now: now,
                    onOpen: () => onNavigate(3),
                  ),
                ],
              ),
            ),
            FyIn(
              index: 4,
              child: FySection(
                en: 'ASSISTANT',
                cn: '离线小助手',
                children: [
                  FyCard(
                    onTap: () => onNavigate(1),
                    accentEdge: true,
                    padding: const EdgeInsets.fromLTRB(13, 13, 12, 13),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          color: FyColors.accent,
                          child: const Icon(
                            Icons.auto_awesome_rounded,
                            color: FyColors.onAccent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                chat.isModelLoaded
                                    ? (chat.supportsImages
                                          ? '本地多模态已就绪'
                                          : '本地模型已就绪')
                                    : '本地聊天 · 等你来聊',
                                style: FyType.body(
                                  14.5,
                                  color: FyColors.ink,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                chat.isModelLoaded
                                    ? '${chat.displayModelName} / 断网也能${chat.supportsImages ? '看图问答' : '回答你的问题'}'
                                    : chat.loadingModel
                                    ? '正在加载本地模型…'
                                    : '下载 Gemma 3 1B 或 Gemma 4 E2B 多模态，之后完全离线',
                                style: FyType.body(
                                  12,
                                  color: FyColors.gray,
                                  height: 1.45,
                                ),
                              ),
                              if (chat.loadingModel || chat.downloading) ...[
                                const SizedBox(height: 8),
                                FyProgress(
                                  value: chat.downloading
                                      ? chat.downloadProgress
                                      : null,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (!(chat.loadingModel || chat.downloading))
                          FyButton(
                            chat.hasModelFile && !chat.isModelLoaded
                                ? '加载'
                                : '去聊聊',
                            kind: FyButtonKind.ghost,
                            onPressed: () {
                              if (chat.hasModelFile && !chat.isModelLoaded) {
                                final path = chat.modelPath;
                                if (chat.activeModelId == kCustomModelId &&
                                    path != null) {
                                  chat.loadModelFromPath(path);
                                } else {
                                  chat.loadModelById(chat.activeModelId);
                                }
                                onNavigate(1);
                              } else if (chat.isModelLoaded) {
                                onNavigate(1);
                              } else {
                                showModelSheet(context, chat);
                              }
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 13,
                        color: FyColors.dim,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          '专注记录、课表与聊天模型只保存在这台手机上，不上传到云端。',
                          style: FyType.body(
                            11,
                            color: FyColors.dim,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  String _nextCourseTitle(DateTime now) {
    final next = schedule.nextUpcoming(now);
    if (next != null) return next.name;
    return schedule.coursesForDate(now).isEmpty ? '今天没课' : '今日已下课';
  }

  String _nextCourseDetail(DateTime now) {
    final next = schedule.nextUpcoming(now);
    if (next == null) return '给自己留点自由时间';
    return '${next.timeRange} / ${next.location}';
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label, required this.unit});

  final String value;
  final String label;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FySettle(value, style: FyDesignType.stat(FyColors.ink, size: 26)),
        const SizedBox(height: 2),
        FyMono(label, size: 10, color: FyColors.dim, maxLines: 1),
      ],
    );
  }
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({
    required this.focus,
    required this.now,
    required this.chat,
  });

  final FocusController focus;
  final DateTime now;
  final ChatController chat;

  String get _greeting {
    final h = now.hour;
    if (h < 5 || h >= 23) return '夜深了，早点休息。';
    if (h < 11) return '早上好，今天也一起加油。';
    if (h < 14) return '中午好，记得好好吃饭。';
    if (h < 18) return '下午好，把最重要的事先做完。';
    return '晚上好，今天辛苦了。';
  }

  String get _line {
    if (focus.running && focus.phase == FocusPhase.focus) {
      return '专注进行中，我陪你把这一轮做完。';
    }
    if (focus.running && focus.phase == FocusPhase.breakTime) {
      return '休息一下，喝口水再继续。';
    }
    if (chat.generating) return '正在认真组织回答，稍等我一下。';
    final h = now.hour;
    if (h < 5 || h >= 23) return '这么晚还没睡？别熬太晚。';
    return '课表、专注、离线聊天，都在这台手机里。';
  }

  @override
  Widget build(BuildContext context) {
    final weekday = kWeekdayLabels[now.weekday - 1];
    final date =
        '${now.year}.${now.month.toString().padLeft(2, '0')}.${now.day.toString().padLeft(2, '0')}';
    return FyCard(
      cut: true,
      accentEdge: true,
      padding: const EdgeInsets.fromLTRB(15, 14, 2, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FyMono('$date / $weekday', size: 10.5, color: FyColors.dim),
                  const SizedBox(height: 6),
                  FyEyebrow('HELLO', slash: true, color: FyColors.accentInk),
                  const SizedBox(height: 3),
                  Text(
                    _greeting,
                    style: FyType.body(
                      22,
                      color: FyColors.ink,
                      weight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    _line,
                    style: FyType.body(
                      12.5,
                      color: FyColors.gray,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 11),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      FyPill(
                        label: focus.running
                            ? focus.phaseLabel
                            : '专注 ${focus.focusMinutes} 分钟',
                        icon: Icons.bolt_rounded,
                        color: FyColors.accentWarm,
                      ),
                      FyPill(
                        label: chat.isModelLoaded ? '离线模型就绪' : '离线聊天',
                        icon: Icons.offline_bolt_outlined,
                        color: chat.isModelLoaded ? FyColors.ok : FyColors.info,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          MascotImage(focus.mascotAsset, height: 172),
        ],
      ),
    );
  }
}

class _TodayCourses extends StatelessWidget {
  const _TodayCourses({
    required this.schedule,
    required this.now,
    required this.onOpen,
  });

  final ScheduleController schedule;
  final DateTime now;
  final VoidCallback onOpen;

  static const _courseColors = [
    FyColors.accentWarm,
    FyColors.info,
    FyColors.work,
    FyColors.ok,
    FyColors.warn,
  ];

  @override
  Widget build(BuildContext context) {
    final courses = schedule.coursesForDate(now);
    if (courses.isEmpty) {
      return FyEmpty(
        '今天没有课，给自己留点自由时间。',
        action: FyButton('打开课表', kind: FyButtonKind.ghost, onPressed: onOpen),
      );
    }
    final currentMinutes = now.hour * 60 + now.minute;
    return FyPanel(
      padding: EdgeInsets.zero,
      accentEdge: true,
      child: Column(
        children: [
          for (var i = 0; i < courses.length; i++)
            FyCome(
              key: ValueKey('home-come-${courses[i].id}'),
              index: i,
              child: _CourseRow(
                key: ValueKey('home-course-${courses[i].id}'),
                course: courses[i],
                color:
                    _courseColors[courses[i].colorIndex % _courseColors.length],
                ended:
                    sectionEndMinutes(courses[i].endSection) <= currentMinutes,
                ongoing:
                    sectionStartMinutes(courses[i].startSection) <=
                        currentMinutes &&
                    sectionEndMinutes(courses[i].endSection) > currentMinutes,
                onTap: onOpen,
                first: i == 0,
              ),
            ),
        ],
      ),
    );
  }
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({
    super.key,
    required this.course,
    required this.color,
    required this.ended,
    required this.ongoing,
    required this.onTap,
    required this.first,
  });

  final Course course;
  final Color color;
  final bool ended;
  final bool ongoing;
  final VoidCallback onTap;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: ended ? 0.45 : 1,
      child: FyPressRow(
        onTap: onTap,
        current: ongoing,
        topLine: !first,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
        child: Row(
          children: [
            Container(width: 3, height: 32, color: color),
            const SizedBox(width: 9),
            SizedBox(
              width: 48,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FyMono(
                    sectionRange(
                      course.startSection,
                      course.endSection,
                    ).split('–').first,
                    size: 12,
                    weight: 600,
                    color: FyColors.ink2,
                  ),
                  FyMono(
                    '第${course.startSection}-${course.endSection}节',
                    size: 8.5,
                    color: FyColors.dim,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FyType.body(
                      14,
                      color: FyColors.ink,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${course.location.isEmpty ? '地点待定' : course.location} / ${course.timeRange}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FyType.body(11.5, color: FyColors.gray),
                  ),
                ],
              ),
            ),
            if (ongoing) const FyTag('进行中', tone: FyTone.work),
          ],
        ),
      ),
    );
  }
}
