import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import 'controllers/update_controller.dart';
import 'models.dart';
import 'widgets.dart';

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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FyCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: FyColors.accent.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.system_update_alt_rounded,
                          size: 19,
                          color: FyColors.accent,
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
                            Text(
                              '当前 v${update.currentVersion}（build ${update.currentBuild}）',
                              style: FyType.mono(10.5, color: FyColors.dim),
                            ),
                          ],
                        ),
                      ),
                      if (update.phase == UpdatePhase.upToDate)
                        const FyPill(
                          label: '已是最新',
                          color: FyColors.ok,
                          background: FyColors.okSoft,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.fromLTRB(11, 8, 4, 8),
                    decoration: BoxDecoration(
                      color: FyColors.panel2,
                      borderRadius: BorderRadius.circular(12),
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
                              Text(
                                '更新服务器 · 与桌面版同地址',
                                style: FyType.mono(9, color: FyColors.dim),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                update.serverUrl,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: FyType.body(
                                  11.5,
                                  color: FyColors.ink2,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: update.busy
                              ? null
                              : () => _editServer(context),
                          child: const Text('修改'),
                        ),
                      ],
                    ),
                  ),
                  if (latest != null && update.updateAvailable) ...[
                    const SizedBox(height: 11),
                    Text(
                      '发现新版本 v${latest.version}（build ${latest.build}） · '
                      '${formatBytes(latest.packageSize)}',
                      style: FyType.body(
                        13,
                        color: FyColors.accentWarm,
                        weight: FontWeight.w600,
                      ),
                    ),
                    if (latest.notes.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      for (final note in latest.notes.take(6))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            '• $note',
                            style: FyType.body(
                              11.5,
                              color: FyColors.gray,
                              height: 1.45,
                            ),
                          ),
                        ),
                    ],
                  ],
                  if (latest != null &&
                      update.updateAvailable &&
                      update.currentBuild < latest.minSupportedBuild) ...[
                    const SizedBox(height: 6),
                    Text(
                      '当前版本已低于服务器建议的最低构建号，请尽快更新。',
                      style: FyType.body(11.5, color: FyColors.danger),
                    ),
                  ],
                  const SizedBox(height: 11),
                  ..._action(context),
                  if (update.phase == UpdatePhase.downloading) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: update.progress,
                        minHeight: 6,
                        backgroundColor: FyColors.panel2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      update.progress == null
                          ? '正在下载更新包…'
                          : '正在下载 ${(update.progress! * 100).clamp(0, 100).toStringAsFixed(0)}% · '
                                '${formatBytes((update.progress! * (latest?.packageSize ?? 0)).round())}'
                                ' / ${formatBytes(latest?.packageSize ?? 0)}',
                      style: FyType.mono(10, color: FyColors.gray),
                    ),
                  ],
                  if (update.phase == UpdatePhase.checking) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '正在连接更新服务器并校验清单签名…',
                          style: FyType.body(11.5, color: FyColors.gray),
                        ),
                      ],
                    ),
                  ],
                  if (update.phase == UpdatePhase.readyToInstall) ...[
                    const SizedBox(height: 8),
                    Text(
                      '更新包已下载并通过 SHA-256 校验。点「安装更新」后会打开 Android 系统安装器；'
                      '如系统询问，请允许本应用「安装未知应用」。',
                      style: FyType.body(
                        11.5,
                        color: FyColors.gray,
                        height: 1.5,
                      ),
                    ),
                  ],
                  if (update.notice != null) ...[
                    const SizedBox(height: 9),
                    _Notice(text: update.notice!, danger: false),
                  ],
                  if (update.error != null) ...[
                    const SizedBox(height: 9),
                    _Notice(text: update.error!, danger: true),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    '更新来自桌面版同一更新服务器。清单使用 Ed25519 验签，APK 下载后校验 SHA-256；'
                    '仅在你点击检查/下载时访问网络。',
                    style: FyType.body(10.5, color: FyColors.dim, height: 1.5),
                  ),
                ],
              ),
            ),
          ],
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
                child: FilledButton.icon(
                  onPressed: update.busy
                      ? null
                      : () => unawaited(update.downloadUpdate()),
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: Text('下载更新 v${update.latest!.version}'),
                ),
              ),
              const SizedBox(width: 6),
              TextButton(
                onPressed: update.busy
                    ? null
                    : () => unawaited(update.checkForUpdate()),
                child: const Text('重查'),
              ),
            ],
          ),
        ];
      case UpdatePhase.downloading:
        return [
          Row(
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 8),
              Text(
                '正在下载 v${update.latest?.version ?? update.currentVersion}…',
                style: FyType.body(12, color: FyColors.gray),
              ),
            ],
          ),
        ];
      case UpdatePhase.readyToInstall:
        return [
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: update.busy
                      ? null
                      : () => unawaited(update.installDownloaded()),
                  icon: const Icon(Icons.install_mobile_rounded, size: 18),
                  label: Text(
                    '安装更新 v${update.downloadedVersion ?? update.latest?.version ?? ''}',
                  ),
                ),
              ),
              const SizedBox(width: 6),
              TextButton(
                onPressed: update.busy
                    ? null
                    : () => unawaited(update.checkForUpdate()),
                child: const Text('重查'),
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
              TextButton(
                onPressed: update.busy
                    ? null
                    : () => unawaited(update.checkForUpdate()),
                child: const Text('重新检查'),
              ),
            ],
          ),
        ];
      case UpdatePhase.error:
        return [
          OutlinedButton.icon(
            onPressed: update.busy
                ? null
                : () => unawaited(update.checkForUpdate()),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('重新检查更新'),
          ),
        ];
      case UpdatePhase.idle:
        return [
          FilledButton.icon(
            onPressed: update.busy
                ? null
                : () => unawaited(update.checkForUpdate()),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('检查更新'),
          ),
        ];
    }
  }

  Future<void> _editServer(BuildContext context) async {
    await showDialog<void>(
      context: context,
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
    return AlertDialog(
      title: const Text('更新服务器地址'),
      content: SingleChildScrollView(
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
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: _saving ? null : _restore,
          child: const Text('恢复默认'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('保存'),
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.danger});

  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: danger
            ? FyColors.danger.withValues(alpha: 0.1)
            : FyColors.okSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: danger
              ? FyColors.danger.withValues(alpha: 0.35)
              : FyColors.ok.withValues(alpha: 0.25),
        ),
      ),
      child: Text(
        text,
        style: FyType.body(
          11.5,
          color: danger ? FyColors.danger : FyColors.ok,
          height: 1.5,
        ),
      ),
    );
  }
}
