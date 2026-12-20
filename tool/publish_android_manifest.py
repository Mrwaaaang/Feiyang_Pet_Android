#!/usr/bin/env python3
"""生成带 Ed25519 签名的 Android 更新清单（签名密钥与桌面版相同）。

示例：
    python tool/publish_android_manifest.py ^
      --apk dist/FeiyangPet-Android-v1.1.0.apk ^
      --version 1.1.0 --build 2 --min-supported 1 ^
      --notes-file release-notes-v1.1.0.txt ^
      --private-key ..\\.tools\\update-keys\\ed25519_private.key ^
      --output dist/stable-android.json

把输出的清单放到更新服务器 data/update/android/stable.json，并把 APK 放到
data/files/update/android/ 下（或调整 --url）。客户端默认请求：
    https://feiyangup.misakamikoto.com.cn/api/update/android/stable.json
"""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import re
import sys
import time
from pathlib import Path
from typing import Any

from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey


def load_private_key(path: Path) -> Ed25519PrivateKey:
    raw = base64.b64decode(path.read_text(encoding="utf-8").strip())
    if len(raw) == 64:
        raw = raw[:32]
    if len(raw) != 32:
        raise SystemExit("私钥文件应为 base64 的 32 字节 Ed25519 raw seed。")
    return Ed25519PrivateKey.from_private_bytes(raw)


def sign_envelope(
    payload: dict[str, Any], key: Ed25519PrivateKey, key_id: str
) -> dict[str, Any]:
    raw = json.dumps(
        payload, ensure_ascii=False, sort_keys=True, separators=(",", ":")
    ).encode("utf-8")
    return {
        "schema": 1,
        "keyId": key_id,
        "payload": base64.b64encode(raw).decode("ascii"),
        "signature": base64.b64encode(key.sign(raw)).decode("ascii"),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apk", required=True, type=Path)
    parser.add_argument("--version", required=True)
    parser.add_argument("--build", required=True, type=int)
    parser.add_argument("--min-supported", type=int, default=1)
    parser.add_argument("--notes", action="append", default=[])
    parser.add_argument("--notes-file", type=Path)
    parser.add_argument("--private-key", required=True, type=Path)
    parser.add_argument("--key-id", default="feiyang-local-v1")
    parser.add_argument(
        "--url",
        help="默认 /files/update/android/<APK 文件名>",
    )
    parser.add_argument("--channel", default="stable")
    parser.add_argument("--published-at")
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()

    if args.build <= 0 or args.min_supported < 0:
        raise SystemExit("build 必须为正整数，min-supported 不能为负数。")
    if not re.fullmatch(r"[0-9A-Za-z][0-9A-Za-z._-]*", args.version):
        raise SystemExit("version 只能包含字母、数字、点、下划线与连字符。")
    apk: Path = args.apk
    if not apk.is_file():
        raise SystemExit(f"找不到 APK：{apk}")
    apk_bytes = apk.read_bytes()
    if not apk_bytes.startswith(b"PK"):
        raise SystemExit("APK 不是有效的 ZIP 包。")

    notes: list[str] = list(args.notes)
    if args.notes_file:
        for line in args.notes_file.read_text(encoding="utf-8-sig").splitlines():
            text = line.strip()
            if not text:
                continue
            if text[0] in "-*•":
                text = text[1:].strip()
            if text:
                notes.append(text)
    if not notes:
        raise SystemExit("至少提供一条更新说明（--notes 或 --notes-file）。")

    url = args.url or f"/files/update/android/{apk.name}"
    if not url.startswith("/files/"):
        raise SystemExit("package.url 必须位于 /files/ 下，例如 /files/update/android/xxx.apk。")
    payload: dict[str, Any] = {
        "schema": 1,
        "channel": args.channel,
        "platform": "android",
        "version": args.version,
        "build": args.build,
        "minSupportedBuild": args.min_supported,
        "publishedAt": args.published_at
        or time.strftime("%Y-%m-%dT%H:%M:%S%z"),
        "notes": notes,
        "package": {
            "url": url,
            "sha256": hashlib.sha256(apk_bytes).hexdigest(),
            "size": len(apk_bytes),
        },
    }
    key = load_private_key(args.private_key)
    envelope = sign_envelope(payload, key, args.key_id)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(
        json.dumps(envelope, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
        newline="\n",
    )
    print(
        f"已写入 {args.output}：v{args.version} / build {args.build}，"
        f"{len(notes)} 条说明，APK {len(apk_bytes)} bytes"
    )
    print(f"APK sha256: {payload['package']['sha256']}")
    print(f"APK url: {url}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
