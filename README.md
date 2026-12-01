# DMICadapt — Sound Open Firmware (SOF) DMIC Driver for macOS

> **Intel Smart Sound Technology (SST / cAVS) digital microphones (DMIC) on macOS — as a native `IOAudioEngine` input device.**

[![Platform](https://img.shields.io/badge/Platform-Intel%20cAVS%201.8%20%2F%202.5-0071C5?style=flat-square&logo=intel)](https://github.com/thesofproject/sof)
[![macOS](https://img.shields.io/badge/macOS-13%20%E2%80%93%2026%20(x86__64)-000000?style=flat-square&logo=apple)](https://www.apple.com/macos/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green?style=flat-square)](LICENSE)

`DMICadapt` is a standalone, **universal** macOS kernel extension (`DMICadapt.kext`) for **Intel 10th–14th Gen** platforms (Comet Lake through Raptor Lake Refresh). It boots **Sound Open Firmware (SOF)** directly in-kernel, automatically selects the matching firmware blob for your SoC's PCI ID at runtime, and exposes the DSP's PDM digital microphones as a standard macOS internal microphone (`imic`) — coexisting peacefully with `AppleHDA` / `AppleALC`.

---

## Verified Hardware

| Machine | CPU / SoC | cAVS Gen | PCI ID | Codec (AppleHDA) | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Acer Aspire 3 A315-59** | Core i5-1235U (Alder Lake-U) | **cAVS 2.5** | `0x51C8` | Analog speakers/jack untouched | **Working** (`sof-adl.ri`) |
| **Lenovo XiaoXin 13** *(upstream base)* | Core i7-10710U (Comet Lake) | **cAVS 1.8** | `0x02C8` | Realtek ALC257 | **Working** (`sof-cml.ri`) |

### Supported Intel cAVS PCI IDs & Firmware Mapping

Place any (or all) of the **IPC3** firmware blobs from `sof/intel-signed/` in [thesofproject/sof-bin](https://github.com/thesofproject/sof-bin/releases) into `kext/DMICadapt/Firmware/`. The build system automatically embeds every present `.ri` file, and `selectFirmware()` chooses the right one at boot:

| Generation / Family | cAVS Gen | Core Mask | PCI IDs | Embedded Firmware | Fallback |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **10th Gen Comet Lake** | 1.8 | `0xF` | `0x02C8`, `0x06C8` | `sof-cml.ri` | — |
| **Cannon Lake** | 1.8 | `0xF` | `0xA348` | `sof-cnl.ri` | `sof-cml.ri` |
| **11th Gen Tiger Lake-LP** | 2.5 | `0x1` | `0xA0C8` | `sof-tgl.ri` | — |
| **11th Gen Tiger Lake-H** | 2.5 | `0x1` | `0x43C8` | `sof-tgl-h.ri` | `sof-tgl.ri` |
| **12th Gen Alder Lake-P/U/S** | 2.5 | `0x1` | `0x51C8`–`0x51CF`, `0x7AD0`, `0x7A2C`, `0x7A28` | `sof-adl.ri` | — |
| **12th Gen Alder Lake-N** | 2.5 | `0x1` | `0x54C8` | `sof-adl-n.ri` | `sof-adl.ri` |
| **13th / 14th Gen Raptor Lake** | 2.5 | `0x1` | `0x51CA`, `0x51CB`, `0x51CE`, `0x51CF`, `0x7A50` | `sof-rpl.ri` | `sof-adl.ri` |

> [!NOTE]
> **14th Gen note:** Desktop Raptor Lake Refresh (`0x7A50`) and mobile Core 1xxU (`0x51C8..`) still use cAVS 2.5 / IPC3 and are supported. Meteor Lake (Core Ultra 1xx) uses ACE / IPC4 (`sof-mtl.ri`) and is **not** compatible.
>
> **Will this work on other laptops?**  
> Yes, if your laptop uses a standard 2-mic `PDM0` DMIC array (48 kHz / 32-bit) wired to the Intel cAVS DSP. Analog speakers and headphone jacks remain managed by `AppleHDA` / `AppleALC`, regardless of codec model. Machines with 4-mic arrays (`PDM0 + PDM1`) or custom ACPI NHLT clock/polarity settings may require adjusting `DAI_CONFIG` in [DMICadaptDevice.cpp](kext/DMICadapt/DMICadaptDevice.cpp).

---

## Why This Exists

On modern Intel laptops (Comet Lake through Alder Lake/Raptor Lake), `AppleHDA` / `AppleALC` only drives the analog HDA codec (speakers and 3.5 mm jack). The PDM digital microphones are physically wired to the **Intel cAVS DSP**, not the codec — so macOS never initializes them, and no `AppleALC` layout ID or `DeviceProperties` injection can ever make them work.

`DMICadapt` brings Linux's SOF boot & capture pipeline into a single macOS kext without interfering with `AppleHDA`.

---

## Architecture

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
