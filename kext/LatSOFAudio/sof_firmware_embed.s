// Multi-SoC SOF firmware embedding.
// Any sof-*.ri present in LatSOFAudio/Firmware/ at build time is embedded;
// missing blobs emit size = 0 so the kext links cleanly and selects at runtime.

.macro EMBED_FW name, path
.section __DATA,__sof_fw
.globl _sof_fw_\name\()_data
_sof_fw_\name\()_data:
.incbin "\path"
_sof_fw_\name\()_data_end:

.section __DATA,__sof_fwsz
.globl _sof_fw_\name\()_size
_sof_fw_\name\()_size:
.quad _sof_fw_\name\()_data_end - _sof_fw_\name\()_data
.endm

.macro EMPTY_FW name
.section __DATA,__sof_fw
.globl _sof_fw_\name\()_data
_sof_fw_\name\()_data:
.byte 0

.section __DATA,__sof_fwsz
.globl _sof_fw_\name\()_size
_sof_fw_\name\()_size:
.quad 0
.endm

#ifdef HAS_FW_CML
EMBED_FW cml, "LatSOFAudio/Firmware/sof-cml.ri"
#else
EMPTY_FW cml
#endif

#ifdef HAS_FW_CNL
EMBED_FW cnl, "LatSOFAudio/Firmware/sof-cnl.ri"
#else
EMPTY_FW cnl
#endif

#ifdef HAS_FW_TGL
EMBED_FW tgl, "LatSOFAudio/Firmware/sof-tgl.ri"
#else
EMPTY_FW tgl
#endif

#ifdef HAS_FW_TGL_H
EMBED_FW tgl_h, "LatSOFAudio/Firmware/sof-tgl-h.ri"
#else
EMPTY_FW tgl_h
#endif

#ifdef HAS_FW_ADL
EMBED_FW adl, "LatSOFAudio/Firmware/sof-adl.ri"
#else
EMPTY_FW adl
#endif

#ifdef HAS_FW_ADL_N
EMBED_FW adl_n, "LatSOFAudio/Firmware/sof-adl-n.ri"
#else
EMPTY_FW adl_n
#endif

#ifdef HAS_FW_RPL
EMBED_FW rpl, "LatSOFAudio/Firmware/sof-rpl.ri"
#else
EMPTY_FW rpl
#endif
