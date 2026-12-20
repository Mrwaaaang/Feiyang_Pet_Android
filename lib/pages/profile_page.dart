import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../chat_sheets.dart';
import '../controllers/chat_controller.dart';
import '../controllers/update_controller.dart';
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
          subtitle: 'PROFILE · SETTINGS',
          children: [
            FyCard(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
              borderColor: FyColors.accent.withValues(alpha: 0.25),
              child: Row(
                children: [
                  Container(
                    width: 96,
                    height: 132,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF2C1D1A), Color(0xFF191A1F)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.bottomCenter,
                    child: const MascotImage(
                      'assets/images/mascot/smile_sm.webp',
                      height: 126,
                    ),
                  ),
                  const SizedBox(width: 14),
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
                            const FyPill(label: '随身版'),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'FEIYANG · ANDROID · v${update.currentVersion}',
                          style: FyType.mono(
                            9.5,
                            color: FyColors.dim,
                            letterSpacing: 0.5,
                          ),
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
                        const SizedBox(height: 10),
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
                              background: FyColors.okSoft,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const SectionHeader(title: '聊天设置', caption: '离线本地模型'),
            FyCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _SettingTile(
                    icon: Icons.tune_rounded,
                    iconColor: FyColors.accentWarm,
                    title: '自定义性格',
                    subtitle: chat.personality,
                    onTap: () => showPersonalityDialog(context, chat),
                  ),
                  const Divider(height: 1, indent: 58),
                  _SettingTile(
                    icon: Icons.memory_rounded,
                    iconColor: FyColors.info,
                    title: '本地模型管理',
                    subtitle: modelStatus,
                    onTap: () => showModelSheet(context, chat),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const SectionHeader(title: '软件更新', caption: '与桌面版同地址'),
            UpdatePanel(update: update),
            const SizedBox(height: 20),
            const SectionHeader(
              title: '数据与隐私',
              caption: 'Know where your data lives',
            ),
            FyCard(
              padding: const EdgeInsets.all(15),
              child: Column(
                children: [
                  const _PrivacyRow(
                    icon: Icons.offline_bolt_outlined,
                    text: '聊天由本机 llama.cpp 推理，模型和对话不离开手机；只有你主动下载模型时才会访问网络。',
                  ),
                  const SizedBox(height: 12),
                  const _PrivacyRow(
                    icon: Icons.storage_rounded,
                    text: '专注记录、课表、自定义性格和模型路径保存在本机；没有账号系统、广告或遥测 SDK。',
                  ),
                  const SizedBox(height: 12),
                  const _PrivacyRow(
                    icon: Icons.delete_outline_rounded,
                    text: '卸载 App 或在系统设置中清除应用数据，会连同已下载的模型一起移除。',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const SectionHeader(title: '关于', caption: '开源与致谢'),
            FyCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _SettingTile(
                    icon: Icons.auto_awesome_rounded,
                    iconColor: FyColors.accentWarm,
                    title: '飞扬娘 · 随身版',
                    subtitle:
                        '版本 ${update.currentVersion}（build ${update.currentBuild}） · 来自飞扬娘桌面助手',
                  ),
                  const Divider(height: 1, indent: 58),
                  _SettingTile(
                    icon: Icons.description_outlined,
                    iconColor: FyColors.ok,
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
                          '推荐模型：Gemma 3 1B（Google, Gemma Terms of Use）\n'
                          '课表/专注/聊天等本地数据不上传。',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Center(
              child: Text(
                'MADE FOR QUIET COMPANIONSHIP · AGPL-3.0',
                style: FyType.mono(
                  8.5,
                  color: FyColors.dim,
                  letterSpacing: 0.9,
                ),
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: FyColors.panel2,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: FyColors.gray),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              text,
              style: FyType.body(12.5, color: FyColors.gray, height: 1.55),
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 10),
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
      ),
    );
  }
}
