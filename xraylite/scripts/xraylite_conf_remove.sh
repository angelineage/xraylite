#!/bin/sh

# xraylite script for AM380 merlin firmware
# by sadog (sadoneli@gmail.com) from koolshare.cn

source /koolshare/scripts/base.sh
alias echo_date='echo 【$(TZ=UTC-8 date -R +%Y年%m月%d日\ %X)】:'

echo_date 开始清理xraylite配置...
confs=`dbus list xraylite | cut -d "=" -f 1 | sed '/_webtest_\|ssid_\|ssserver_\|xraylite_node_table\|_state_/d'`
for conf in $confs
do
	echo_date 移除$conf
	dbus remove $conf
done
echo_date 设置一些默认参数...
dbus set xraylite_basic_enable="0"
dbus set xraylite_basic_version_local=`cat /koolshare/xraylite/version` 
echo_date 尝试关闭xraylite...
sh /koolshare/xraylite/xraylite_config.sh stop
