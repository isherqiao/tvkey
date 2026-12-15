# tvkey — 电视遥控器按键映射工具（手机端）

在手机上改 TCL / 雷鸟电视遥控器最下面那三个键：**哔哩哔哩、爱奇艺、购物**。

不用电脑，手机装个 Termux 就能改。改完立即验证，改错了可以一键恢复。

## 原理

电视把这几个键写死在两个系统设置里：

- `CustomKeyList`：哪些键属于自定义
- `CustomKey_<键值>`：每个键指向哪个应用界面

本脚本就是往这两个设置里写入映射，然后顺手把会抢前台的 TCL HotKey 服务关掉——不关的话按键只有 40~60% 概率生效。

## 装机步骤（手机）

1. 装 Termux：从 F-Droid 或 GitHub releases 下载（应用商店里的版本太旧，不要用）
   - https://f-droid.org/packages/com.termux/

2. 打开 Termux，粘贴下面这一行，回车：

```bash
pkg update -y && pkg install -y android-tools curl && curl -fsSL https://cdn.jsdelivr.net/gh/isherqiao/tvkey@main/tvkey.sh -o ~/tvkey.sh && bash ~/tvkey.sh
```

如果 jsDelivr 打不开，换这个：

```bash
pkg update -y && pkg install -y android-tools curl && curl -fsSL https://raw.githubusercontent.com/isherqiao/tvkey/main/tvkey.sh -o ~/tvkey.sh && bash ~/tvkey.sh
```

3. 第一次运行会让你输入电视 IP（电视上：设置 → 网络 → 网络信息 → IP 地址）
4. 电视屏幕会弹「允许调试吗」，点**允许**（建议勾上始终允许）

以后每次打开 Termux，输入 `bash ~/tvkey.sh` 就能进菜单。

## 菜单

```
1) 改 哔哩哔哩键（最下排 左）
2) 改 爱奇艺键（最下排 右）
3) 改 购物键（最下排 中）
4) 查看当前设置
5) 三个键全部恢复默认
6) 换一台电视（改 IP）
0) 退出
```

选键之后可以选：我的应用 / 高清电视 / 从已安装应用里挑。选完自动按一次键测试，直接告诉你成没成。

## 前提条件

- 手机和电视连同一个 WiFi
- 电视已开启「网络调试」或「ADB 调试」（开发者选项里）
- 电视系统是 TCL / 雷鸟（FFALCON）的 Android TV

## 恢复

菜单里选 5，或者手动：

```bash
adb shell "settings delete global CustomKey_4171"
adb shell "settings delete global CustomKey_4176"
adb shell "settings delete global CustomKey_4179"
adb shell "settings put global CustomKeyList '[4156]'"
adb shell "pm enable com.tcl.common.shortcutmenu"
```

## 说明

- 只写系统设置，不 root、不刷机、不破解任何付费内容
- 完全在你自己家里的局域网内运行，数据不出门
- 详细原理和踩过的坑见：[tcl-tv-remote-key-remap](https://github.com/isherqiao/tcl-tv-remote-key-remap)
