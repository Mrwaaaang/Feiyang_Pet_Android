# Android 更新服务器

Android 版与桌面版共用同一个更新服务器地址：

```
https://feiyangup.misakamikoto.com.cn
```

服务器已在 **FeiyangUpdateServer v1.0.1** 新增 Android 通道；原有 Windows x64/arm64 与 DLC 数据、路由和签名规则保持不变。

## 路由

| 方法与路径 | 用途 |
|---|---|
| `GET /api/update/android/stable.json` | Android 稳定通道清单（Ed25519 签名封装） |
| `GET /files/...` | APK / 更新包静态文件（支持单段 Range 与哈希校验） |
| `GET /health` | 新增 `updateAndroid: {version, build}`；原 `update`（Windows x64）与 `updateArm64` 保留 |
| `GET /api/update/windows-x64/stable.json` | 桌面 Windows x64（不变） |
| `GET /api/update/windows-arm64/stable.json` | 桌面 Windows ARM64（不变） |
| `GET /api/dlc/catalog.json` | 桌面 DLC（不变） |

数据目录布局（相对更新服务器根目录）：

```text
data/update/android/stable.json
data/files/update/android/FeiyangPet-Android-v1.1.0.apk
```

## 清单封装

与桌面相同的签名封装：

```json
{
  "schema": 1,
  "keyId": "feiyang-local-v1",
  "payload": "<base64(UTF-8 JSON)>",
  "signature": "<base64(Ed25519 over raw payload bytes)>"
}
```

Ed25519 公钥（客户端内置，与桌面共用）：

```
e43v4RfO/2xtdhXxGpdnhRxZ1TgckdZzt0SPsfdOXI8=
```

`payload` 的规范 JSON 使用 `sort_keys=True, separators=(",", ":"), ensure_ascii=False`；签名覆盖原始 payload 字节。Android 清单字段：

```json
{
  "schema": 1,
  "channel": "stable",
  "platform": "android",
  "version": "1.1.0",
  "build": 2,
  "minSupportedBuild": 1,
  "publishedAt": "2026-12-21T02:04:23+0800",
  "notes": ["更新说明，一行一条"],
  "package": {
    "url": "/files/update/android/FeiyangPet-Android-v1.1.0.apk",
    "sha256": "aab15a4b7831e028e9d4f4f46fbd8994712a653b49e586f6433c20fdd1b0d574",
    "size": 106002908
  }
}
```

Android 客户端校验：

1. 解析封装 → 查 `keyId` 公钥 → Ed25519 验签原始 payload 字节 → 解析 JSON。
2. 平台必须为 `android`；`build` 为整数；`package.url` 解析为 HTTP(S)；`sha256` 为 64 位十六进制；`size > 0`。
3. 比较清单 `build` 与本机 `kAppBuild`（v1.1.0 = 2）：大于才提示更新。
4. 下载到应用文档目录 `updates/FeiyangPet-Android-v<version>.apk.part` → 核对收到的字节数 → SHA-256 → 重命名为最终文件 → 调起系统安装器。`build` 相同且本机已有哈希正确的同名 APK 时直接复用，不重复下载。

## 发布新版本

1. 把 `pubspec.yaml` 的 `version` 改为 `x.y.z+build`，同步 `lib/controllers/update_controller.dart` 的 `kAppVersion` / `kAppBuild`。
2. `flutter build apk --release --target-platform android-arm64,android-x64`。
3. 用仓库外的签名私钥生成清单（私钥不提交到 git，也不进 APK）：

   ```powershell
   .\.tools\server-venv\Scripts\python.exe tool\publish_android_manifest.py `
     --apk dist\FeiyangPet-Android-v1.1.0.apk `
     --version 1.1.0 --build 2 --min-supported 1 `
     --notes-file release-notes.txt `
     --private-key .\.tools\update-keys\ed25519_private.key `
     --output dist\android-stable.json
   ```

   `tool/publish_android_manifest.py` 依赖 `cryptography`。脚本会计算 APK 的 SHA-256 与大小，生成 `/files/update/android/FeiyangPet-Android-v<version>.apk` 路径的清单；也可用 `--url` 自定义仍在 `/files/...` 下的路径。

4. 将 APK、清单放入更新服务器的数据目录；替换 `FeiyangUpdateServer.exe`（v1.0.1 或更新）后重启服务。
5. 验证：

   ```powershell
   Invoke-RestMethod https://feiyangup.misakamikoto.com.cn/health
   Invoke-WebRequest https://feiyangup.misakamikoto.com.cn/api/update/android/stable.json
   ```

   `health.updateAndroid` 应为 `{version, build}`；用 `curl -r 0-15` 确认 APK 支持 Range/HTTP 206；完整下载后核对大小与 SHA-256。


## 发布写入注意：清单变短必须截断/原子替换（v1.3.1 事故经验）

- 2026-12-21 发布 v1.3.1（2209 bytes）时，发布端直接 `Copy-Item` 覆盖共享盘上较长的 v1.3.0 清单（2709 bytes）后，`Z:\FeiyangUpdateServer\data\update\android\stable.json` 残留了 501 bytes 旧尾部。DESKTOP-MFTL3N0 首次运行部署脚本在第 21 行 `ConvertFrom-Json` 报 `Invalid JSON primitive`（退出码 1，未改目标机）；对端确认前 2209 bytes 为完整签名对象后截断修复（修复后清单 2209 bytes，SHA-256 `dafeb817203bbf8bfa92294a874d6947763787aaae489bad844431d382d2a8a5`），原样重跑部署脚本成功，health 为 1.3.1/5。损坏备份在目标机 `mesh-receive-task\android-131-deploy\stable.json.android-1.3.1.CORRUPT-original.bak`。
- **以后发布请改用同目录临时文件 + 原子替换**，不要直接覆盖共享盘旧清单：
  ```powershell
  # tool/stage_android_release.ps1（仓库内）或 work/server-bundle/stage-android-release.ps1
  powershell -NoProfile -ExecutionPolicy Bypass -File tool\stage_android_release.ps1 `
    -ApkPath dist\FeiyangPet-Android-v1.3.1.apk `
    -ManifestPath dist\android-stable.json `
    -ServerRoot Z:\FeiyangUpdateServer `
    -LocalMirror work\server-bundle
  ```
  脚本会先验证清单是单个规范 JSON 对象、payload platform 与 APK 大小/SHA-256；把 APK/清单写到同目录 GUID 临时文件，`Move-Item -Force` 原子替换，并在 SMB 不截断时回退 `SetLength(0)` + 写入；最后回读长度/SHA-256 并核对目标签名。已用 Windows PowerShell 5.1 自测：把含 2709-byte v1.3.0 的目录替换为 v1.3.1 后，目标精确为 2209 bytes、SHA-256 一致。
- 部署端 `finish-deploy-android-v110.ps1` 会在写目标前 `Remove-Item` 旧清单再 `WriteAllBytes` 并校验签名；若共享盘源清单已是坏 JSON，它会在读取阶段拒绝，不会覆盖目标机。
- 当前生产状态：`health.updateAndroid = 1.3.1/5`，`update = 0.5.4/9`，公网 Android 清单 2209 bytes / 1.3.1 / build 5 / 6 条说明（v1.3.1 修复后回读确认）。

## 本次部署记录

- 服务器 exe 由 `server_source/update_server.py` 用 PyInstaller 6.22.3 打成单文件 `FeiyangUpdateServer.exe`（v1.0.1，支持 Android 路由与 `health.updateAndroid`）。
- 数据同步/重启脚本：`work/server-bundle/finish-deploy-android-v110.ps1`（本机工作区，不属于 Android 仓库）；它保留旧 exe 为 `.bak-before-android`，保留 Windows/DLC 数据。
- 公网地址仍为 `https://feiyangup.misakamikoto.com.cn`；`health.update` 保持桌面 `0.5.4/9`。

### v1.2.0（多模态模型档位）

- Android 清单 `version 1.2.0 / build 3`，APK 大小 `106,396,536` 字节，SHA-256
  `af284dd54a63912338cd49e50102b7d5d114f5c8fd8ba5d96ba71f2aad3f036f`；
  文件 `/files/update/android/FeiyangPet-Android-v1.2.0.apk`。
- 新模型（不在清单内，通过 `/models/mobile/` 静态路径托管）：
  - `/models/mobile/gemma-4-E2B-it-Q4_0.gguf`，2,841,481,184 bytes，SHA-256 `8e30dff3ac4c8434c49a7036fa15564bdbb6044e42bf04550bf1a096ad7e6a52`
  - `/models/mobile/mmproj-gemma-4-E2B-it-Q8_0.gguf`，557,368,096 bytes，SHA-256 `042cc2561806cd3b5cb5efb25cab76911e3100c43cc09d854904f921924b1429`
  - 来源 `ggml-org/gemma-4-E2B-it-GGUF`（ModelScope 官方镜像分段下载并校验官方 SHA-256），放在共享模型目录 `Z:\FeiyangModels\mobile\`，无需更新 exe 即可通过 `/models/mobile/...` 访问。
  - 公网 Range 验证：HTTP 206，`bytes 0-15/2841481184` 与 `bytes 0-15/557368096`，前四字节 `GGUF`。
- 更新服务器 exe 保持 v1.0.1；数据目录 `data/update/android/stable.json` 与 `data/files/update/android/FeiyangPet-Android-v1.2.0.apk` 更新，Windows 数据不动。

### v1.3.2（动效回归与快门升级）

- Android 清单 `version 1.3.2 / build 6`，6 条说明，2281 bytes，SHA-256 `601c7176c23b9de392853181e30ec46fa145c40f8c0c6cbd1705494a4c9c1e16`；APK 大小 `106,001,172` 字节，SHA-256 `2243dfc42cfe8cbbdc6c8ab85ff8372c6caacff1783026732cbe5584f7952e15`；文件 `/files/update/android/FeiyangPet-Android-v1.3.2.apk`。
- 本版只改 Flutter 动效：FyMotionScope/每页 epoch 在标签激活时重播 FyReveal/FySettle（状态不重建）、TickerMode 暂停后台页；今日页 FyPower + FyIn + FyCome 分层编排、课表逐行 FyCome、18px 斜边 + 红线快门、滑块中间帧 / 数字落定回归通过。模型、DLC、Windows 更新数据均未改。
- 使用 `tool/stage_android_release.ps1` 原子发布（PS 5.1）：清单由 2209 bytes（v1.3.1）变为 2281 bytes（v1.3.2），Z 盘与本地镜像回读一致；部署后 `health.updateAndroid = 1.3.2/6`，Windows `update = 0.5.4/9` 不变。
- 真实 `UpdateController` 联调（验签 → 下载 405 次进度事件、约 39 秒 → SHA-256 → 安装器桩）通过。

### v1.3.1（动效稳定性修复）

- Android 清单 `version 1.3.1 / build 5`，6 条说明；APK 大小 `106,001,172` 字节，SHA-256
  `60da6134629e8b5ed130181ee19e1d953c1677112198494d6b0bc453474b31b9`；
  文件 `/files/update/android/FeiyangPet-Android-v1.3.1.apk`。
- 本版只改 Flutter 动效与少量布局健壮性：FyReveal 到位不切树、底部标签切换不重建页面、滑块/按压条/按钮只用 Transform 与裁切、选择器文字颜色同步过渡、FySection 可换行防溢出。模型、DLC、Windows 更新数据均未改。
- 部署后公网 `health.updateAndroid` 已为 `1.3.1/5`；`UpdateController` 真实联调（验签 → 下载 405 次进度事件、约 32 秒 → SHA-256 → 安装器桩）通过。

### v1.3.0（fy-ui 飞扬工业风界面 + Flutter 动效）

- Android 清单 `version 1.3.0 / build 4`，6 条说明；APK 大小 `106,001,172` 字节，SHA-256
  `b1bdc1a869166946c0685ba04df4df43a1c1a998b24a264c43960cd7124661f9`；
  文件 `/files/update/android/FeiyangPet-Android-v1.3.0.apk`。
- 本版只更新 Android 界面与动效：接入 `gkxqh/fy-ui` / `foc_app/lib/fy/` 的飞扬工业风（40px 方格林、强调红、切角、眉标、等宽数字、机械转场）；模型文件、`/models/mobile/` 路径、DLC、Windows 更新数据均未改动。
- 继续使用 `finish-deploy-android-v110.ps1` 动态读取清单版本并执行部署；更新服务器 exe 仍为 v1.0.1，Windows `update = 0.5.4/9` 保持不变。
- 部署后公网 `health.updateAndroid` 已为 `1.3.0/4`；`UpdateController` 真实联调（验签 → 下载 406 次进度事件、约 17 秒 → SHA-256 → 安装器桩）通过。
