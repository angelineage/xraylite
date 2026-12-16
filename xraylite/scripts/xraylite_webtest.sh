#!/bin/sh

# xraylite script for AM380 merlin firmware
# by sadog (sadoneli@gmail.com) from koolshare.cn
# 测速编排已迁移到 Rust xlctl（并发调度、临时配置/进程生命周期、curl 探测与 dbus 写入）

source /koolshare/scripts/base.sh
alias echo_date='echo 【$(TZ=UTC-8 date -R +%Y年%m月%d日\ %X)】:'

LOCK_FILE=/tmp/xraylite_webtest.lock
exec 233>"$LOCK_FILE"
flock -n 233 || {
	echo_date "已有测速任务在运行，请稍候再试！"
	exit 1
}

PATH="/koolshare/bin:/usr/sbin:/usr/bin:/sbin:/bin:$PATH" /koolshare/bin/xlctl webtest
