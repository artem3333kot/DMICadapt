# DMICadapt — 适用于 macOS 的 Sound Open Firmware (SOF) DMIC 驱动

> **在 macOS 上将 Intel Smart Sound Technology (SST / cAVS) 数字麦克风 (DMIC) 作为原生 `IOAudioEngine` 输入设备使用。**

[![Platform](https://img.shields.io/badge/Platform-Intel%20cAVS%201.8%20%2F%202.5-0071C5?style=flat-square&logo=intel)](https://github.com/thesofproject/sof)
[![macOS](https://img.shields.io/badge/macOS-13%20%E2%80%93%2026%20(x86__64)-000000?style=flat-square&logo=apple)](https://www.apple.com/macos/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green?style=flat-square)](LICENSE)

`DMICadapt` 是一款面向 **Intel 第 10 代至第 14 代**（Comet Lake 至 Raptor Lake Refresh）平台的独立**通用** macOS 内核扩展（`DMICadapt.kext`）。它直接在内核中引导 **Sound Open Firmware (SOF)**，在运行时根据 SoC 的 PCI ID 自动选择匹配的固件镜像，并将 DSP 的 PDM 数字麦克风作为标准 macOS 内置麦克风（`imic`）暴露出来，同时与 `AppleHDA` / `AppleALC` 和平共存。

---

## 已验证硬件

| 机型 | CPU / SoC | cAVS 代际 | PCI ID | 声卡编解码器 (AppleHDA) | 状态 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Acer Aspire 3 A315-59** | Core i5-1235U (Alder Lake-U) | **cAVS 2.5** | `0x51C8` | 模拟扬声器/耳机口保持不变 | **可用** (`sof-adl.ri`) |
| **联想小新 13 (Lenovo XiaoXin 13)** *(上游基础)* | Core i7-10710U (Comet Lake) | **cAVS 1.8** | `0x02C8` | Realtek ALC257 | **可用** (`sof-cml.ri`) |

### 支持的 Intel cAVS PCI ID 与固件映射

将 [thesofproject/sof-bin](https://github.com/thesofproject/sof-bin/releases) 中 `sof/intel-signed/`（而非 `sof-ipc4/`）目录下的任意或全部 **IPC3** 固件镜像放入 `kext/DMICadapt/Firmware/`。构建系统会自动嵌入所有存在的 `.ri` 文件，`selectFirmware()` 会在启动时选择正确的镜像：

| 世代 / 系列 | cAVS 代际 | Core Mask | PCI ID | 内嵌固件 | 回退固件 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **第 10 代 Comet Lake** | 1.8 | `0xF` | `0x02C8`, `0x06C8` | `sof-cml.ri` | — |
| **Cannon Lake** | 1.8 | `0xF` | `0xA348` | `sof-cnl.ri` | `sof-cml.ri` |
| **第 11 代 Tiger Lake-LP** | 2.5 | `0x1` | `0xA0C8` | `sof-tgl.ri` | — |
| **第 11 代 Tiger Lake-H** | 2.5 | `0x1` | `0x43C8` | `sof-tgl-h.ri` | `sof-tgl.ri` |
| **第 12 代 Alder Lake-P/U/S** | 2.5 | `0x1` | `0x51C8`–`0x51CF`, `0x7AD0`, `0x7A2C`, `0x7A28` | `sof-adl.ri` | — |
| **第 12 代 Alder Lake-N** | 2.5 | `0x1` | `0x54C8` | `sof-adl-n.ri` | `sof-adl.ri` |
| **第 13 / 14 代 Raptor Lake** | 2.5 | `0x1` | `0x51CA`, `0x51CB`, `0x51CE`, `0x51CF`, `0x7A50` | `sof-rpl.ri` | `sof-adl.ri` |

> [!NOTE]
> **第 14 代说明：** 桌面端 Raptor Lake Refresh（`0x7A50`）与移动端 Core 1xxU（`0x51C8..`）仍使用 cAVS 2.5 / IPC3，受支持。Meteor Lake（Core Ultra 1xx）使用 ACE / IPC4（`sof-mtl.ri`），**不兼容**。
>
> **其他笔记本电脑能用吗？**  
> 如果你的笔记本采用连接到 Intel cAVS DSP 的标准双麦 `PDM0` DMIC 阵列（48 kHz / 32-bit），通常可以工作。无论声卡型号如何，模拟扬声器和耳机插孔仍由 `AppleHDA` / `AppleALC` 管理。配备 4 麦阵列（`PDM0 + PDM1`）或自定义 ACPI NHLT 时钟/极性设置的机型，可能需要调整 [DMICadaptDevice.cpp](kext/DMICadapt/DMICadaptDevice.cpp) 中的 `DAI_CONFIG`。

---

## 项目背景

在现代 Intel 笔记本电脑（Comet Lake 至 Alder Lake / Raptor Lake）上，`AppleHDA` / `AppleALC` 仅驱动模拟 HDA 声卡（扬声器和 3.5 mm 耳机口）。PDM 数字麦克风物理连接到 **Intel cAVS DSP**，而非声卡编解码器——因此 macOS 不会初始化它们，任何 `AppleALC` layout ID 或 `DeviceProperties` 注入都无法使其工作。

`DMICadapt` 将 Linux 的 SOF 引导与采集管线整合进单个 macOS 内核扩展，且不会干扰 `AppleHDA`。

---

## 架构说明

```text
                           macOS Kernel
┌────────────────────────────────────────────────────────────────┐
│  DMICadapt.kext                                                │
│                                                                │
│  IOAudioEngine (imic) ◄── DMICadaptKernelAudio (default input) │
│        │  DMIC capture via HDAS DMA (48 kHz / 32-bit / 2ch)    │
│        ▼                                                       │
│  DMICadaptDevice                                               │
│   ├─ PCI & cAVS Gen detection (1.8 vs 2.5 core mask & regs)    │
│   ├─ SOF Firmware (.incbin) ──► CL DMA loader ──► ROM boot     │
│   ├─ IPC3 Mailbox (FW_READY, PIPE3 DMIC topology, PM_RESTORE)  │
│   ├─ Coexistence guards (never hijacks AppleHDA CORB/RIRB)     │
│   └─ Safety fuses (dmicadapt_auto=0 boot-arg & sysctl lab)     │
└────────────────────────────────────────────────────────────────┘
          │ PCI BAR0 / BAR4 (HDA + DSP)
          ▼
   Intel cAVS DSP ──► SOF Firmware (sof-adl.ri) ──► DMIC PDM0 ×2
   (AppleHDA keeps full ownership of speakers & headphone jack)
