# 第三方组件与许可

本应用（飞扬娘 · 随身版）以 **AGPL-3.0** 开源，并包含以下第三方组件或资产：

| 组件 | 用途 | 许可 / 来源 |
|---|---|---|
| Flutter / Material UI | Android UI 框架 | BSD-3-Clause（Flutter），Material UI 包按其 pub.dev 说明 |
| llamadart | Dart 端本地 LLM 接口与原生资产构建钩子 | MIT（https://github.com/leehack/llamadart） |
| llama.cpp（llamadart-native 预编译运行时） | Android CPU 本地推理 GGUF | MIT（https://github.com/ggml-org/llama.cpp） |
| shared_preferences / path_provider / http / path / file_picker 等 | 本机持久化、路径、下载、文件选择 | 各自 BSD/MIT 许可，随 pub 依赖分发；完整文本见应用内「开源许可与致谢」 |
| Gemma 3 1B Instruct Q4_K_M GGUF（轻量档，不随 APK/源码分发） | 本地文字聊天模型 | Google，Gemma Terms of Use（https://ai.google.dev/gemma/terms） |
| Gemma 4 E2B Instruct Q4_0 GGUF + mmproj Q8_0（高性能档，不随 APK/源码分发） | 本地多模态（图片 + 文字）聊天模型与视觉投影器；GGUF 来源 https://huggingface.co/ggml-org/gemma-4-E2B-it-GGUF | Google，Gemma Terms of Use（https://ai.google.dev/gemma/terms）；llama.cpp GGUF 转换 MIT |
| 飞扬娘角色插画与 WebP 资产 | 应用内角色形象 | 角色形象初稿 MisakaMikotoOmO，来自飞扬娘桌面项目，AGPL-3.0 |
| Chakra Petch、IBM Plex Mono 字体 | 标题/等宽数字 | SIL Open Font License 1.1 |
| cryptography | Ed25519 更新清单验签 | Apache-2.0 |
| crypto | APK SHA-256 校验 | BSD-3-Clause |
| open_filex | 把已校验 APK 交给 Android 系统安装器 | BSD-3-Clause |
| dart_sm | 川大统一认证密码 SM2 加密（桌面同款） | Apache-2.0 |
| scu_ocr_lite（固定 git ref） | 统一认证验证码本机纯 Dart OCR | Apache-2.0（https://github.com/The-Brotherhood-of-SCU/scu_ocr_lite_dart） |
| image | 聊天图片后台 isolate 缩放、EXIF 旋转与 JPEG 编码 | MIT License（Brendan Duncan） |
| fy-ui / foc_app 的 lib/fy（v1.3.0 起移植适配） | 飞扬工业风视觉系统与 Flutter 动效：FyPalette/FyDesignType/FyTheme、FyButton、FyPanel、FySection、FySlidingSelector、FyIn/FyPower/FyCome/FySettle、FySheet/FyConfirm、FyProgress、FyToast、FyGround 等 | gkxqh/fy-ui（https://github.com/gkxqh/fy-ui）设计 skill 与 gkxqh/foc_app（https://github.com/gkxqh/foc_app，lib/fy/）Flutter 参考实现；按用户指定参考移植，原仓库声明飞扬俱乐部自用、未附开源许可证 |

推荐模型权重与 llama.cpp 原生运行时均不在本仓库提交；运行时由 llamadart 的构建钩子在构建时下载，模型只在用户主动下载时获取。你分发本应用或模型时须自行遵守对应许可与条款。
