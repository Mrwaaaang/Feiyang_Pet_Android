import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../controllers/focus_controller.dart';
import '../fy/fy.dart';
import '../models.dart';
import '../widgets.dart';

class FocusPage extends StatefulWidget {
  const FocusPage({super.key, required this.focus});

  final FocusController focus;

  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> {
  FocusPhase _lastPhase = FocusPhase.idle;

  FocusController get focus => widget.focus;

  @override
  void initState() {
    super.initState();
    _lastPhase = focus.phase;
    focus.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    focus.removeListener(_onFocusChanged);
    super.dispose();
  }

  void _onFocusChanged() {
    if (!mounted) return;
    if (_lastPhase == FocusPhase.focus && focus.phase == FocusPhase.breakTime) {
      showFyToast(
        context,
        '完成一轮专注！休息 5 分钟，喝口水吧。',
        tone: FyTone.ok,
        bottomOffset: 104,
      );
    } else if (_lastPhase == FocusPhase.breakTime &&
        focus.phase == FocusPhase.idle) {
      showFyToast(
        context,
        '休息结束，准备好再开始下一轮。',
        tone: FyTone.info,
        bottomOffset: 104,
      );
    }
    _lastPhase = focus.phase;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: focus,
      builder: (context, _) {
        final phase = focus.phase;
        final running = focus.running;
        final accent = phase == FocusPhase.breakTime
            ? FyColors.ok
            : FyColors.accent;
        final minutes = focus.remainingSeconds ~/ 60;
        final seconds = focus.remainingSeconds % 60;
        final timeText =
            '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
        final totalMinutes = phase == FocusPhase.breakTime
            ? focus.breakMinutes
            : focus.focusMinutes;
        final presetIndex = FocusController.focusPresets.indexOf(
          focus.focusMinutes,
        );
        return FyPageBody(
          title: '专注',
          subtitle: 'FOCUS',
          trailing: FyTag('今日 ${focus.todayRounds} 轮', tone: FyTone.work),
          children: [
            FyCard(
              cut: true,
              accentEdge: true,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              borderColor: accent.withValues(alpha: 0.32),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      MascotImage(focus.mascotAsset, height: 78),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FyTag(
                              focus.phaseLabel,
                              tone: phase == FocusPhase.breakTime
                                  ? FyTone.ok
                                  : FyTone.accent,
                            ),
                            const SizedBox(height: 8),
                            FyDrive(
                              key: ValueKey('${phase.name}-$running'),
                              child: Text(
                                phase == FocusPhase.breakTime
                                    ? '休息一下，起身走动、喝口水；下一轮会更清醒。'
                                    : running
                                    ? '我正在旁边盯着你哦，把注意力留给眼前这一件事。'
                                    : '选一个时长，点开始专注；完成后会自动进入 5 分钟休息。',
                                style: FyType.body(
                                  12.5,
                                  color: FyColors.gray,
                                  height: 1.6,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(8, 15, 8, 14),
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: FyColors.rule),
                        bottom: BorderSide(color: FyColors.rule),
                      ),
                    ),
                    child: Column(
                      children: [
                        FyMono(
                          '${phase == FocusPhase.breakTime ? 'BREAK' : 'FOCUS'} / $totalMinutes MIN',
                          size: 10,
                          color: FyColors.dim,
                          spacing: 1.1,
                        ),
                        const SizedBox(height: 2),
                        FySettle(
                          timeText,
                          style: FyDesignType.stat(
                            FyColors.ink,
                            size: 58,
                          ).copyWith(height: 1.05),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          phase == FocusPhase.breakTime
                              ? '休息阶段'
                              : phase == FocusPhase.focus
                              ? (running ? '保持专注' : '已暂停，随时继续')
                              : '准备好了就开始',
                          style: FyType.body(
                            12,
                            color: running ? accent : FyColors.gray,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 13),
                        FyProgress(value: focus.progress),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (phase == FocusPhase.idle)
                    FyButton(
                      '开始专注',
                      icon: Icons.play_arrow_rounded,
                      expand: true,
                      onPressed: focus.start,
                    )
                  else if (running)
                    Row(
                      children: [
                        Expanded(
                          child: FyButton(
                            phase == FocusPhase.breakTime ? '暂停休息' : '暂停一下',
                            kind: FyButtonKind.ghost,
                            icon: Icons.pause_rounded,
                            expand: true,
                            onPressed: focus.pause,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FyButton(
                            phase == FocusPhase.breakTime ? '跳过休息' : '结束本轮',
                            icon: phase == FocusPhase.breakTime
                                ? Icons.skip_next_rounded
                                : Icons.stop_rounded,
                            expand: true,
                            onPressed: phase == FocusPhase.breakTime
                                ? focus.skipBreak
                                : focus.stop,
                          ),
                        ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: FyButton(
                            '继续专注',
                            icon: Icons.play_arrow_rounded,
                            expand: true,
                            onPressed: focus.resume,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FyButton(
                            phase == FocusPhase.breakTime ? '跳过休息' : '结束本轮',
                            kind: FyButtonKind.ghost,
                            icon: Icons.stop_rounded,
                            expand: true,
                            onPressed: phase == FocusPhase.breakTime
                                ? focus.skipBreak
                                : focus.stop,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            const SectionHeader(en: 'DURATION', title: '专注时长'),
            Opacity(
              opacity: phase == FocusPhase.idle && !running ? 1 : 0.45,
              child: IgnorePointer(
                ignoring: phase != FocusPhase.idle || running,
                child: FySegmented(
                  options: [
                    for (final preset in FocusController.focusPresets)
                      '$preset 分钟',
                  ],
                  current: presetIndex < 0 ? 1 : presetIndex,
                  onChanged: (index) => focus.setFocusMinutes(
                    FocusController.focusPresets[index],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            FyMono('只在准备开始时可以切换', size: 10.5, color: FyColors.dim),
            const SectionHeader(en: 'TODAY', title: '今天的小记录'),
            FyPanel(
              padding: const EdgeInsets.fromLTRB(15, 13, 15, 12),
              child: Row(
                children: [
                  Expanded(
                    child: FyStat(
                      '${focus.todayRounds}',
                      '完成轮数 · 轮',
                      accent: focus.todayRounds > 0,
                    ),
                  ),
                  Container(width: 1, height: 44, color: FyColors.rule),
                  const SizedBox(width: 14),
                  Expanded(
                    child: FyStat(
                      '${(focus.todayFocusSeconds / 60).round()}',
                      '专注时间 · 分钟',
                    ),
                  ),
                  Container(width: 1, height: 44, color: FyColors.rule),
                  const SizedBox(width: 14),
                  const Expanded(child: FyStat('5', '每轮休息 · 分钟')),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const FyNotice(
              '专注结束会自动进入 5 分钟休息并计入今日统计；中途结束本轮不计入。切到后台或锁屏再回来，会按真实时间继续结算。',
              tone: FyTone.info,
            ),
          ],
        );
      },
    );
  }
}
