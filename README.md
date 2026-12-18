# inFAMOUS: Festival of Blood — Static PC Recompilation (NPUA80657)

Experimental native Windows PC static recompilation of **inFAMOUS: Festival of Blood** (`NPUA80657`, PlayStation 3), **modified and ported by [iagonisx](https://github.com/iagonisx)** based on the open-source *inFAMOUS 2* PC port architecture and `ps3recomp`.

It translates PowerPC Cell (PPU) and Cell SPU code from *inFAMOUS: Festival of Blood* into native x86-64 C/C++ with Vulkan rendering, WASAPI audio, and SDL3 controller support.

> **No copyrighted game files, firmware, or keys are included in this repository.** You must provide your own legally dumped copy of *inFAMOUS: Festival of Blood* (`NPUA80657`), its `.rap` license, and PS3 firmware modules (`liblv2`, `libsysmodule`, `libsre`).

## Credits & Upstream Base

This project was **modified and adapted specifically for *inFAMOUS: Festival of Blood* (`NPUA80657`) by [iagonisx](https://github.com/iagonisx)** (including `NPUA80657` PPU `.text` range `0x77f4bc`, `Wws_Job` policy module relocation to `0x0092D900`, `Infamous2Game.dll` module integration, Brazilian Portuguese language handling, and Windows launcher tooling).

It is built on top of the open-source PlayStation 3 static recompilation work by:

- **[SamiEnazi/infamous2-port](https://github.com/SamiEnazi/infamous2-port)** & **Erik Martins (`infamous2-recomp`)** — Upstream *inFAMOUS 2* Sucker Punch engine runtime (`infamous2-lle`), Vulkan RSX renderer, and slim `clang`+`lld` module builder.
- **[sp00nznet/ps3recomp](https://github.com/sp00nznet/ps3recomp)** — PowerPC Cell PPU/SPU static recompiler (`ppu_lifter.py`, `spu_lifter.py`) and PS3 HLE/LLE runtime.

## Target Binary Metadata (`NPUA80657`)

| Field | Value |
|---|---|
| Title ID | `NPUA80657` (PSN — *inFAMOUS: Festival of Blood*) |
| PPU Hash | `PPU-4f5ef92b0175310104dc0c1dd7f9d0f387c818ea` |
| Decrypted ELF Size | `10,927,304` bytes (`~22,074` PPU frames, `89,462` `bl` sites) |
| Load Segments | `0x00010000` (`0x95ff68` bytes) + `0x00970000` (`0x108880` bytes) |
| `Wws_Job` Policy Module (`WWSJOB_PM_EA`) | `0x0092D900` |

## Building from Your Own Copy (Windows x64)

1. Place your decrypted `EBOOT_fob.elf` in `eboot/EBOOT_fob.elf`:
   ```powershell
   python tools/ps3tool.py decrypt --rap path/to/UP9000-NPUA80657_00-BLOODSHP10041043.rap path/to/EBOOT.BIN eboot/EBOOT_fob.elf
   ```
2. Place or link your `NPUA80657` game files into `game/PS3_GAME/` and decrypted PS3 firmware PRXs (`liblv2.prx`, `libsysmodule.prx`, `libsre.prx`) into `work/fw/`.
3. Run the static recompilation pipeline (PPU lift + SPU lift + jobmods + native module compile):
   ```powershell
   $env:PORT_ENGINE_EXE = "<path-to-prebuilt-engine>\Infamous2Recomp.exe"
   $env:PORT_JOBS = "8"
   python -I tools/rebuild_win.py --only inputs,port,firmware,ppu,spu,jobs,module
   ```
4. Launch the compiled native port:
   ```powershell
   .\Play Festival of Blood.cmd
   # or: powershell -File tools\play_fob.ps1 [-Fullscreen] [-Fps 60] [-Volume 100]
   ```

## Current Status

- [x] `NPUA80657` `EBOOT.BIN` decrypted and verified (`PPU-4f5ef92b0175310104dc0c1dd7f9d0f387c818ea`).
- [x] `Wws_Job` policy module (`WWSJOB_PM_EA`) located at `0x0092D900`.
- [x] Full static recompilation completed (`26,104` PPU functions lifted + SPU + jobmods + firmware PRXs).
- [x] Native x86-64 game module compiled and linked with `clang` + `lld` (`Infamous2Game.dll`, `100.2 MB`, `32,351` bound PPU functions).
- [x] Boot verified: binds module, initializes Vulkan swapchain, Wwise audio (`cellAudio`), SDL3 controller input, SPURS SPU threads, and mounts/reads `NPUA80657` `.psarc` archives (`core.psarc`, `infamous1.psarc_s`).
- [ ] In-game testing, performance tuning, and Festival of Blood-specific native SPU rewrites (currently runs on pure lifted PPU/SPU code with `PS3_NATIVE_JOBS=0`).

## License

See `LICENSE` and third-party notices in `engine/` and `base/`.
