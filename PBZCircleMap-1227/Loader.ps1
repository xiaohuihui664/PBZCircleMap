[CmdletBinding()]
param(
  [ValidateSet('Disable','Enable')][string]$Mode,
  [string]$GameDir='D:\steam\steamapps\common\PBZ\platform\steam'
)
$ErrorActionPreference='Stop'
try {
  if(Get-Process -Name PBZ -ErrorAction SilentlyContinue){throw '请先完全退出游戏。'}
  $base=[IO.Path]::GetFullPath($GameDir)
  if(![IO.File]::Exists((Join-Path $base 'PBZ.exe'))){throw '找不到 PBZ.exe。'}
  $loaded=Join-Path $base 'dwmapi.dll'
  $off=Join-Path $base 'dwmapi.dll.CircleMapDisabled'
  if($Mode -eq 'Disable'){$from=$loaded; $to=$off}
  elseif($Mode -eq 'Enable'){$from=$off; $to=$loaded}
  else{throw '缺少参数。'}
  if(!(Test-Path -LiteralPath $from -PathType Leaf) -or (Test-Path -LiteralPath $to)){throw '找不到原文件或目标已存在，没有更改。'}
  if(([IO.File]::GetAttributes($from) -band [IO.FileAttributes]::ReparsePoint) -or (Get-FileHash -LiteralPath $from).Hash -ne '21FAFB3E49958E2B16721D57D5C1AF3EFCAAAE6D91A430BB6124A67E80F5FB42'){
    throw '文件与本次加载器不匹配，已停止。'
  }
  if(Get-Process -Name PBZ -ErrorAction SilentlyContinue){throw '游戏正在运行。'}
  [IO.File]::Move($from,$to)
  if($Mode -eq 'Disable'){Write-Host '已停用该 UE4SS 加载器及其所有 Mod。文件保留，可随时恢复。'}
  else{Write-Host '已重新启用 UE4SS。'}
} catch { Write-Host $_.Exception.Message -ForegroundColor Red; exit 1 }
