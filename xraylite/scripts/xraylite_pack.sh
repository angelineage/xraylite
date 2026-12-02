#!/bin/sh

# Include only distributable plugin files, not device settings or custom hooks.
set -e
root=/koolshare
workdir=/tmp/xl-pack-$$
rm -rf "$workdir"
trap 'rm -rf "$workdir"' 0
stage="$workdir/xraylite"

copy_group() {
	group=$1
	shift
	mkdir -p "$stage/$group"
	for file do
		cp "$root/$group/$file" "$stage/$group/$file" || return 1
	done
}

# 包内目录名与运行目录名不一致时使用：copy_from <包内目录> <源目录> 文件...
copy_from() {
	dst=$1
	src=$2
	shift 2
	mkdir -p "$stage/$dst"
	for file do
		cp "$src/$file" "$stage/$dst/$file" || return 1
	done
}

echo "开始打包…"
mkdir -p "$stage"
cp "$root/scripts/xraylite_install.sh" "$stage/install.sh"
cp "$root/scripts/uninstall_xraylite.sh" "$stage/uninstall.sh"
copy_group bin base64_encode chinadns-ng https_dns_proxy jq koolbox resolveip xray
copy_group scripts xraylite_conf_remove.sh xraylite_conf_restore.sh xraylite_start.sh xraylite_online_update.sh xraylite_pack.sh xraylite_proc_status.sh xraylite_reboot_job.sh xraylite_rule_update.sh xraylite_update.sh xraylite_v2ray_xray.sh xraylite_webtest.sh xraylite_webtest_remove.sh
copy_group webs Module_xraylite.asp Module_xraylite_aggregate.asp
copy_group res icon-xraylite.png xraylite-v1.css xraylite-menu-v1.js
copy_group res/layer layer.js
copy_group res/layer/theme/default layer.css
copy_from ss "$root/xraylite" xraylite_config.sh version
copy_from ss/rules "$root/xraylite/rules" cdn.txt chnroute.txt dnsmasq.postconf gfwlist.conf version

tar -czf "$workdir/xraylite.tar.gz" -C "$workdir" xraylite
mv -f "$workdir/xraylite.tar.gz" /tmp/xraylite.tar.gz
echo "打包完毕：/tmp/xraylite.tar.gz"
