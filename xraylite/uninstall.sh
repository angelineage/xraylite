#! /bin/sh

# xraylite script for AM380 merlin firmware
# by sadog (sadoneli@gmail.com) from koolshare.cn

# 兼容：若旧版仍在，先停旧版
[ -f /koolshare/ss/ssconfig.sh ] && sh /koolshare/ss/ssconfig.sh stop 2>/dev/null
[ -f /koolshare/xraylite/xraylite_config.sh ] && sh /koolshare/xraylite/xraylite_config.sh stop 2>/dev/null
sh /koolshare/scripts/xraylite_conf_remove.sh 2>/dev/null
sleep 1

# 如果dnsmasq是mounted状态，先恢复
MOUNTED=`mount|grep -o dnsmasq`
if [ -n "$MOUNTED" ];then
	echo "恢复原版 dnsmasq"
	killall dnsmasq >/dev/null 2>&1
	umount /usr/sbin/dnsmasq
	service restart_dnsmasq >/dev/null 2>&1
fi
# dnsmasq / koolbox / base64_encode / resolveip 为旧版残留，保留在此以清理
TARGET_BIN="base64_encode chinadns-ng dnsmasq https_dns_proxy jq koolbox resolveip xl_dns xlctl xlbox xray"

rm -rf /koolshare/xraylite/* /koolshare/ss/*
rm -rf /koolshare/scripts/xraylite_* /koolshare/scripts/ss_*
rm -rf /koolshare/webs/Module_xraylite* /koolshare/webs/Main_XrayLite* /koolshare/webs/Main_Ss* /koolshare/webs/uninstall_shadowsocks.sh
rm -f /koolshare/scripts/uninstall_shadowsocks.sh /koolshare/res/icon-shadowsocks.png /koolshare/res/shadowsocks.css /koolshare/res/ss-menu.js
cd /koolshare/bin && rm -f $TARGET_BIN && cd /tmp
for name in base64 shuf netstat base64_decode; do
	link="/koolshare/bin/$name"
	[ -L "$link" ] || continue
	case "$name:$(readlink "$link")" in
		base64:/koolshare/bin/xlbox|shuf:/koolshare/bin/xlbox|netstat:/koolshare/bin/xlbox)
			rm -f "$link" ;;
		base64:/koolshare/bin/koolbox|shuf:/koolshare/bin/koolbox|netstat:/koolshare/bin/koolbox|base64_decode:/koolshare/bin/base64_encode)
			rm -f "$link" ;;
	esac
done
RES_FILES="icon-xraylite.png xraylite-v1.css xraylite-menu-v1.js"
cd /koolshare/res && rm -rf $RES_FILES layer && cd /tmp
rm -f /koolshare/res/xraylite.css /koolshare/res/xraylite-v1.css
rm -rf /koolshare/res/ss_proc_status.htm
rm -rf /koolshare/res/gfwlist.png
find /koolshare/init.d/ -name "*socks5.sh" 2>/dev/null | xargs rm -rf

# remove start up command
sed -i '/xraylite_start.sh/d' /koolshare/scripts/wan-start >/dev/null 2>&1
sed -i '/xraylite_config.sh/d' /koolshare/scripts/nat-start >/dev/null 2>&1

dbus remove softcenter_module_xraylite_home_url
dbus remove softcenter_module_xraylite_install
dbus remove softcenter_module_xraylite_title
dbus remove softcenter_module_xraylite_description
dbus remove softcenter_module_xraylite_md5
dbus remove softcenter_module_xraylite_version
dbus remove softcenter_module_xraylite_name
for key in $(dbus list softcenter_module_shadowsocks | cut -d= -f1); do dbus remove "$key"; done
for key in $(dbus list ss | grep '^ss_' | cut -d= -f1); do dbus remove "$key"; done
for key in $(dbus list ssconf_basic | cut -d= -f1); do dbus remove "$key"; done

dbus remove xraylite_basic_enable
dbus remove xraylite_basic_version_local
dbus remove xraylite_basic_version_web
