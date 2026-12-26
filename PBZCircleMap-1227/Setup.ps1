[CmdletBinding()]
param(
    [ValidateSet('Install','Uninstall')][string]$Action = 'Install',
    [string]$GameDir = 'D:\steam\steamapps\common\PBZ\platform\steam',
    [string]$LoaderZip,
    [switch]$InstallLoader
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2
$loaderUrl = 'https://github.com/KintaroModding/ue4ss/releases/download/v4.0.0/phantombladezero_ue4ss_v4.0.0.zip'
$expected = '7d7fae124c8c0e26861382e084a663702bea3f401b3ba8d90bd970b0381abf48'
$files = @('Scripts\main.lua', 'enabled.txt','art\ring.png','art\arrow.png','art\bell.png')
$marker = '.pbz-circlemap-v1'
$mod = 'PBZCircleMap'
$source = Join-Path $PSScriptRoot $mod

function Test-Exists([string]$path) {
    return ([IO.File]::Exists($path) -or [IO.Directory]::Exists($path))
}
function Assert-PlainPath([string]$path) {
    if ((Test-Exists $path) -and ([IO.File]::GetAttributes($path) -band [IO.FileAttributes]::ReparsePoint)) {
        throw "检测到符号链接或目录联接，未继续操作 $path"
    }
}
function Assert-GameClosed {
    foreach ($p in @(Get-Process -Name PBZ -ErrorAction SilentlyContinue)) {
        try { $exe = $p.Path } catch { $exe = $null }
        if (!$exe -or [string]::Equals($exe, $gameExe, [StringComparison]::OrdinalIgnoreCase)) {
            throw '请等本次游戏结束并完全退出《影之刃零》后再运行。'
        }
    }
}
function Get-FileDigest([string]$path) {
    return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
}
function Get-VerifiedLoader {
    Write-Host '未检测到 UE4SS。可选安装 KintaroModding 为《影之刃零》打包的 UE4SS 4.0.0。'
    Write-Host '它是第三方游戏加载器，游戏启动时会加载 DLL，兼容性随游戏更新而变化。'
    Write-Host '将下载约 8.4 MB，验证 SHA-256 后添加 dwmapi.dll 和 ue4ss 文件夹（含默认组件）。'
    Write-Host "来源  $loaderUrl"
    Write-Host "校验  $expected"
    Write-Host '若想自行准备适配当前版本的 UE4SS，请直接回车取消。'
    if (!$InstallLoader -and (Read-Host '同意下载并安装上述加载器及小地图，请输入 YES') -cne 'YES') { throw '已取消，未更改游戏目录。' }
    if ($LoaderZip) { $bytes = [IO.File]::ReadAllBytes([IO.Path]::GetFullPath($LoaderZip)) } else {
    $client = [Net.WebClient]::new()
    $oldTls = [Net.ServicePointManager]::SecurityProtocol
    try {
        [Net.ServicePointManager]::SecurityProtocol = $oldTls -bor [Net.SecurityProtocolType]::Tls12
        $bytes = $client.DownloadData($loaderUrl)
    } finally {
        [Net.ServicePointManager]::SecurityProtocol = $oldTls
        $client.Dispose()
    }
    }
    $sha = [Security.Cryptography.SHA256]::Create()
    try { $actual = [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-', '') }
    finally { $sha.Dispose() }
    if ($actual -ne $expected) { throw '加载器 SHA-256 校验失败，已停止。' }
    return ,$bytes
}
function Expand-VerifiedLoader([byte[]]$bytes, [string]$staging) {
    Add-Type -AssemblyName System.IO.Compression
    $stream = [IO.MemoryStream]::new($bytes)
    try {
        $zip = [IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Read)
        try {
            foreach ($entry in $zip.Entries) {
                $name = $entry.FullName
                if ($name -cnotmatch '^(dwmapi\.dll|ue4ss/(?:[a-zA-Z0-9_-]+/)*[a-zA-Z0-9_-]+(?:\.[a-zA-Z0-9_-]+)*)$') {
                    throw "遇到非预期的压缩包路径 $name"
                }
                $outPath = [IO.Path]::GetFullPath([IO.Path]::Combine($staging, $name))
                if (!$outPath.StartsWith($staging + '\',[StringComparison]::OrdinalIgnoreCase)) { throw '压缩包目录异常。' }
                [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($outPath)) | Out-Null
                $output = [IO.File]::Open($outPath, [IO.FileMode]::CreateNew)
                try {
                    $inputStream = $entry.Open()
                    try { $inputStream.CopyTo($output) } finally { $inputStream.Dispose() }
                } finally { $output.Dispose() }
            }
        } finally { $zip.Dispose() }
    } finally { $stream.Dispose() }
    foreach ($item in @('dwmapi.dll','ue4ss\UE4SS.dll','ue4ss\Mods\mods.txt')) {
        if (![IO.File]::Exists([IO.Path]::Combine($staging,$item))) { throw '加载器文件不完整。' }
    }
}
function Add-MapFiles([string]$folder) {
    [IO.Directory]::CreateDirectory((Join-Path $folder 'Scripts')) | Out-Null
    [IO.Directory]::CreateDirectory((Join-Path $folder 'art')) | Out-Null
    $hashes = foreach ($rel in $files) {
        $outPath = Join-Path $folder $rel
        [IO.File]::Copy((Join-Path $source $rel),$outPath,$false)
        Get-FileDigest $outPath
    }
    [IO.File]::WriteAllLines((Join-Path $folder $marker), [string[]]$hashes)
}
function Remove-MapFiles {
    $ownership = Join-Path $destination $marker
    if (!(Test-Exists $destination)) { Write-Host '未检测到 PBZCircleMap。'; return }
    Assert-PlainPath $ownership
    if (![IO.File]::Exists($ownership)) { throw '未找到本安装程序的记录，已保留整个小地图目录。' }
    $hashes = [IO.File]::ReadAllLines($ownership)
    if ($hashes.Length -ne $files.Length -or @($hashes | Where-Object { $_ -notmatch '^[0-9a-f]{64}$' }).Count) {
        throw '安装记录损坏，已保留整个小地图目录。'
    }
    $changed = $false
    for ($i=0;$i -lt $files.Length;$i++) {
        $path = Join-Path $destination $files[$i]
        Assert-PlainPath $path
        if (![IO.File]::Exists($path)) { continue }
        if ((Get-FileDigest $path) -eq $hashes[$i]) { [IO.File]::Delete($path) }
        else { Write-Warning "已保留你修改过的文件 $path"; $changed = $true }
    }
    if (!$changed) { [IO.File]::Delete($ownership) }
    foreach ($folder in @((Join-Path $destination 'Scripts'),(Join-Path $destination 'art'),$destination)) {
        if ([IO.Directory]::Exists($folder) -and [IO.Directory]::GetFileSystemEntries($folder).Length -eq 0) {
            [IO.Directory]::Delete($folder,$false)
        }
    }
    if (Test-Exists $destination) { Write-Host "目录内有保留文件，请检查 $destination" }
    else { Write-Host '小地图脚本已卸载。' }
}

try {
    $game = [IO.Path]::GetFullPath($GameDir)
    $gameExe = Join-Path $game 'PBZ.exe'
    $loader = Join-Path $game 'ue4ss'
    $proxy = Join-Path $game 'dwmapi.dll'
    $mods = Join-Path $loader 'Mods'
    $destination = Join-Path $mods $mod
    if (![IO.File]::Exists($gameExe)) { throw "未找到 $gameExe 。请用 -GameDir 参数指定 PBZ.exe 所在目录。" }
    Assert-GameClosed
    foreach ($path in @($game,$loader,$proxy,$mods,$destination,(Join-Path $destination 'Scripts'),(Join-Path $destination 'art'))) { Assert-PlainPath $path }
    Write-Host "小地图位置  $destination"
    if ($Action -eq 'Uninstall') {
        if ((Test-Exists $loader) -or (Test-Exists $proxy)) { Write-Host 'UE4SS 加载器及其他 Mod 将保留。' }
        Remove-MapFiles
        exit 0
    }
    if (Test-Exists $destination) { throw '已有同名目录，未覆盖。更新前请先卸载旧版。' }
    foreach ($file in $files) {
        if (![IO.File]::Exists((Join-Path $source $file))) { throw "安装包缺少 $file，请先完整解压。" }
    }
    $fresh = !(Test-Exists $loader) -and !(Test-Exists $proxy) -and !(Test-Exists (Join-Path $game 'UE4SS.dll'))
    if ($fresh) { $payload = Get-VerifiedLoader }
    elseif (![IO.File]::Exists($proxy) -or ![IO.Directory]::Exists($mods) -or ![IO.File]::Exists((Join-Path $loader 'UE4SS.dll'))) {
        throw '已有不完整或其他布局的加载器。为避免覆盖，请先检查 UE4SS 安装。'
    } else { Write-Host '沿用已安装的 UE4SS，不覆盖其文件。' }
    Assert-GameClosed
    $staging = Join-Path $game ('.circlemap-' + [guid]::NewGuid().ToString('N'))
    [IO.Directory]::CreateDirectory($staging) | Out-Null
    try {
        if ($fresh) {
            Expand-VerifiedLoader $payload $staging
            # This new loader is dedicated to the map. Leave bundled tools inactive.
            $list = Join-Path $staging "ue4ss\Mods\mods.txt"
            $lines = [IO.File]::ReadAllLines($list)
            [IO.File]::WriteAllLines($list, @($lines | ForEach-Object { $_ -replace ":\s*1\s*$",": 0" }), [Text.Encoding]::ASCII)
            Add-MapFiles (Join-Path $staging 'ue4ss\Mods\PBZCircleMap')
            Assert-GameClosed
            [IO.Directory]::Move((Join-Path $staging 'ue4ss'),$loader)
            [IO.File]::Move((Join-Path $staging 'dwmapi.dll'),$proxy)
        } else {
            $pending = Join-Path $staging $mod
            Add-MapFiles $pending
            Assert-GameClosed
            [IO.Directory]::Move($pending,$destination)
        }
    } finally {
        $actualPath = [IO.Path]::GetFullPath($staging)
        if ([IO.Path]::GetDirectoryName($actualPath) -eq $game.TrimEnd('\') -and [IO.Path]::GetFileName($actualPath) -match '^\.circlemap-[0-9a-f]{32}$') {
            Assert-PlainPath $actualPath
            [IO.Directory]::Delete($actualPath,$true)
        }
    }
    Write-Host '安装成功。从 Steam 启动游戏即可。'
    exit 0
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}


