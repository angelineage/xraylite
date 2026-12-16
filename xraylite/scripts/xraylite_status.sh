#!/bin/sh

# xraylite script for AM380 merlin firmware
# 国内外连通性检测：结果写入 dbus，供首页"运行状态"显示
# 触发：插件启动时执行一次（后台）+ cron 每分钟刷新
# 前端通过 /dbconf?p=xraylite_status 读取 xraylite_status_foreign / xraylite_status_domestic

source /koolshare/scripts/base.sh 2>/dev/null

now_ms(){
	cut -d" " -f1 /proc/uptime
}

# --- 国外连通性：走 xray 本地 socks5 入口，由代理远端解析 ---
up_s=$(now_ms)
f_code=$(curl --socks5-hostname 127.0.0.1:23456 -s -o /dev/null -w "%{http_code}" -m 8 https://www.gstatic.com/generate_204 2>/dev/null)
up_e=$(now_ms)
f_ms=$(awk -v a="$up_s" -v b="$up_e" 'BEGIN{printf "%d", (b-a)*1000}')
case "$f_code" in
	204|200|301|302)
		STATUS_F="正常（${f_ms}ms）"
	;;
	000|"")
		STATUS_F="异常（代理无响应）"
	;;
	*)
		STATUS_F="异常（HTTP ${f_code}）"
	;;
esac
_old_f=$(dbus get xraylite_status_foreign 2>/dev/null)
[ "$_old_f" != "$STATUS_F" ] && dbus set xraylite_status_foreign="$STATUS_F"

# --- 国内连通性：直连国内 generate_204 ---
up_s=$(now_ms)
d_code=$(curl -s -o /dev/null -w "%{http_code}" -m 6 http://connect.rom.miui.com/generate_204 2>/dev/null)
up_e=$(now_ms)
d_ms=$(awk -v a="$up_s" -v b="$up_e" 'BEGIN{printf "%d", (b-a)*1000}')
case "$d_code" in
	204|200)
		STATUS_D="正常（${d_ms}ms）"
	;;
	000|"")
		STATUS_D="异常（无响应）"
	;;
	*)
		STATUS_D="异常（HTTP ${d_code}）"
	;;
esac
_old_d=$(dbus get xraylite_status_domestic 2>/dev/null)
[ "$_old_d" != "$STATUS_D" ] && dbus set xraylite_status_domestic="$STATUS_D"

exit 0
