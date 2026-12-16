#!/bin/sh

# xraylite script for AM380 merlin firmware
# by sadog (sadoneli@gmail.com) from koolshare.cn

eval `dbus export xraylite`
source /koolshare/scripts/base.sh
alias echo_date='echo 【$(TZ=UTC-8 date -R +%Y年%m月%d日\ %X)】:'
socksopen_b=`netstat -nlp|grep -w 23456|grep -E "xray"`
if [ -n "$socksopen_b" ] && [ "$xraylite_basic_online_links_goss" == "1" ];then
	echo_date "代理有开启，将使用代理网络..."
	alias curlxx='curl --connect-timeout 8 --max-time 60 -k --socks5-hostname 127.0.0.1:23456 '
else
	echo_date "使用常规网络下载..."
	alias curlxx='curl --connect-timeout 8 --max-time 60 -k'
fi
start_update(){
	url_main="https://raw.githubusercontent.com/qxzg/Actions/master/fancyss_rules"
	url_back=""
	# version dectet
    version_gfwlist1=$(sed -n 1p /koolshare/xraylite/rules/version | awk '{print $1}')
    version_chnroute1=$(sed -n 2p /koolshare/xraylite/rules/version | awk '{print $1}')
    version_cdn1=$(sed -n 4p /koolshare/xraylite/rules/version | awk '{print $1}')
	
	echo ==================================================================================================
	echo_date 开始更新xraylite规则，请等待...
	#wget --no-check-certificate --timeout=8 -qO - "$url_main"/version1 > /tmp/xraylite_version
	curlxx "$url_main"/version1 > /tmp/xraylite_version
	if [ "$?" == "0" ]; then
		echo_date 检测到在线版本文件，继续...
	else
		echo_date 没有检测到在线版本，可能是访问github有问题，去大陆白名单模式试试吧！
		rm -f /tmp/xraylite_version
		exit
	fi
	
	online_content=$(cat /tmp/xraylite_version)
	if [ -z "$online_content" ];then
		rm -f /tmp/xraylite_version
	fi
	
    git_line1=$(sed -n 1p /tmp/xraylite_version)
    git_line2=$(sed -n 2p /tmp/xraylite_version)
    git_line4=$(sed -n 4p /tmp/xraylite_version)
	
    version_gfwlist2=$(echo "$git_line1" | awk '{print $1}')
    version_chnroute2=$(echo "$git_line2" | awk '{print $1}')
    version_cdn2=$(echo "$git_line4" | awk '{print $1}')

    md5sum_gfwlist2=$(echo "$git_line1" | awk '{print $(NF-1)}')
    md5sum_chnroute2=$(echo "$git_line2" | awk '{print $(NF-1)}')
    md5sum_cdn2=$(echo "$git_line4" | awk '{print $(NF-1)}')
	
    EMPTY_MD5="d41d8cd98f00b204e9800998ecf8427e"

	# update gfwlist
	if [ "$xraylite_basic_gfwlist_update" == "1" ];then
		echo_date " --------------------------------------------------------------------"
		if [ ! -z "$version_gfwlist2" ];then
			if [ "$md5sum_gfwlist2" = "$EMPTY_MD5" ] || [ "$version_gfwlist1" != "$version_gfwlist2" ];then
				echo_date 检测到新版本gfwlist，开始更新...
				echo_date 下载gfwlist到临时文件...
				#wget --no-check-certificate --timeout=8 -qO - "$url_main"/gfwlist.conf > /tmp/gfwlist.conf
				curlxx "$url_main"/gfwlist.conf > /tmp/gfwlist.conf
				md5sum_gfwlist1=$(md5sum /tmp/gfwlist.conf | awk '{print $1}')
				if [ "$md5sum_gfwlist1"x = "$md5sum_gfwlist2"x ];then
					echo_date 下载完成，校验通过，将临时文件覆盖到原始gfwlist文件
					mv /tmp/gfwlist.conf /koolshare/xraylite/rules/gfwlist.conf
					sed -i "1s/.*/$git_line1/" /koolshare/xraylite/rules/version
					reboot="1"
					echo_date 【更新成功】你的gfwlist已经更新到最新了哦~
				else
					echo_date 下载完成，但是校验没有通过！
				fi
			else
				echo_date 检测到gfwlist本地版本号和在线版本号相同，不进行更新!
			fi
		else
			echo_date gfwlist文件下载失败！
		fi
	else
		echo_date 然而你并没有勾选gfwlist更新！
	fi
	
	
	# update chnroute
	if [ "$xraylite_basic_chnroute_update" == "1" ];then
		echo_date " --------------------------------------------------------------------"
		if [ ! -z "$version_chnroute2" ];then
			if [ "$md5sum_chnroute2" = "$EMPTY_MD5" ] || [ "$version_chnroute1" != "$version_chnroute2" ];then
				echo_date 检测到新版本chnroute，开始更新...
				echo_date 下载chnroute到临时文件...
				#wget --no-check-certificate --timeout=8 -qO - "$url_main"/chnroute.txt > /tmp/chnroute.txt
				curlxx "$url_main"/chnroute.txt > /tmp/chnroute.txt

				md5sum_chnroute1=$(md5sum /tmp/chnroute.txt | awk '{print $1}')
				if [ "$md5sum_chnroute1"x = "$md5sum_chnroute2"x ];then
					echo_date 下载完成，校验通过，将临时文件覆盖到原始chnroute文件
					mv /tmp/chnroute.txt /koolshare/xraylite/rules/chnroute.txt
					sed -i "2s/.*/$git_line2/" /koolshare/xraylite/rules/version
					reboot="1"
					echo_date 【更新成功】你的chnroute已经更新到最新了哦~
				else
					echo_date md5sum 下载完成，但是校验没有通过！
				fi
			else
				echo_date 检测到chnroute本地版本号和在线版本号相同，不进行更新!
			fi
		else
			echo_date chnroute文件下载失败！
		fi
	else
		echo_date 然而你并没有勾选chnroute更新！
	fi
	
	# update cdn file
	if [ "$xraylite_basic_cdn_update" == "1" ];then
		echo_date " --------------------------------------------------------------------"
		if [ ! -z "$version_cdn2" ];then
			if [ "$md5sum_cdn2" = "$EMPTY_MD5" ] || [ "$version_cdn1" != "$version_cdn2" ];then
				echo_date 检测到新版本cdn名单，开始更新...
				echo_date 下载cdn名单到临时文件...
				#wget --no-check-certificate --timeout=8 -qO - "$url_main"/cdn.txt > /tmp/cdn.txt
				curlxx "$url_main"/cdn.txt > /tmp/cdn.txt
				md5sum_cdn1=$(md5sum /tmp/cdn.txt | awk '{print $1}')
				if [ "$md5sum_cdn1"x = "$md5sum_cdn2"x ];then
					echo_date 下载完成，校验通过，将临时文件覆盖到原始cdn名单文件
					mv /tmp/cdn.txt /koolshare/xraylite/rules/cdn.txt
					sed -i "4s/.*/$git_line4/" /koolshare/xraylite/rules/version
					reboot="1"
					echo_date 【更新成功】你的cdn名单已经更新到最新了哦~
				else
					echo_date 下载完成，但是校验没有通过！
				fi
			else
				echo_date 检测到cdn名单本地版本号和在线版本号相同，不进行更新!
			fi
		else
			echo_date cdn名单文件下载失败！
		fi
	else
		echo_date 然而你并没有勾选cdn名单更新！
	fi
	echo_date " --------------------------------------------------------------------"
	rm -rf /tmp/gfwlist.conf*
	rm -rf /tmp/chnroute.txt*
	rm -rf /tmp/cdn.txt*
	rm -f /tmp/xraylite_version
	
	echo_date XrayLite更新进程运行完毕！
	# write number
	nvram set update_ipset="$(awk 'NR==1{print $1}' /koolshare/xraylite/rules/version)"
	nvram set update_chnroute="$(awk 'NR==2{print $1}' /koolshare/xraylite/rules/version)"
	nvram set update_cdn="$(awk 'NR==4{print $1}' /koolshare/xraylite/rules/version)"
	
    nvram set ipset_numbers=$(grep -c ipset /koolshare/xraylite/rules/gfwlist.conf)
    nvram set chnroute_numbers=$(grep -c . /koolshare/xraylite/rules/chnroute.txt)
    nvram set cdn_numbers=$(grep -c . /koolshare/xraylite/rules/cdn.txt)
	nvram commit >/dev/null 2>&1
	#======================================================================
	if [ "$reboot" == "1" ];then
		echo_date 自动重启xraylite，以应用新的规则文件！请稍后！
		dbus set xraylite_basic_action=1
		sh /koolshare/xraylite/xraylite_config.sh restart
	fi
	echo ==================================================================================================
}

change_cru(){
	echo ==================================================================================================
	sed -i '/xlupdate/d' /var/spool/cron/crontabs/* >/dev/null 2>&1
	if [ "1" == "$xraylite_basic_rule_update" ]; then
		echo_date 应用ss规则定时更新任务：每天"$xraylite_basic_rule_update_time"自动检测更新规则.
		cru a xlupdate "15 $xraylite_basic_rule_update_time * * * /bin/sh /koolshare/scripts/xraylite_rule_update.sh"
	else
		echo_date ss规则定时更新任务未启用！
	fi
}


case $xraylite_basic_update_action in
1)
	#save only
	change_cru
	# incase next time auto update failed
	dbus remove xraylite_basic_update_action
	;;
2)
	#save and apply form we action
	xraylite_basic_gfwlist_update=1
	xraylite_basic_chnroute_update=1
	xraylite_basic_cdn_update=1
	change_cru
	start_update
	dbus remove xraylite_basic_update_action
	;;
*)
	#this is for autoupdate
	change_cru
	start_update
	dbus remove xraylite_basic_update_action
	;;
esac
