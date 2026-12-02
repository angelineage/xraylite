#!/bin/sh
# 清除节点延迟测试结果
# 由页面“清除测试结果”按钮触发

source /koolshare/scripts/base.sh

alias echo_date='echo 【$(TZ=UTC-8 date -R +%Y年%m月%d日\ %X)】:'
eval `dbus export xraylite`

echo_date "开始清除节点测试结果..."

n=0
for key in $(dbus list xraylite_conf_webtest 2>/dev/null | cut -d= -f1); do
	dbus remove "$key"
	n=$((n+1))
done

echo_date "已清除 $n 条测试记录。"
echo XU6J03M6
