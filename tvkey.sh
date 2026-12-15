#!/usr/bin/env bash
# 电视遥控器按键映射工具（手机端 / Termux）
# 用法：bash tvkey.sh   或   tvkey
# 依赖：Termux + android-tools

R=$'\e[31m'; G=$'\e[32m'; Y=$'\e[33m'; C=$'\e[36m'; B=$'\e[1m'; N=$'\e[0m'

ALLAPPS_PKG="com.tcl.cyberui"
ALLAPPS_ACT="com.tcl.cyberui/.application.AllApplicationActivity"
HDTV_PKG="com.jerry.livehd"
HDTV_ACT="com.jerry.livehd/com.jerry.live.tv.SplashActivity"

CONF="$HOME/.tvkey.conf"
TV_IP=""
SERIAL=""
[ -f "$CONF" ] && TV_IP=$(head -n1 "$CONF")

say()  { printf "%s\n" "$*"; }
ok()   { printf "${G}%s${N}\n" "$*"; }
warn() { printf "${Y}%s${N}\n" "$*"; }
err()  { printf "${R}%s${N}\n" "$*"; }

sh_() { adb -s "$SERIAL" shell "$@"; }

need_adb() {
  if ! command -v adb >/dev/null 2>&1; then
    err "没找到 adb"
    say "请先执行：pkg install -y android-tools"
    exit 1
  fi
}

connect_tv() {
  while [ -z "$TV_IP" ]; do
    printf "请输入电视 IP（电视：设置-网络-网络信息 里查看）："
    read -r TV_IP
  done
  echo "$TV_IP" > "$CONF"
  SERIAL="$TV_IP:5555"
  adb start-server >/dev/null 2>&1
  say "正在连接 $SERIAL ..."
  adb connect "$SERIAL" >/dev/null 2>&1
  sleep 2
  st=$(adb devices | awk -v s="$SERIAL" '$1==s{print $2}')
  if [ "$st" != "device" ]; then
    err "连接失败"
    adb devices
    say ""
    say "请检查："
    say "  1) 电视开着，且和手机在同一个 WiFi"
    say "  2) 电视已打开「网络调试 / ADB 调试」"
    say "  3) 电视屏幕若弹出「允许调试」，点「允许」"
    say ""
    printf "重新输入 IP（直接回车退出）："
    read -r ni
    if [ -n "$ni" ]; then TV_IP="$ni"; connect_tv; else exit 1; fi
  fi
  ok "已连接：$SERIAL"
}

show_current() {
  echo
  printf "${C}当前按键设置${N}\n"
  for pair in "4171:哔哩哔哩键" "4176:爱奇艺键" "4179:购物键"; do
    code="${pair%%:*}"; name="${pair#*:}"
    v=$(sh_ "settings get global CustomKey_$code" 2>/dev/null | tr -d '\r')
    if [ "$v" = "null" ] || [ -z "$v" ]; then
      printf "  %-12s %s未设置（走系统默认）%s\n" "$name" "$Y" "$N"
    else
      comp=$(printf "%s" "$v" | sed -n 's/.*component=\([^;]*\).*/\1/p')
      printf "  %-12s %s\n" "$name" "${comp:-无法识别}"
    fi
  done
  l=$(sh_ "settings get global CustomKeyList" 2>/dev/null | tr -d '\r')
  printf "  映射表        %s\n" "${l:-空}"
  echo
}

write_key() {
  code="$1"; pkg="$2"; act="$3"
  json=$(printf '{"behavior":[{"appnotinstall":{"intent":"#Intent;action=android.intent.action.MAIN;package=%s;component=%s;S.fromPackageName=remote_control;end","type":1},"intent":"#Intent;action=android.intent.action.MAIN;package=%s;component=%s;S.fromPackageName=remote_control;end","isGoogle":false,"keyaction":1,"type":1,"windowmutex":"USERMODE"}],"keycode":%s}' "$pkg" "$act" "$pkg" "$act" "$code")
  sh_ "settings put global CustomKey_${code} '$json'" >/dev/null 2>&1
  got=$(sh_ "settings get global CustomKey_$code" 2>/dev/null | tr -d '\r')
  if ! printf "%s" "$got" | grep -q "$act"; then
    err "写入失败，请重试"
    return 1
  fi
  list=$(sh_ "settings get global CustomKeyList" 2>/dev/null | tr -d '\r')
  case "$list" in
    *"$code"*) : ;;
    null|"")
      sh_ "settings put global CustomKeyList '[4156,$code]'" >/dev/null 2>&1 ;;
    *)
      list="${list%]}"
      sh_ "settings put global CustomKeyList '$list,$code]'" >/dev/null 2>&1 ;;
  esac
  ok "已写入：键 $code -> $act"
}

test_key() {
  code="$1"
  say "正在测试，看下电视……"
  sh_ "input keyevent 3" >/dev/null 2>&1
  sleep 1
  sh_ "input keyevent $code" >/dev/null 2>&1
  sleep 3
  f=$(sh_ "dumpsys window 2>/dev/null | grep mCurrentFocus" | tr -d '\r')
  printf "  当前前台：%s\n" "${f:-读取失败}"
  case "$f" in
    *AllApplicationActivity*) ok "成功，进「我的应用」了" ;;
    *jerry.livehd*)           ok "成功，进「高清电视」了" ;;
    *CyberSubjectActivity*)   warn "被购物频道抢了，HotKey 可能没禁干净" ;;
    *)                        warn "落点不对，把上面的前台名字发我看看" ;;
  esac
}

pick_installed() {
  say "正在读取电视上已安装的应用……"
  pkgs=$(sh_ "pm list packages -3" 2>/dev/null | tr -d '\r' | sed 's/^package://' | sort)
  if [ -z "$pkgs" ]; then err "读不到应用列表"; return 1; fi
  n=0
  while read -r p; do
    [ -z "$p" ] && continue
    n=$((n+1))
    printf "  %2d) %s\n" "$n" "$p"
  done <<< "$pkgs"
  printf "输入序号（0 返回）："
  read -r idx
  [ "$idx" = "0" ] && return 1
  SEL_PKG=$(echo "$pkgs" | sed -n "${idx}p")
  if [ -z "$SEL_PKG" ]; then err "序号无效"; return 1; fi
  comp=$(sh_ "cmd package resolve-activity --brief $SEL_PKG" 2>/dev/null | tr -d '\r' | tail -n 1)
  case "$comp" in
    */*) SEL_ACT="$comp" ;;
    *) err "这个应用没有可启动的界面"; return 1 ;;
  esac
  say "将指向：$SEL_ACT"
  return 0
}

choose_target() {
  code="$1"; name="$2"
  echo
  printf "${B}把「%s」改成：${N}\n" "$name"
  printf "  1) 我的应用（全部应用页）\n"
  printf "  2) 高清电视（直播）\n"
  printf "  3) 从已安装应用里选\n"
  printf "  0) 返回\n"
  printf "选择："
  read -r t
  case "$t" in
    1) write_key "$code" "$ALLAPPS_PKG" "$ALLAPPS_ACT" && test_key "$code" ;;
    2) write_key "$code" "$HDTV_PKG" "$HDTV_ACT" && test_key "$code" ;;
    3) if pick_installed; then write_key "$code" "$SEL_PKG" "$SEL_ACT" && test_key "$code"; fi ;;
    0) : ;;
    *) warn "无效选择" ;;
  esac
}

reset_all() {
  warn "这会把三个键恢复成系统默认（按键会重新弹推广页）"
  printf "确定？(y/N)："
  read -r a
  case "$a" in
    y|Y) ;;
    *) return 0 ;;
  esac
  for c in 4171 4176 4179; do
    sh_ "settings delete global CustomKey_$c" >/dev/null 2>&1
  done
  sh_ "settings put global CustomKeyList '[4156]'" >/dev/null 2>&1
  ok "已恢复系统默认"
}

ensure_hotkey_disabled() {
  if sh_ "pm list packages -d" 2>/dev/null | grep -q "com.tcl.common.shortcutmenu"; then
    ok "系统 HotKey 已禁用（按键才会稳定）"
  else
    warn "系统 HotKey 没禁用，按键会时好时坏"
    printf "现在禁用它？(y/N)："
    read -r a
    case "$a" in
      y|Y) sh_ "pm disable-user --user 0 com.tcl.common.shortcutmenu" >/dev/null 2>&1 && ok "已禁用 HotKey" ;;
      *) warn "跳过，按键可能不稳定" ;;
    esac
  fi
}

main_menu() {
  while true; do
    echo
    printf "${B}======== 电视按键映射 ========${N}\n"
    printf "  1) 改 哔哩哔哩键（最下排 左）\n"
    printf "  2) 改 爱奇艺键（最下排 右）\n"
    printf "  3) 改 购物键（最下排 中）\n"
    printf "  4) 查看当前设置\n"
    printf "  5) 三个键全部恢复默认\n"
    printf "  6) 换一台电视（改 IP）\n"
    printf "  0) 退出\n"
    printf "选择："
    read -r c
    case "$c" in
      1) choose_target 4171 "哔哩哔哩键" ;;
      2) choose_target 4176 "爱奇艺键" ;;
      3) choose_target 4179 "购物键" ;;
      4) show_current ;;
      5) reset_all ;;
      6) TV_IP=""; connect_tv; ensure_hotkey_disabled ;;
      0) exit 0 ;;
      *) warn "无效选择" ;;
    esac
  done
}

need_adb
connect_tv
ensure_hotkey_disabled
show_current
main_menu
