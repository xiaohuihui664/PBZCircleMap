# PBZCircleMap
《影之刃零》（Phantom Blade Zero）非官方圆形小地图 Mod，基于 UE4SS 开发，使用原版地图纹理，实时跟踪角色位置与朝向，同步探索迷雾及已激活铃铛，支持多档缩放，保留原作的探索体验。

**v0.6.0 探索版** · Windows / Steam · 非官方 UE4SS Lua Mod

[下载 v0.6.0 安装包（含源码）](./PBZ-Circle-A-v0.6.0.zip) · [完整使用说明](./使用说明.txt)

## 安装

完全退出游戏，解压安装包，打开 `PBZ-Circle-A` 文件夹。下文的游戏目录指含有 `PBZ.exe` 的 `PBZ\platform\steam` 文件夹。

- **已有兼容的 UE4SS**　将整个 `PBZCircleMap` 文件夹复制到游戏目录下的 `ue4ss\Mods`。保留空文件 `enabled.txt`。更新前先备份并移出旧版本，避免混用。
- **需要安装加载器**　安装脚本默认使用 `D:\steam\steamapps\common\PBZ\platform\steam`。路径相同时运行 `Install.cmd`。若缺少加载器，脚本会请你确认，随后下载并校验 [KintaroModding 的 UE4SS 4.0.0](https://github.com/KintaroModding/ue4ss/releases/tag/v4.0.0)。
- **其他安装路径**　在解压目录打开 PowerShell，按实际位置修改下面的路径。如果系统阻止未签名脚本，可采用上面的手动方式安装 Mod。

```powershell
.\Setup.ps1 -GameDir 'E:\SteamLibrary\steamapps\common\PBZ\platform\steam'
```

## 第一次使用

进入游戏后，打开**当前地区、当前楼层的局部大地图**，停留约 3 秒再关闭。小地图在读到完整的原版迷雾后显示。若没有显示，在局部大地图按一次 **Ctrl + F8**，等 3 秒再关闭。

探索新区域后重新打开本区地图即可同步。读档、重载、换区或切换楼层后也需要重新同步。数据缺失、楼层不匹配或布局无法识别时，小地图会保持隐藏。

| 快捷键 | 功能 |
| --- | --- |
| Ctrl + F6 | 重新加载本 Mod |
| Ctrl + F7 | 显示或隐藏小地图 |
| Ctrl + F8 | 在局部地图上重新读取地形、迷雾和标记 |
| Ctrl + F9 | 切换 100%、150%、70% 缩放 |
| Ctrl + F10 | 显示或隐藏已激活的铃铛 |

## 卸载与兼容性

完全退出游戏后，脚本安装的版本使用 `Uninstall.cmd` 卸载。自定义目录请在安装命令末尾加 `-Action Uninstall`。手动安装的版本只需将 `PBZCircleMap` 移出 Mods 目录。这些步骤保留 UE4SS 和其他 Mod。

已在 Steam 构建 26936481 的后街区域实测。游戏更新可能影响兼容性。部分楼层共用底图，铃铛可能跨层显示。安装包不含游戏地图、游戏程序、存档或 UE4SS 二进制文件。

## 源码与校验

Lua 入口为 `PBZCircleMap/Scripts/main.lua`。使用 Lua 5.3 或 5.4 在项目根目录运行模拟测试。

```sh
lua src/NativeTest.lua PBZCircleMap/Scripts/main.lua
```

美术源文件为 `src/CircleArt.cs`。安装包已附带生成的图标。如需重新生成，请先在运行目录创建 `outputs/PBZ-Circle-A/PBZCircleMap/art` 和 `work/art` 两个文件夹，分别用于 PNG 和预览图。

安装包 SHA-256

```text
4627f8687118d76ce48a0ff39a9caad65228daa8266f24d0189c6cf0c10c1b62
```

接口参考包括 [PBZ-SDK](https://github.com/Araykal/PBZ-SDK)、[Phantom Blade Zero Map Guide](https://github.com/boyl/phantom-blade-zero-map-guide) 和 [PhantomPact](https://github.com/yhsharaf/PhantomPact)。
