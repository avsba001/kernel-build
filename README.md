# XanMod 云内核

一键编译所需的 XanMod 内核，一键检测并安装适合当前 CPU 的内核。面向 Debian/Ubuntu VPS 和云服务器。

## 一键编译

进入仓库 **Actions → XanMod 内核矩阵构建 → Run workflow**，选择需要的内核版本和 CPU 配置组合。构建完成后，从 **Releases** 下载 `.deb` 内核镜像和 headers 软件包。

| 输入 | 用法 |
| --- | --- |
| 内核版本 | `[]` 构建默认的 6.12、6.18、7.0、7.3；`["7.3"]` 编译指定版本；`["6.18","7.3"]` 编译多个版本 |
| CPU 配置组合 | 支持 `v2-intel`、`v2-amd`、`v3-intel`、`v3-amd`，默认全部构建；也可填写 `["v3-amd"]` 等指定组合 |

- 手动构建的 `bbr` 可选 `both`（默认）、`bbrv1`、`bbrv3`。`both` 构建所选系列支持的全部版本。显式选择 `bbrv1` 时，所有所选系列都必须是 **6.18** 或 **7.3**。
- 单组补建可填写 `versions=["7.3"]`、`profiles=["v2-intel"]` 和 `bbr=bbrv3`。先开启 `config_only` 运行源码与 `olddefconfig` 检查，再关闭它构建并发布软件包。手动构建默认关闭 `cleanup_releases`。
- 每月 1 日自动构建 **6.12、6.18、7.3**，共 20 组。6.12 仅构建 BBRv3，6.18 和 7.3 均构建 BBRv1 和 BBRv3。7.0 仅手动构建，支持 BBRv3。
- 同一轮同系列使用同一 XanMod 提交。BBRv1 只撤回一笔 BBRv3 提交；不能识别或不能干净撤回时，不发布 BBRv1 包。
- **6.x、7.x 独立配置**，新增内核大版本需补充对应配置。
- **v2/v3 指令集基线 + Intel/AMD 厂商配置**，不绑定具体 CPU 型号。
- 面向无 GPU 的 VPS 虚拟机，禁用 DRM 显卡驱动，保留 EFI/VESA framebuffer、Cirrus/VGA framebuffer 与文本控制台支持。
- 面向代理、反代和通用云 VPS：裁剪 USB gadget、USB/IP、USB 存储与串口等外设、MMC/MemoryStick、COMEDI/IIO、RDMA、测试模块，以及专用物理设备驱动（直接在 `config/6.x/config.sh` 和 `config/7.x/config.sh` 中配置）。保留通用 PCI USB 控制器、USB HID、云网卡和虚拟磁盘驱动。
- 保留 TUN、nftables/TPROXY、IPv6、bridge、veth 和网络命名空间；保留相应 CPU 厂商的 KVM 以及 vhost。嵌套虚拟化还需要云平台向 VPS 透传 VT-x/AMD-V。配置完成后会检查裁剪项与关键保留项。
- 关闭函数追踪、kprobe/uprobe、动态调试、KFENCE、页毒化与调度统计，保留网络 eBPF 和 BTF；依赖探针的 bpftrace/BCC 功能不再支持。
- 禁用 Chrome、Surface、Mellanox 平台管理及 x86 厂商平台驱动、ACPI-WMI，并关闭会重新选择 P2SB 的实体芯片组驱动；不影响 Mellanox 网卡或虚拟机网络/存储驱动。
- 使用 **LLVM/Clang 23、O3、Full LTO**，默认 **BBR + fq**。
- GitHub Runner 默认使用 1 个构建任务，链接线程和 Full LTO 代码生成分区均限制为 1，并配置至少 8 GiB swap，降低链接阶段内存耗尽的风险。

## 发布去重

- 按“内核系列 + 完整 CPU 配置 + BBR 版本”独立去重；新版必须包含完整的 image/headers 才参与去重。
- 定时构建及开启 `cleanup_releases` 的手动构建在成功发布后删除同组合的旧 Release 和 tag。按构建 run ID 判定新旧，避免旧任务较晚完成时覆盖新构建。发布失败不会触发清理。
- 每周日执行全量去重；也可在 **Actions → 清理重复内核发布** 手动运行，默认仅预览，取消 `dry_run` 后实际删除。
- 新标签格式为 `xanmod-cloud-系列-CPU配置-BBR版本-run_id`。旧的无 BBR 后缀发布独立去重；跳过草稿、预发布、未知标签和孤立标签。

## 一键检测安装

在目标服务器运行：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/avsba001/kernel-build/refs/heads/main/install.sh)
```

脚本自动检测 CPU 的 **v2/v3 指令集与 Intel/AMD 厂商**，匹配对应内核。选择 `6.18`、`7.3` 或 `latest` 后可选 BBR，默认 BBRv3；其他系列固定 BBRv3。仅匹配带相应 BBR 标记的完整发布，不会回退到另一算法或旧的无标记包。确认后才下载和安装，重启后生效。

需要 x86-64 Debian/Ubuntu、`python3`、`curl`，以及 root 或 sudo 权限。CPU 不满足 v2 或没有匹配的完整发布包时停止安装。
