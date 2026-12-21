# 安全地把 Android APK 与已签名清单发布到更新服务器根（共享盘）及本地镜像。
# 关键：stable.json 使用“同目录临时文件 -> 原子替换”，再回读长度与 SHA-256 校验；
# 绝不直接 Copy-Item 覆盖旧清单（SMB 上曾出现旧尾部残留，清单变短时导致 JSON 损坏）。
[CmdletBinding()]
param(
  [Parameter(Mandatory=$true)][string]$ApkPath,
  [Parameter(Mandatory=$true)][string]$ManifestPath,
  [string]$ServerRoot = 'Z:\FeiyangUpdateServer',
  [string]$LocalMirror = ''
)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $ApkPath -PathType Leaf)) { throw "缺少 APK：$ApkPath" }
if (-not (Test-Path -LiteralPath $ManifestPath -PathType Leaf)) { throw "缺少清单：$ManifestPath" }

function Get-Sha256([string]$Path) {
  return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function ConvertFrom-Base64Url([string]$Text) {
  $b64 = $Text.Replace('-', '+').Replace('_', '/')
  while (($b64.Length % 4) -ne 0) { $b64 += '=' }
  return [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b64)) | ConvertFrom-Json
}

# 先校验源清单是一个规范的单一 JSON 对象，再解出 payload。
$sourceBytes = [IO.File]::ReadAllBytes($ManifestPath)
$sourceText = [Text.Encoding]::UTF8.GetString($sourceBytes).TrimStart([char]0xFEFF).Trim()
if (-not $sourceText.StartsWith('{') -or -not $sourceText.EndsWith('}')) {
  throw '源清单不是单个完整 JSON 对象（可能混入旧尾部）'
}
$sourceEnvelope = $sourceText | ConvertFrom-Json
$manifest = ConvertFrom-Base64Url ([string]$sourceEnvelope.payload)
if ([string]$manifest.platform -ne 'android') { throw '清单 platform 不是 android' }
$ver = [string]$manifest.version
$build = [int]$manifest.build
$expectedSize = [long]$manifest.package.size
$expectedSha = ([string]$manifest.package.sha256).ToLowerInvariant()
$url = [string]$manifest.package.url
if (-not $url.StartsWith('/files/')) { throw "package.url 不在 /files/ 下：$url" }
$relApk = $url.TrimStart('/').Replace('/', '\')
$apkInfo = Get-Item -LiteralPath $ApkPath
if ($apkInfo.Length -ne $expectedSize) { throw "APK 大小与清单不符：$($apkInfo.Length) != $expectedSize" }
if ((Get-Sha256 $ApkPath) -ne $expectedSha) { throw 'APK SHA-256 与清单不符' }

function Write-AtomicBytes([string]$Target, [byte[]]$Bytes, [string]$SourcePath) {
  $dir = Split-Path -Parent $Target
  New-Item -ItemType Directory -Path $dir -Force | Out-Null
  $tmp = Join-Path $dir ('.' + [IO.Path]::GetFileName($Target) + '.' + [guid]::NewGuid().ToString('N') + '.tmp')
  [IO.File]::WriteAllBytes($tmp, $Bytes)
  if ((Get-Sha256 $tmp) -ne (Get-Sha256 $SourcePath)) { throw '临时文件 SHA-256 不一致' }
  try {
    Move-Item -LiteralPath $tmp -Destination $Target -Force -ErrorAction Stop
  } catch {
    if (Test-Path -LiteralPath $Target) { Remove-Item -LiteralPath $Target -Force }
    Move-Item -LiteralPath $tmp -Destination $Target -Force
  }
  $finalInfo = Get-Item -LiteralPath $Target
  if ($finalInfo.Length -ne $Bytes.Length -or (Get-Sha256 $Target) -ne (Get-Sha256 $SourcePath)) {
    # 某些 SMB 提供者上 rename 不会截断旧 inode：显式 SetLength(0) 覆盖并再校验。
    $fs = [IO.File]::Open($Target, [IO.FileMode]::Open, [IO.FileAccess]::Write, [IO.FileShare]::None)
    try { $fs.SetLength(0); $fs.Write($Bytes, 0, $Bytes.Length); $fs.Flush($true) } finally { $fs.Close() }
    if ((Get-Item -LiteralPath $Target).Length -ne $Bytes.Length -or (Get-Sha256 $Target) -ne (Get-Sha256 $SourcePath)) {
      throw "回读校验失败：$Target"
    }
  }
}

$roots = @($ServerRoot)
if ($LocalMirror) { $roots += $LocalMirror }
foreach ($root in $roots) {
  $apkTarget = Join-Path $root ('data\' + $relApk)
  $manifestTarget = Join-Path $root 'data\update\android\stable.json'
  New-Item -ItemType Directory -Path (Split-Path -Parent $apkTarget) -Force | Out-Null
  $tmpApk = $apkTarget + '.' + [guid]::NewGuid().ToString('N') + '.tmp'
  Copy-Item -LiteralPath $ApkPath -Destination $tmpApk -Force
  Move-Item -LiteralPath $tmpApk -Destination $apkTarget -Force
  if ((Get-Item -LiteralPath $apkTarget).Length -ne $expectedSize -or (Get-Sha256 $apkTarget) -ne $expectedSha) {
    throw "APK 回读校验失败：$apkTarget"
  }
  Write-AtomicBytes -Target $manifestTarget -Bytes $sourceBytes -SourcePath $ManifestPath
  $dstText = [IO.File]::ReadAllText($manifestTarget, [Text.Encoding]::UTF8).TrimStart([char]0xFEFF).Trim()
  $dstEnvelope = $dstText | ConvertFrom-Json
  if ([string]$dstEnvelope.signature -ne [string]$sourceEnvelope.signature) {
    throw "目标清单签名不一致：$manifestTarget"
  }
  Write-Host ("已原子发布 v{0} / build {1}：{2}（{3} bytes，清单 {4} bytes）" -f $ver, $build, $manifestTarget, $expectedSize, $sourceBytes.Length)
}

Write-Host ("完成：v{0} / build {1}，APK sha256={2}，清单 sha256={3}" -f $ver, $build, $expectedSha, (Get-Sha256 $ManifestPath))