#! /bin/sh

# xraylite script for AM380 merlin firmware
# by sadog (sadoneli@gmail.com) from koolshare.cn

alias echo_date='echo 【$(TZ=UTC-8 date -R +%Y年%m月%d日\ %X)】:'

mkdir -p /tmp/xraylite_backup

# ---------- 旧版配置迁移（shadowsocks -> XrayLite）----------
# 先停旧版/现有插件，避免端口和 iptables 规则冲突
if [ -f /koolshare/ss/ssconfig.sh ]; then
	echo_date 停止旧版插件...
	sh /koolshare/ss/ssconfig.sh stop >/dev/null 2>&1
fi
if [ -f /koolshare/xraylite/xraylite_config.sh ]; then
	echo_date 停止现有 XrayLite 插件...
	sh /koolshare/xraylite/xraylite_config.sh stop >/dev/null 2>&1
fi
# 备份旧版触发脚本（必须在删除旧路径之前）
if [ -n "`ls /koolshare/ss/postscripts/P*.sh 2>/dev/null`" ]; then
	echo_date 备份旧版触发脚本!
	find /koolshare/ss/postscripts -name "P*.sh" | xargs -i mv {} -f /tmp/xraylite_backup
fi
# 仅在新前缀无值时迁移，不覆盖已有配置
echo_date 检测旧版配置并迁移...
dbus list ss | grep '^ss_' | while IFS='=' read -r key val; do
	newkey="xraylite_${key#ss_}"
	[ -z "$(dbus get "$newkey")" ] && dbus set "$newkey=$val"
done
dbus list ssconf_basic | while IFS='=' read -r key val; do
	newkey="xraylite_conf_${key#ssconf_basic_}"
	[ -z "$(dbus get "$newkey")" ] && dbus set "$newkey=$val"
done
# 清理旧路径、旧 cron 与旧验证链
rm -rf /koolshare/ss/* /koolshare/scripts/ss_* /koolshare/webs/Main_Ss* /koolshare/webs/Main_XrayLite* 2>/dev/null
rm -f /koolshare/res/icon-shadowsocks.png /koolshare/res/shadowsocks.css /koolshare/res/ss-menu.js 2>/dev/null
sed -i '/\/koolshare\/ss\/ssconfig.sh/d' /jffs/scripts/nat-start 2>/dev/null
sed -i '/\/koolshare\/scripts\/ss_config.sh/d' /jffs/scripts/wan-start 2>/dev/null
for job in ssupdate ssnodeupdate ss_reboot ss_tri_check; do cru d "$job" 2>/dev/null; done
for chain in SHADOWSOCKS SHADOWSOCKS_EXT SHADOWSOCKS_GFW SHADOWSOCKS_CHN SHADOWSOCKS_GAM SHADOWSOCKS_GLO SHADOWSOCKS_HOM; do
	iptables -t nat -F "$chain" 2>/dev/null
	iptables -t nat -X "$chain" 2>/dev/null
	iptables -t mangle -F "$chain" 2>/dev/null
	iptables -t mangle -X "$chain" 2>/dev/null
done
dbus list softcenter_module_shadowsocks | cut -d= -f1 | while read key; do dbus remove "$key"; done
dbus list ss | grep '^ss_' | cut -d= -f1 | while read key; do dbus remove "$key"; done
dbus list ssconf_basic | cut -d= -f1 | while read key; do dbus remove "$key"; done
# 迁移完成后重新导入新命名空间
eval `dbus export xraylite`

mkdir -p /koolshare/xraylite
mkdir -p /tmp/xraylite_backup

# 判断路由架构和平台
case $(uname -m) in
	armv7l)
		echo_date 固件平台【koolshare merlin armv7l】符合安装要求，开始安装插件！
	;;
	*)
		echo_date 本插件适用于koolshare merlin armv7l固件平台，你的平台"$(uname -m)"不能安装！！！
		echo_date 退出安装！
		exit 1
	;;
esac

# 低于7.2的固件不能安装
firmware_version=`nvram get extendno|cut -d "X" -f2|cut -d "-" -f1|cut -d "_" -f1`
firmware_comp=`versioncmp $firmware_version 7.2`
if [ "$firmware_comp" == "1" ];then
	echo_date 本插件不支持X7.2以下的固件版本，当前固件版本$firmware_version，请更新固件！
	echo_date 退出安装！
	exit 1
fi

# 如果dnsmasq是mounted状态，先恢复
MOUNTED=`mount|grep -o dnsmasq`
if [ -n "$MOUNTED" ];then
	echo_date 检测到旧版 dnsmasq 替换，恢复固件原版 dnsmasq
	killall dnsmasq >/dev/null 2>&1
	umount /usr/sbin/dnsmasq
	service restart_dnsmasq >/dev/null 2>&1
fi

echo_date 清理旧文件
# dnsmasq / koolbox / base64_encode / resolveip 已被取代，仅保留在清理列表中以删除旧版残留
TARGET_BIN="base64_encode chinadns-ng dnsmasq https_dns_proxy jq koolbox resolveip xl_dns xlctl xlbox xray"
rm -rf /koolshare/xraylite/*
rm -rf /koolshare/scripts/xraylite_*
rm -rf /koolshare/webs/Module_xraylite*
cd /koolshare/bin && rm -f $TARGET_BIN && rm -f cdns chinadns chinadns1 dns2socks httping && cd /tmp
# 清掉插件使用的图片/样式，避免旧版本残留
RES_FILES="icon-xraylite.png xraylite-v1.css xraylite-menu-v1.js"
cd /koolshare/res && rm -rf $RES_FILES layer && cd /tmp
# 清掉已废弃的历史文件（旧样式名、ss_proc_status.htm、旧 socks5 启动项等）
rm -f /koolshare/res/xraylite.css /koolshare/res/shadowsocks.css
rm -rf /koolshare/res/ss_proc_status.htm
rm -rf /koolshare/res/gfwlist.png
find /koolshare/init.d/ -name "*socks5.sh" 2>/dev/null | xargs rm -rf
rm -rf /koolshare/init.d/S89Socks5.sh

echo_date 开始复制文件！
cd /tmp

echo_date 复制相关二进制文件！此步时间可能较长！
echo_date 如果长时间没有日志刷新，请等待2分钟后进入插件看是否安装成功..。
cp -rf /tmp/xraylite/bin/* /koolshare/bin/
chmod 755 /koolshare/bin/*

echo_date 复制相关的脚本文件！
cp -rf /tmp/xraylite/ss/* /koolshare/xraylite/
cp -rf /tmp/xraylite/scripts/* /koolshare/scripts/
cp -rf /tmp/xraylite/install.sh /koolshare/scripts/xraylite_install.sh
cp -rf /tmp/xraylite/uninstall.sh /koolshare/scripts/uninstall_xraylite.sh

echo_date 复制相关的网页文件！
cp -rf /tmp/xraylite/webs/* /koolshare/webs/
cp -rf /tmp/xraylite/res/* /koolshare/res/

echo_date 移除安装包！
rm -rf /tmp/xraylite* >/dev/null 2>&1

echo_date 为新安装文件赋予执行权限...
chmod 755 /koolshare/xraylite/rules/*
chmod 755 /koolshare/xraylite/*
chmod 755 /koolshare/scripts/xraylite_*
chmod 755 /koolshare/bin/*

if [ -n "`ls /tmp/xraylite_backup/P*.sh 2>/dev/null`" ];then
	echo_date 恢复触发脚本!
	mkdir -p /koolshare/xraylite/postscripts
	find /tmp/xraylite_backup -name "P*.sh" | xargs -i mv {} -f /koolshare/xraylite/postscripts
fi

echo_date 创建 xlbox 的软链接（base64 / shuf / netstat）！
for name in base64 shuf netstat; do
	link="/koolshare/bin/$name"
	# 旧版可能指向 koolbox，强制重建
	[ -L "$link" ] && rm -f "$link"
	[ -e "$link" ] && continue
	ln -s /koolshare/bin/xlbox "$link"
done
# 旧版 base64_decode 软链（指向已移除的 base64_encode）一并清掉
[ -L /koolshare/bin/base64_decode ] && [ "`readlink /koolshare/bin/base64_decode`" = "/koolshare/bin/base64_encode" ] && rm -f /koolshare/bin/base64_decode

echo_date 设置一些默认值
[ -z "$xraylite_dns_china" ] && dbus set xraylite_dns_china=11
[ -z "$xraylite_foreign_dns" ] && dbus set xraylite_foreign_dns=10
[ -z "$xraylite_acl_default_mode" ] && [ -n "$xraylite_basic_mode" ] && dbus set xraylite_acl_default_mode="$xraylite_basic_mode"
[ -z "$xraylite_acl_default_mode" ] && [ -z "$xraylite_basic_mode" ] && dbus set xraylite_acl_default_mode=1
[ -z "$xraylite_acl_default_port" ] && dbus set xraylite_acl_default_port=all
[ "$xraylite_basic_v2ray_network" == "ws_hd" ] && dbus set xraylite_basic_v2ray_network="ws"
[ -z "$(dbus get xraylite_reboot_check)" ] && [ -n "$(dbus get xl_reboot_check)" ] && dbus set xraylite_reboot_check="$(dbus get xl_reboot_check)"

# 移除一些没用的值
dbus remove xraylite_basic_version

# 离线安装时设置软件中心内储存的版本号和连接
CUR_VERSION=`cat /koolshare/xraylite/version`
dbus set xraylite_basic_version_local="$CUR_VERSION"
dbus set softcenter_module_xraylite_name="xraylite"
dbus set softcenter_module_xraylite_install="4"
dbus set softcenter_module_xraylite_version="$CUR_VERSION"
dbus set softcenter_module_xraylite_title="XrayLite"
dbus set softcenter_module_xraylite_description="XrayLite for merlin armv7l 380"
dbus set softcenter_module_xraylite_home_url="Module_xraylite.asp"


echo_date 一点点清理工作...
rm -rf /tmp/xraylite* >/dev/null 2>&1
dbus set xraylite_basic_install_status="0"
echo_date XrayLite插件安装成功！

if [ "$xraylite_basic_enable" == "1" ];then
	echo_date 重启XrayLite插件！
	dbus set xraylite_basic_action=1
	sh /koolshare/xraylite/xraylite_config.sh restart
fi
echo_date 更新完毕，请等待网页自动刷新！
