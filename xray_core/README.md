# xray_core — R6300v2 专用 Xray 内核构建说明

本目录记录如何从 **官方 XTLS/Xray-core 源码** 自行编译适用于 R6300v2（Merlin 380，kernel 2.6.36，armv7l）的静态内核，避免使用来源不明的精简/修改二进制。

## 当前发布产物

| 项目 | 值 |
|---|---|
| 上游版本 | `v26.11.9`（commit `676eaf66f8f05d4d558ee7a74b4736623d3feeb9`） |
| 本地构建提交 | `676eaf6`（`git describe --always --dirty`） |
| Go | 1.27.5 windows/amd64（`D:/Documents/Buddy/toolchains/go/go`） |
| 目标平台 | `GOOS=linux GOARCH=arm GOARM=5 CGO_ENABLED=0`（ELF32 ARM EABI5 静态，无 PT_INTERP） |
| 原始产物 | `xray_linux_armv5_raw`，34,668,668 字节，md5 `5e1c0eee413f62c08062e73df46c8b56` |
| 发布压缩版 | **8,054,072 字节**，md5 `3c38158ff46548e4f2dfbc84ca648300`（UPX 3.94 `--lzma -9`，23.23%） |
| 插件内路径 | `xraylite/bin/xray`、`380_armv5/xray/v26.11.9/xray` |

> 必须使用**默认的完整 `main/distro/all` 构建**（不要加任何裁剪 tag/补丁）。部分第三方精简构建会报
> `failed to build observatory configuration > infra/conf: observatory is disabled in this build`，
> 这种内核无法加载插件的本地聚合配置（`observatory` + `balancer` + `leastPing`）。

## 构建步骤（Git Bash）

```sh
. /d/Documents/Buddy/toolchains/env.sh
cd /d/Documents/Buddy/spaces/2026_11_14_20-23-30/xraylite-plugin/xray_core
./build-xray.sh                 # 默认拉取 v26.11.9 到公共工具链目录并构建
./build-xray.sh --install       # 同时复制到 xraylite/bin/xray 与 380_armv5 内核更新库
```

脚本等价的手工命令：

```sh
git clone --depth 1 --branch v26.11.9 https://github.com/XTLS/Xray-core.git /d/Documents/Buddy/toolchains/xray-core/v26.11.9
cd /d/Documents/Buddy/toolchains/xray-core/v26.11.9
export PATH="/d/Documents/Buddy/toolchains/go/go/bin:$PATH"
export GOPROXY=https://goproxy.cn,direct
go mod download
COMMID=$(git describe --always --dirty)
CGO_ENABLED=0 GOOS=linux GOARCH=arm GOARM=5 go build \
  -o ../../../../spaces/2026_11_14_20-23-30/xraylite-plugin/xray_core/out/xray.raw \
  -trimpath -buildvcs=false -gcflags="all=-l=4" \
  -ldflags="-X github.com/xtls/xray-core/core.build=${COMMID} -s -w -buildid=" ./main
cp out/xray.raw out/xray && /d/Documents/Buddy/toolchains/upx/upx394w/upx.exe --lzma -9 out/xray
```

构建参数来自上游 `.github/workflows/release.yml`：`-trimpath -buildvcs=false -gcflags="all=-l=4" -ldflags="-X ...core.build=${COMMID} -s -w -buildid="`。

## UPX 选择

- 本内核推荐并已验证：**UPX 3.94 `--lzma -9` → 8,054,072 字节**，在 2.6.36 上启动、完整配置、代理与测速均正常。
- UPX 5.3.1 实测也能在 R6300v2 上运行（此前 `UPX-5.0 wants memfd_create()` 问题在 5.3.1 未复现），但同一内核压出来是 8,056,096 字节，反而比 3.94 大 2,024 字节，因此暂不采用。
- 旧记录“UPX 4/5 全部不能用于 2.6.36”应修正为：**某些 4/5 版本不可用，5.3.1 实测可用；但 3.94 体积更小且长期验证充分，继续作为默认**。

## R6300v2 验证记录（2026-12-16）

- `xray -version`：`Xray 26.11.9 (Xray, Penetrates Everything.) 676eaf6 (go1.27.5 linux/arm)`
- 当前生产配置（含 `observatory` + `roundRobin` 聚合）`xray -test`：`Configuration OK.`
- 临时端口隔离实例：`roundRobin` 与 `leastPing`（`probeInterval=5s`）都能选路并代理成功；Google `generate_204` 返回 204（~0.6s），百度 200（~0.5s）。
- 部署后重启插件：xray 与 xl_dns 正常；DNS 百度 3ms / google 74ms / github 83ms，AAAA 返回空 NOERROR；`xlctl health` 国内 56ms / 国外 801ms；`xlctl webtest --node 3` 317ms `[S]`。
- 内存：新内核生产 RSS 约 41.5 MB（峰值 42.2 MB、8 线程）；旧 26.6.1 约 31.8 MB（9 线程），增加约 10 MB。
- 体积：压缩后 8.05 MB（旧 4.65 MB，+3.40 MB）；离线安装包将增加约 3.4 MB（尚未重建）。
- 回退：路由器保留旧内核 `/tmp/xray_old_20261216`（md5 `1ea9bf524b3031d5c70019f3a3597b86`），重启后会消失；仓库 `HEAD~` 中保留旧 `xraylite/bin/xray`。

## 注意事项

- 切勿使用 `GOARM=7` / `musleabihf`；R6300v2 需要 `GOARM=5` 软浮点兼容代码。
- 当前官方源码中不存在 `merlin_client` 构建标签；旧内核的 `-tags=merlin_client` 属于历史定制构建，本内核使用官方默认全量构建并已实测兼容插件功能。
- 升级内核后记得同步 `xraylite/bin/xray`、`380_armv5/xray/<版本>/xray`、`md5sum.txt`、`latest.txt` 与离线安装包。
