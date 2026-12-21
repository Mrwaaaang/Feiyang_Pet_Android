import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import 'controllers/update_controller.dart';
import 'fy/fy.dart';
import 'models.dart';

/// 「我的 → 软件更新」：检查、下载、安装 Android 更新。
class UpdatePanel extends StatelessWidget {
  const UpdatePanel({super.key, required this.update});

  final UpdateController update;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: update,
      builder: (context, _) {
        final latest = update.latest;
        final progress = update.progress ?? 0;
        return FyPanel(
          padding: const EdgeInsets.all(14),
          accentEdge:
              update.phase == UpdatePhase.available ||
              update.phase == UpdatePhase.readyToInstall,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    color: FyColors.accent,
                    child: const Icon(
                      Icons.system_update_alt_rounded,
                      size: 19,
                      color: FyColors.onAccent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '飞扬娘 · 随身版',
                          style: FyType.body(
                            14.5,
                            color: FyColors.ink,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        FyMono(
                          '当前 v${update.currentVersion}（build ${update.currentBuild}）',
                          size: 10,
                          color: FyColors.dim,
                        ),
                      ],
                    ),
                  ),
                  if (update.phase == UpdatePhase.upToDate)
                    const FyTag('已是最新', tone: FyTone.ok),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                decoration: BoxDecoration(
                  color: FyColors.panel2,
                  border: Border.all(color: FyColors.rule),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.dns_outlined,
                      size: 16,
                      color: FyColors.dim,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const FyMono(
                                '更新服务器',
                                size: 9,
                                color: FyColors.dim,
                              ),
                              const Spacer(),
                              FyMono('与桌面版同地址', size: 9, color: FyColors.dim),
                            ],
                          ),
                          const SizedBox(height: 3),
                          FyMono(
                            update.serverUrl,
                            size: 11,
                            color: FyColors.ink2,
                            maxLines: 2,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    FyButton(
                      '修改',
                      kind: FyButtonKind.ghost,
                      onPressed: update.busy
                          ? null
                          : () => _editServer(context),
                    ),
                  ],
                ),
              ),
              if (latest != null && update.updateAvailable) ...[
                const SizedBox(height: 11),
                Row(
                  children: [
                    FyTag(
                      '发现 v${latest.version} / ${latest.build}',
                      tone: FyTone.accent,
                    ),
                    const SizedBox(width: 8),
                    FyMono(
                      formatBytes(latest.packageSize),
                      size: 10.5,
                      color: FyColors.accentInk,
                    ),
                  ],
                ),
                if (latest.notes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final note in latest.notes.take(6))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FyMono('-', size: 11, color: FyColors.dim),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              note,
                              style: FyType.body(
                                11.5,
                                color: FyColors.gray,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
              if (latest != null &&
                  update.updateAvailable &&
                  update.currentBuild < latest.minSupportedBuild) ...[
                const SizedBox(height: 6),
                const FyNotice('当前版本已低于服务器建议的最低构建号，请尽快更新。', tone: FyTone.warn),
              ],
              const SizedBox(height: 11),
              ..._action(context),
              if (update.phase == UpdatePhase.downloading) ...[
                const SizedBox(height: 10),
                FyProgress(value: update.progress),
                const SizedBox(height: 6),
                FyMono(
                  '正在下载 ${(progress * 100).clamp(0, 100).toStringAsFixed(0)}% / '
                  '${formatBytes((progress * (latest?.packageSize ?? 0)).round())}'
                  ' / ${formatBytes(latest?.packageSize ?? 0)}',
                  size: 10,
                  color: FyColors.gray,
                ),
              ],
              if (update.phase == UpdatePhase.checking) ...[
                const SizedBox(height: 9),
                const FyProgress(),
                const SizedBox(height: 6),
                const FyMono(
                  '正在连接更新服务器并校验清单签名…',
                  size: 10.5,
                  color: FyColors.gray,
                ),
              ],
              if (update.phase == UpdatePhase.readyToInstall) ...[
                const SizedBox(height: 8),
                Text(
                  '更新包已下载并通过 SHA-256 校验。点「安装更新」后会打开 Android 系统安装器；'
                  '如系统询问，请允许本应用「安装未知应用」。',
                  style: FyType.body(11.5, color: FyColors.gray, height: 1.5),
                ),
              ],
              if (update.notice != null) ...[
                const SizedBox(height: 9),
                FyNotice(update.notice!, tone: FyTone.ok),
              ],
              if (update.error != null) ...[
                const SizedBox(height: 9),
                FyNotice(
                  update.error!,
                  tone: FyTone.danger,
                  actionLabel: '重试',
                  onTap: update.busy
                      ? null
                      : () => unawaited(update.checkForUpdate()),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                '更新来自桌面版同一更新服务器。清单使用 Ed25519 验签，APK 下载后校验 SHA-256；'
                '仅在你点击检查/下载时访问网络。',
                style: FyType.body(10.5, color: FyColors.dim, height: 1.5),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _action(BuildContext context) {
    switch (update.phase) {
      case UpdatePhase.checking:
        return const [SizedBox.shrink()];
      case UpdatePhase.available:
        return [
          Row(
            children: [
              Expanded(
                child: FyButton(
                  '下载更新 v${update.latest!.version}',
                  icon: Icons.download_rounded,
                  expand: true,
                  busy: update.busy,
                  onPressed: () => unawaited(update.downloadUpdate()),
                ),
              ),
              const SizedBox(width: 8),
              FyButton(
                '重查',
                kind: FyButtonKind.ghost,
                onPressed: update.busy
                    ? null
                    : () => unawaited(update.checkForUpdate()),
              ),
            ],
          ),
        ];
      case UpdatePhase.downloading:
        return [
          FyMono(
            '正在下载 v${update.latest?.version ?? update.currentVersion}…',
            size: 12,
            color: FyColors.gray,
          ),
        ];
      case UpdatePhase.readyToInstall:
        return [
          Row(
            children: [
              Expanded(
                child: FyButton(
                  '安装更新 v${update.downloadedVersion ?? update.latest?.version ?? ''}',
                  icon: Icons.install_mobile_rounded,
                  expand: true,
                  busy: update.busy,
                  onPressed: () => unawaited(update.installDownloaded()),
                ),
              ),
              const SizedBox(width: 8),
              FyButton(
                '重查',
                kind: FyButtonKind.ghost,
                onPressed: update.busy
                    ? null
                    : () => unawaited(update.checkForUpdate()),
              ),
            ],
          ),
        ];
      case UpdatePhase.upToDate:
        return [
          Row(
            children: [
              const Icon(Icons.verified_rounded, size: 17, color: FyColors.ok),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '已是最新版本 v${update.latest?.version ?? update.currentVersion}。',
                  style: FyType.body(12, color: FyColors.ok),
                ),
              ),
              FyButton(
                '重新检查',
                kind: FyButtonKind.ghost,
                onPressed: update.busy
                    ? null
                    : () => unawaited(update.checkForUpdate()),
              ),
            ],
          ),
        ];
      case UpdatePhase.error:
        return [
          FyButton(
            '重新检查更新',
            kind: FyButtonKind.ghost,
            icon: Icons.refresh_rounded,
            expand: true,
            onPressed: update.busy
                ? null
                : () => unawaited(update.checkForUpdate()),
          ),
        ];
      case UpdatePhase.idle:
        return [
          FyButton(
            '检查更新',
            icon: Icons.refresh_rounded,
            expand: true,
            onPressed: update.busy
                ? null
                : () => unawaited(update.checkForUpdate()),
          ),
        ];
    }
  }

  Future<void> _editServer(BuildContext context) async {
    await showFyDialog<void>(
      context,
      builder: (_) => _ServerDialog(update: update),
    );
  }
}

class _ServerDialog extends StatefulWidget {
  const _ServerDialog({required this.update});

  final UpdateController update;

  @override
  State<_ServerDialog> createState() => _ServerDialogState();
}

class _ServerDialogState extends State<_ServerDialog> {
  late final TextEditingController _controller;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.update.serverUrl);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.update.setServerUrl(_controller.text);
      if (mounted) Navigator.of(context).pop();
    } on UpdateException catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error.message;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '保存失败：$error';
        });
      }
    }
  }

  Future<void> _restore() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.update.resetServerUrl();
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '恢复默认失败：$error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FyDialog(
      title: '更新服务器地址',
      en: 'UPDATE SERVER',
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '默认与桌面版使用同一地址：\n$kDefaultUpdateServer',
              style: FyType.body(12, color: FyColors.gray, height: 1.5),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _controller,
              autofocus: true,
              enabled: !_saving,
              keyboardType: TextInputType.url,
              autocorrect: false,
              style: FyType.mono(12, color: FyColors.ink),
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: '服务器根地址',
                hintText: kDefaultUpdateServer,
                helperText: '清单路径：$kAndroidUpdatePath',
                helperMaxLines: 2,
                errorText: _error,
                errorMaxLines: 4,
              ),
            ),
          ],
        ),
      ),
      actions: [
        FyButton(
          '取消',
          kind: FyButtonKind.ghost,
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
        ),
        FyButton(
          '恢复默认',
          kind: FyButtonKind.ghost,
          onPressed: _saving ? null : _restore,
        ),
        FyButton('保存', busy: _saving, onPressed: _saving ? null : _save),
      ],
    );
  }
}
