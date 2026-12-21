import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../chat_sheets.dart';
import '../controllers/chat_controller.dart';
import '../controllers/update_controller.dart';
import '../fy/fy.dart';
import '../update_panel.dart';
import '../widgets.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.chat, required this.update});

  final ChatController chat;
  final UpdateController update;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: chat,
      builder: (context, _) {
        final modelStatus = chat.isModelLoaded
            ? '${chat.supportsImages ? '多模态已加载' : '已加载'} · ${chat.modelFileName}'
            : chat.hasModelFile
            ? '已下载 · 点击加载 ${chat.displayModelName}'
            : '未下载 · 轻量 1B 或 Gemma 4 E2B 多模态';
        return FyPageBody(
          title: '我的',
          subtitle: 'PROFILE',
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
          children: [
            FyCard(
              cut: true,
              accentEdge: true,
              padding: const EdgeInsets.fromLTRB(15, 14, 14, 15),
              child: Row(
                children: [
                  Container(
                    width: 96,
                    height: 132,
                    color: FyColors.panel2,
                    alignment: Alignment.bottomCenter,
                    child: const MascotImage(
                      'assets/images/mascot/smile_sm.webp',
                      height: 126,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '飞扬娘',
                              style: FyType.body(
                                21,
                                color: FyColors.ink,
                                weight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 7),
                            const FyTag('随身版', tone: FyTone.accent),
                          ],
                        ),
                        const SizedBox(height: 3),
                        FyMono(
                          'FEIYANG / ANDROID / v${update.currentVersion}',
                          size: 9.5,
                          color: FyColors.dim,
                          spacing: 0.35,
                        ),
                        const SizedBox(height: 9),
                        Text(
                          '把桌面上的那只飞扬娘装进口袋：离线聊天/看图、专注陪伴和不会丢的课表。',
                          style: FyType.body(
                            12.5,
                            color: FyColors.gray,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 9),
                        const Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            FyPill(
                              label: '本地优先',
                              icon: Icons.phone_android_rounded,
                              color: FyColors.accentWarm,
                            ),
                            FyPill(
                              label: '对话不上传',
                              icon: Icons.lock_outline_rounded,
                              color: FyColors.ok,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SectionHeader(en: 'CHAT', title: '聊天设置'),
            FyPanel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _SettingRow(
                    icon: Icons.tune_rounded,
                    title: '自定义性格',
                    subtitle: chat.personality,
                    onTap: () => showPersonalityDialog(context, chat),
                  ),
                  _SettingRow(
                    icon: Icons.memory_rounded,
                    title: '本地模型管理',
                    subtitle: modelStatus,
                    onTap: () => showModelSheet(context, chat),
                  ),
                ],
              ),
            ),
            const SectionHeader(en: 'UPDATES', title: '软件更新'),
            UpdatePanel(update: update),
            const SectionHeader(en: 'PRIVACY', title: '数据与隐私'),
            FyPanel(
              padding: const EdgeInsets.fromLTRB(13, 5, 13, 5),
              child: Column(
                children: const [
                  _PrivacyRow(
                    icon: Icons.offline_bolt_outlined,
                    text: '聊天由本机 llama.cpp 推理，模型、对话和图片不离开手机；只有你主动下载模型/检查更新时才会访问网络。',
                  ),
                  _PrivacyRow(
                    icon: Icons.storage_rounded,
                    text: '专注记录、课表、自定义性格和模型路径保存在本机；没有账号系统、广告或遥测 SDK。',
                  ),
                  _PrivacyRow(
                    icon: Icons.delete_outline_rounded,
                    text: '卸载 App 或在系统设置中清除应用数据，会连同已下载的模型一起移除。',
                  ),
                ],
              ),
            ),
            const SectionHeader(en: 'ABOUT', title: '关于'),
            FyPanel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _SettingRow(
                    icon: Icons.auto_awesome_rounded,
                    title: '飞扬娘 · 随身版',
                    subtitle:
                        '版本 ${update.currentVersion} / build ${update.currentBuild} / 来自飞扬娘桌面助手',
                  ),
                  _SettingRow(
                    icon: Icons.description_outlined,
                    title: '开源许可与致谢',
                    subtitle:
                        'AGPL-3.0 · llama.cpp/llamadart (MIT) · Gemma Terms',
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: '飞扬娘 · 随身版',
                      applicationVersion:
                          '${update.currentVersion}+${update.currentBuild}',
                      applicationLegalese:
                          'AGPL-3.0 · 角色形象初稿 MisakaMikotoOmO\n'
                          '本地推理：llamadart / llama.cpp (MIT)\n'
                          '推荐模型：Gemma 3 1B / Gemma 4 E2B（Google, Gemma Terms of Use）\n'
                          '课表/专注/聊天等本地数据不上传。',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Center(
              child: FyMono(
                'MADE FOR QUIET COMPANIONSHIP / AGPL-3.0',
                size: 8.5,
                color: FyColors.dim,
                spacing: 0.8,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PrivacyRow extends StatelessWidget {
  const _PrivacyRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: FyColors.rule)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: FyColors.dim),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: FyType.body(12.5, color: FyColors.gray, height: 1.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return FyPressRow(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      child: Row(
        children: [
          Icon(icon, size: 19, color: FyColors.gray),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: FyType.body(
                    14,
                    color: FyColors.ink,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FyType.body(11.5, color: FyColors.dim, height: 1.4),
                ),
              ],
            ),
          ),
          if (onTap != null)
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 19,
                color: FyColors.dim,
              ),
            ),
        ],
      ),
    );
  }
}
