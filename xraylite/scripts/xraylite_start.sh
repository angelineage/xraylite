#!/bin/sh

# xraylite script for AM380 merlin firmware
# by sadog (sadoneli@gmail.com) from koolshare.cn

eval `dbus export xraylite`

if [ "$xraylite_basic_enable" == "1" ];then
	sh /koolshare/xraylite/xraylite_config.sh restart
else
	sh /koolshare/xraylite/xraylite_config.sh stop
fi
