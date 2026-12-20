import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../controllers/focus_controller.dart';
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
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('完成一轮专注！休息 5 分钟，喝口水吧。')));
    } else if (_lastPhase == FocusPhase.breakTime &&
        focus.phase == FocusPhase.idle) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('休息结束，准备好再开始下一轮。')));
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
        return FyPageBody(
          title: '专注',
          subtitle: 'FOCUS · POMODORO',
          trailing: FyPill(
            label: '今日 ${focus.todayRounds} 轮',
            icon: Icons.local_fire_department_outlined,
            color: FyColors.accentWarm,
            background: FyColors.accentSoft,
            fontSize: 11.5,
          ),
          children: [
            FyCard(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
              borderColor: accent.withValues(alpha: 0.28),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      MascotImage(focus.mascotAsset, height: 86),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FyPill(
                              label: focus.phaseLabel,
                              icon: phase == FocusPhase.breakTime
                                  ? Icons.coffee_outlined
                                  : Icons.center_focus_strong_rounded,
                              color: accent,
                              background: accent.withValues(alpha: 0.14),
                              fontSize: 11.5,
                            ),
                            const SizedBox(height: 8),
                            Text(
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
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: 220,
                    height: 220,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 212,
                          height: 212,
                          child: CircularProgressIndicator(
                            value: focus.progress,
                            strokeWidth: 8,
                            strokeCap: StrokeCap.round,
                            color: accent,
                            backgroundColor: FyColors.rule,
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${phase == FocusPhase.breakTime ? 'BREAK' : 'FOCUS'} · $totalMinutes MIN',
                              style: FyType.mono(
                                9.5,
                                color: FyColors.dim,
                                letterSpacing: 1.2,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              timeText,
                              style:
                                  FyType.display(
                                    54,
                                    color: FyColors.ink,
                                    weight: FontWeight.w700,
                                    height: 1.05,
                                  ).copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                            const SizedBox(height: 6),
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
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (phase == FocusPhase.idle) ...[
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: focus.start,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('开始专注'),
                          ),
                        ),
                      ] else if (running) ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: focus.pause,
                            icon: const Icon(Icons.pause_rounded),
                            label: Text(
                              phase == FocusPhase.breakTime ? '暂停休息' : '暂停一下',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: phase == FocusPhase.breakTime
                                ? focus.skipBreak
                                : focus.stop,
                            icon: Icon(
                              phase == FocusPhase.breakTime
                                  ? Icons.skip_next_rounded
                                  : Icons.stop_rounded,
                            ),
                            label: Text(
                              phase == FocusPhase.breakTime ? '跳过休息' : '结束本轮',
                            ),
                          ),
                        ),
                      ] else ...[
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: focus.resume,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('继续专注'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: focus.stop,
                            icon: const Icon(Icons.stop_rounded),
                            label: Text(
                              phase == FocusPhase.breakTime ? '跳过休息' : '结束本轮',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionHeader(title: '专注时长', caption: '只在准备开始时可以切换'),
            Row(
              children: [
                for (final preset in FocusController.focusPresets) ...[
                  Expanded(
                    child: _PresetButton(
                      minutes: preset,
                      selected: focus.focusMinutes == preset,
                      enabled: phase == FocusPhase.idle && !running,
                      onTap: () => focus.setFocusMinutes(preset),
                    ),
                  ),
                  if (preset != FocusController.focusPresets.last)
                    const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 18),
            const SectionHeader(title: '今天的小记录', caption: '只保存在这台手机上'),
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    icon: Icons.check_circle_outline_rounded,
                    color: FyColors.ok,
                    value: '${focus.todayRounds}',
                    label: '完成轮数',
                    unit: '轮',
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _StatTile(
                    icon: Icons.schedule_rounded,
                    color: FyColors.work,
                    value: '${(focus.todayFocusSeconds / 60).round()}',
                    label: '专注时间',
                    unit: '分钟',
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _StatTile(
                    icon: Icons.coffee_outlined,
                    color: FyColors.info,
                    value: '5',
                    label: '每轮休息',
                    unit: '分钟',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            FyCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lightbulb_outline_rounded,
                    size: 18,
                    color: FyColors.warn,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      '专注结束会自动进入 5 分钟休息并计入今日统计；中途结束本轮不计入。切到后台或锁屏再回来，会按真实时间继续结算。',
                      style: FyType.body(12, color: FyColors.gray, height: 1.6),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PresetButton extends StatelessWidget {
  const _PresetButton({
    required this.minutes,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final int minutes;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: Ink(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: selected ? FyColors.accentSoft : FyColors.panel,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? FyColors.accent : FyColors.rule,
              ),
            ),
            child: Column(
              children: [
                Text(
                  '$minutes',
                  style: FyType.display(
                    23,
                    color: selected ? FyColors.accentWarm : FyColors.ink,
                    weight: FontWeight.w700,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 3),
                Text('分钟', style: FyType.body(11, color: FyColors.dim)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.unit,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return FyCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
      child: Column(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 7),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: FyType.display(
                    21,
                    color: FyColors.ink,
                    weight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
                TextSpan(
                  text: ' $unit',
                  style: FyType.body(10, color: FyColors.gray),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: FyType.body(10.5, color: FyColors.dim),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
