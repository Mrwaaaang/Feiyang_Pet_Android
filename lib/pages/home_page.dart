import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../chat_sheets.dart';
import '../controllers/chat_controller.dart';
import '../controllers/focus_controller.dart';
import '../controllers/schedule_controller.dart';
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
        return FyPageBody(
          title: '飞扬娘',
          subtitle: 'FEIYANG · MOBILE COMPANION',
          trailing: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: FyColors.panel,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: FyColors.rule),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: Image.asset(
                'assets/images/app_icon.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
          children: [
            _HeroCard(focus: focus, now: now, chat: chat),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    icon: Icons.timer_outlined,
                    accent: FyColors.accentWarm,
                    label: '今日专注',
                    value: '${focus.todayRounds} 轮',
                    detail: '${(focus.todayFocusSeconds / 60).round()} 分钟',
                    onTap: () => onNavigate(2),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    icon: Icons.school_outlined,
                    accent: FyColors.info,
                    label: '下一节课',
                    value: _nextCourseTitle(now),
                    detail: _nextCourseDetail(now),
                    onTap: () => onNavigate(3),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const SectionHeader(title: '快捷开始', caption: '轻点一下，进入状态'),
            Row(
              children: [
                Expanded(
                  child: _QuickAction(
                    icon: Icons.center_focus_strong_rounded,
                    label: '开始专注',
                    accent: FyColors.accent,
                    onTap: onStartFocus,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: '聊聊天',
                    accent: FyColors.ok,
                    onTap: () => onNavigate(1),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.calendar_today_outlined,
                    label: '看课表',
                    accent: FyColors.info,
                    onTap: () => onNavigate(3),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SectionHeader(
              title: '今日课程',
              caption:
                  '${now.month}月${now.day}日 · ${kWeekdayLabels[now.weekday - 1]}',
              trailing: TextButton(
                onPressed: () => onNavigate(3),
                child: const Text('全部课表'),
              ),
            ),
            _TodayCourses(
              schedule: schedule,
              now: now,
              onOpen: () => onNavigate(3),
            ),
            const SizedBox(height: 20),
            const SectionHeader(title: '离线小助手', caption: '模型和对话都在本机'),
            FyCard(
              onTap: () => onNavigate(1),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [FyColors.accentWarm, FyColors.accent],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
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
                              ? (chat.supportsImages ? '本地多模态已就绪' : '本地模型已就绪')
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
                              ? '${chat.displayModelName} · 断网也能${chat.supportsImages ? '看图问答' : '回答你的问题'}'
                              : chat.loadingModel
                              ? '正在加载本地模型…'
                              : '下载 Gemma 3 1B 或 Gemma 4 E2B 多模态，之后完全离线',
                          style: FyType.body(
                            12,
                            color: FyColors.gray,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (chat.loadingModel || chat.downloading)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    )
                  else
                    FilledButton(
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
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: Text(
                        chat.hasModelFile && !chat.isModelLoaded ? '加载' : '去聊聊',
                      ),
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
                    style: FyType.body(11, color: FyColors.dim, height: 1.4),
                  ),
                ),
              ],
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
    return '${next.timeRange} · ${next.location}';
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.focus, required this.now, required this.chat});

  final FocusController focus;
  final DateTime now;
  final ChatController chat;

  String get _greeting {
    final h = now.hour;
    if (h < 5) return '夜深了，早点休息。';
    if (h < 11) return '早上好，今天也一起加油。';
    if (h < 14) return '中午好，记得好好吃饭。';
    if (h < 18) return '下午好，把最重要的事先做完。';
    if (h < 23) return '晚上好，今天辛苦了。';
    return '夜深了，早点休息。';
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
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: FyColors.accent.withValues(alpha: 0.28)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF241A19), Color(0xFF18191E), Color(0xFF15161A)],
          stops: [0, 0.55, 1],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -36,
            top: -46,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    FyColors.accent.withValues(alpha: 0.26),
                    FyColors.accent.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 17, 10, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FyPill(
                        label: '$weekday · ${now.month}月${now.day}日',
                        icon: Icons.wb_sunny_outlined,
                        color: FyColors.accentWarm,
                        background: FyColors.accentSoft,
                      ),
                      const SizedBox(height: 11),
                      Text(
                        _greeting,
                        style: FyType.body(
                          20,
                          color: FyColors.ink,
                          weight: FontWeight.w700,
                          height: 1.35,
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
                      const SizedBox(height: 14),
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
                            background: FyColors.accentSoft,
                          ),
                          FyPill(
                            label: chat.isModelLoaded ? '离线模型就绪' : '离线聊天',
                            icon: Icons.offline_bolt_outlined,
                            color: FyColors.ok,
                            background: FyColors.okSoft,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                MascotImage(focus.mascotAsset, height: 168),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String label;
  final String value;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FyCard(
      onTap: onTap,
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 5),
              Text(
                label,
                style: FyType.mono(10, color: FyColors.dim, letterSpacing: 0.3),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FyType.body(
              16,
              color: FyColors.ink,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FyType.body(11, color: FyColors.gray),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: FyColors.panel,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: FyColors.rule),
          ),
          child: Column(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: accent),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: FyType.body(
                  12.5,
                  color: FyColors.ink,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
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
    Color(0xFFB7A0FF),
    FyColors.info,
    FyColors.ok,
    FyColors.work,
    Color(0xFFFF8FB8),
  ];

  @override
  Widget build(BuildContext context) {
    final courses = schedule.coursesForDate(now);
    if (courses.isEmpty) {
      return FyCard(
        onTap: onOpen,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        child: Row(
          children: [
            const Icon(Icons.weekend_outlined, color: FyColors.dim, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '今天没有课，给自己留点自由时间。',
                style: FyType.body(13, color: FyColors.gray),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: FyColors.dim),
          ],
        ),
      );
    }
    final currentMinutes = now.hour * 60 + now.minute;
    return FyCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < courses.length; i++) ...[
            _CourseRow(
              course: courses[i],
              color:
                  _courseColors[courses[i].colorIndex % _courseColors.length],
              ended: sectionEndMinutes(courses[i].endSection) <= currentMinutes,
              ongoing:
                  sectionStartMinutes(courses[i].startSection) <=
                      currentMinutes &&
                  sectionEndMinutes(courses[i].endSection) > currentMinutes,
              onTap: onOpen,
            ),
            if (i != courses.length - 1)
              const Divider(height: 1, color: FyColors.rule),
          ],
        ],
      ),
    );
  }
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({
    required this.course,
    required this.color,
    required this.ended,
    required this.ongoing,
    required this.onTap,
  });

  final Course course;
  final Color color;
  final bool ended;
  final bool ongoing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: ended ? 0.45 : 1,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Container(
                width: 46,
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Text(
                      sectionRange(
                        course.startSection,
                        course.endSection,
                      ).split('–').first,
                      style: FyType.mono(
                        11.5,
                        color: color,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '第${course.startSection}节',
                      style: FyType.mono(8.5, color: FyColors.dim),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 11),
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
                    const SizedBox(height: 4),
                    Text(
                      '${course.location.isEmpty ? '地点待定' : course.location} · ${course.timeRange}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FyType.body(11.5, color: FyColors.gray),
                    ),
                  ],
                ),
              ),
              if (ongoing) const FyPill(label: '进行中'),
            ],
          ),
        ),
      ),
    );
  }
}
