import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import 'fy/fy.dart';

/// 面板：静态块为直角细线面板；可点的块用对角双切角 + 按下左缘色条擦入。
class FyCard extends StatelessWidget {
  const FyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.borderColor,
    this.radius = 18,
    this.cut = false,
    this.accentEdge = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;

  /// 兼容旧调用；fy-ui 不使用圆角。
  final double radius;

  /// 大块重点容器左上大切角 22。
  final bool cut;

  /// 左侧 3px 强调边（当前块 / 重点）。
  final bool accentEdge;

  @override
  Widget build(BuildContext context) {
    final bg = color ?? FyColors.panel;
    final line = borderColor ?? FyColors.rule;
    if (onTap == null) {
      if (cut) {
        final shape = FyCutBorder(
          topLeft: Fy.cutLarge,
          side: BorderSide(color: line),
        );
        return ClipPath(
          clipper: ShapeBorderClipper(shape: shape),
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: ShapeDecoration(color: bg, shape: shape),
                ),
              ),
              if (accentEdge)
                const Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 3,
                  child: ColoredBox(color: FyColors.accent),
                ),
              Padding(
                padding: padding.add(EdgeInsets.only(left: accentEdge ? 3 : 0)),
                child: child,
              ),
            ],
          ),
        );
      }
      return Container(
        padding: padding,
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            top: BorderSide(color: line),
            right: BorderSide(color: line),
            bottom: BorderSide(color: line),
            left: BorderSide(
              color: accentEdge ? FyColors.accent : line,
              width: accentEdge ? 3 : 1,
            ),
          ),
        ),
        child: child,
      );
    }
    return _FyTapSurface(
      onTap: onTap!,
      padding: padding,
      background: bg,
      borderColor: line,
      accentEdge: accentEdge,
      child: child,
    );
  }
}

class _FyTapSurface extends StatefulWidget {
  const _FyTapSurface({
    required this.onTap,
    required this.padding,
    required this.background,
    required this.borderColor,
    required this.accentEdge,
    required this.child,
  });

  final VoidCallback onTap;
  final EdgeInsetsGeometry padding;
  final Color background;
  final Color borderColor;
  final bool accentEdge;
  final Widget child;

  @override
  State<_FyTapSurface> createState() => _FyTapSurfaceState();
}

class _FyTapSurfaceState extends State<_FyTapSurface> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final shape = FyCutBorder.click(
      side: BorderSide(color: widget.borderColor),
    );
    final duration = Fy.d(context, Fy.row);
    final barOn = _pressed || widget.accentEdge;
    return ClipPath(
      clipper: ShapeBorderClipper(shape: shape),
      child: Material(
        color: widget.background,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (value) {
            if (_pressed != value) setState(() => _pressed = value);
          },
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: barOn ? 1.0 : 0.0,
                        end: barOn ? 1.0 : 0.0,
                      ),
                      duration: duration,
                      curve: Fy.snap,
                      builder: (context, v, child) => Transform.scale(
                        scaleY: v,
                        alignment: Alignment.centerLeft,
                        child: child,
                      ),
                      child: const SizedBox(
                        width: 3,
                        height: double.infinity,
                        child: ColoredBox(color: FyColors.accent),
                      ),
                    ),
                  ),
                ),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: _pressed ? 6.0 : 0.0,
                  end: _pressed ? 6.0 : 0.0,
                ),
                duration: duration,
                curve: Fy.snap,
                builder: (context, dx, child) =>
                    Transform.translate(offset: Offset(dx, 0), child: child),
                child: Padding(padding: widget.padding, child: widget.child),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 分区标题：细线 + 英文眉标（// SCHEDULE）+ 粗中文。
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.en = 'SECTION',
    this.trailing,
    this.first = false,
  });

  final String title;

  /// 英文眉标，是中文标题的直译（SCHEDULE / FOCUS / CHAT）。
  final String en;
  final Widget? trailing;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(top: first ? 0 : 16, bottom: 10),
      decoration: BoxDecoration(
        border: first
            ? null
            : const Border(top: BorderSide(color: FyColors.rule)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          FyEyebrow(en, slash: true),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              title,
              style: FyType.body(
                15,
                color: FyColors.ink,
                weight: FontWeight.w700,
                height: 1.3,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// 状态标签：直角细框 + 等宽小字；红色只做当前/重点的实心填充。
class FyPill extends StatelessWidget {
  const FyPill({
    super.key,
    required this.label,
    this.icon,
    this.color = FyColors.accentWarm,
    this.background = FyColors.accentSoft,
    this.fontSize = 11,
  });

  final String label;
  final IconData? icon;
  final Color color;
  final Color background;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final filled = color == FyColors.accent && background == FyColors.accent;
    final tone = filled ? FyColors.onAccent : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: filled ? FyColors.accent : FyColors.panel2,
        border: filled
            ? null
            : Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 1, color: tone),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: FyType.mono(
              fontSize,
              color: tone,
              weight: FontWeight.w500,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

class MascotImage extends StatelessWidget {
  const MascotImage(this.asset, {super.key, this.height = 150});

  final String asset;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      asset,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (context, error, stackTrace) => Icon(
        Icons.pets_rounded,
        size: height * 0.5,
        color: FyColors.accentWarm,
      ),
    );
  }
}

/// 页面滚动骨架：眉标 + 粗中文标题 + 分块入场（FyIn，60ms 错开，上限 4 档）。
class FyPageBody extends StatelessWidget {
  const FyPageBody({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.children,
    this.controller,
    this.bottomPadding = 28,
    this.animateChildren = true,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;
  final ScrollController? controller;
  final double bottomPadding;

  /// 默认把每个子块包一层 FyIn；需要自己编排 FyPower/FyIn 的页面可关掉。
  final bool animateChildren;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return ListView(
      controller: controller,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: EdgeInsets.fromLTRB(
        Fy.pagePad,
        top + 8,
        Fy.pagePad,
        bottomPadding,
      ),
      children: [
        FyIn(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: FyPair(
                    (subtitle ?? 'PAGE').toUpperCase(),
                    title,
                    size: 24,
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
        if (animateChildren)
          for (var i = 0; i < children.length; i++)
            FyIn(index: math.min(i + 1, 4), child: children[i])
        else
          ...children,
      ],
    );
  }
}

/// 44px 触控图标按钮（fy 的无外框按下变灰，带 Tooltip / Semantics）。
class FyIconAction extends StatelessWidget {
  const FyIconAction({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: FyIconButton(
        icon: icon,
        onTap: onPressed,
        label: tooltip,
        size: 20,
      ),
    );
  }
}

/// 通用空状态：斜线纹框 + 一句完整的话 + 可选下一步。
class FyEmptyState extends StatelessWidget {
  const FyEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.action,
  });

  final IconData icon;
  final String title;
  final String description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return FyEmpty(
      title,
      subtitle: description,
      action: action,
      mascot: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Icon(icon, color: FyColors.dim, size: 26),
      ),
    );
  }
}
