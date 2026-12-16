#!/bin/sh

# xraylite script for AM380 merlin firmware
# 国内外连通性检测 + 看门狗（xlctl Rust 实现）
# 触发：插件启动时执行一次（后台）+ cron 每分钟刷新
# 前端通过 /dbconf?p=xraylite_status 读取 xraylite_status_foreign / xraylite_status_domestic

source /koolshare/scripts/base.sh 2>/dev/null

XLCTL_PATH="/koolshare/bin:/usr/sbin:/usr/bin:/sbin:/bin:$PATH"

# 连通性探测：结果写入 dbus，供首页"运行状态"显示（值不变不写 dbus）
PATH="$XLCTL_PATH" /koolshare/bin/xlctl health --write-dbus >/dev/null 2>&1

# 看门狗：仅在插件启用且 xray/xl_dns 进程或 23456/7913 端口异常时触发插件重启
# （带 300 秒冷却与 /tmp 锁，避免探测抖动造成重启风暴）
PATH="$XLCTL_PATH" /koolshare/bin/xlctl watchdog --once --quiet >/dev/null 2>&1

exit 0
