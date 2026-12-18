"""Remap Festival of Blood (NPUA80657) SPU jobmod image IDs in work/port/spu/jobmods_register.c
so they align with the engine's GPU Light (219), GPU SSAO (226), and Native Cull (208/209/210)
hooks without colliding with unverified inFAMOUS 2-specific native job IDs (204/213/218/220).
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REG = os.path.join(ROOT, "work", "port", "spu", "jobmods_register.c")

# Confirmed Festival of Blood jobmod -> engine image ID mapping
PINNED_IDS = {
    "jobmod_43398b961dfa_e1390": 208,  # Native Cull 208 (same entry e1390)
    "jobmod_63609c0911ee_e10e8": 209,  # Native Cull 209 (same entry e10e8)
    "jobmod_867e5d2348b3_e2898": 210,  # Native Cull 210 (exact hash match)
    "jobmod_faff3c1dc9a7_e5400": 219,  # GPU Deferred Light job (same entry e5400 + 0x4AC8/0x4578)
    "jobmod_e6fe749031f8_e2060": 226,  # GPU SSAO job (exact hash match + 0x4330)
}

def main():
    if not os.path.isfile(REG):
        sys.exit(f"Not found: {REG}")
    txt = open(REG, "r", encoding="utf-8").read()

    # Match each registration block:
    # spu_begin_image(NNN); <name>_spu_recomp_register();
    # spu_overlay_register_sig(sig, NNN);
    block_re = re.compile(
        r"(spu_begin_image\()(\d+)(\);\s*)(\w+)(_spu_recomp_register\(\);\s*"
        r"spu_overlay_register_sig\(sig,\s*)(\d+)(\);)"
    )

    next_free = 230
    used = set(PINNED_IDS.values())
    mapping = {}

    def repl(m):
        nonlocal next_free
        name = m.group(4)
        if name in PINNED_IDS:
            new_id = PINNED_IDS[name]
        else:
            while next_free in used:
                next_free += 1
            new_id = next_free
            used.add(new_id)
            next_free += 1
        mapping[name] = (int(m.group(2)), new_id)
        return f"{m.group(1)}{new_id}{m.group(3)}{name}{m.group(5)}{new_id}{m.group(7)}"

    new_txt, count = block_re.subn(repl, txt)
    if count == 0:
        sys.exit("ERROR: no jobmod registration blocks matched in jobmods_register.c")

    # Add -8 byte shifted helper aliases for Festival of Blood's Light Job (image 219)
    # so the engine's GPU deferred lighting hook (gpu_light.c) finds 0x5610/0x5640/0x5748/0x5AC8
    alias_decls = (
        "/* Festival of Blood GPU Light helper aliases (-8 byte shift vs inFAMOUS 2) */\n"
        "struct spu_context;\n"
        "typedef void (*fob_spu_fn)(struct spu_context*);\n"
        "extern void spu_register_function(uint32_t addr, fob_spu_fn fn);\n"
        "extern void jobmod_faff3c1dc9a7_e5400_spu_func_00005608(struct spu_context*);\n"
        "extern void jobmod_faff3c1dc9a7_e5400_spu_func_00005638(struct spu_context*);\n"
        "extern void jobmod_faff3c1dc9a7_e5400_spu_func_00005740(struct spu_context*);\n"
        "extern void jobmod_faff3c1dc9a7_e5400_spu_func_00005AC0(struct spu_context*);\n"
    )
    alias_calls = (
        "      spu_register_function(0x00005610u, jobmod_faff3c1dc9a7_e5400_spu_func_00005608);\n"
        "      spu_register_function(0x00005640u, jobmod_faff3c1dc9a7_e5400_spu_func_00005638);\n"
        "      spu_register_function(0x00005748u, jobmod_faff3c1dc9a7_e5400_spu_func_00005740);\n"
        "      spu_register_function(0x00005AC8u, jobmod_faff3c1dc9a7_e5400_spu_func_00005AC0);\n"
    )
    if "fob_spu_fn" not in new_txt:
        new_txt = new_txt.replace(
            "extern void jobmod_faff3c1dc9a7_e5400_spu_recomp_register(void);",
            "extern void jobmod_faff3c1dc9a7_e5400_spu_recomp_register(void);\n" + alias_decls,
            1,
        )
        new_txt = new_txt.replace(
            "jobmod_faff3c1dc9a7_e5400_spu_recomp_register();",
            "jobmod_faff3c1dc9a7_e5400_spu_recomp_register();\n" + alias_calls,
            1,
        )

    with open(REG, "w", encoding="utf-8", newline="\n") as f:
        f.write(new_txt)

    # Also ensure the SSAO jobmod (jobmod_e6fe749031f8_e2060) fills the AO VRAM tile (0xCF800000)
    # with 0xFF (white = 1.0) once on startup so skipping SPU SSAO keeps 60 FPS with full brightness.
    ssao_c = os.path.join(ROOT, "work", "port", "spu", "jobmod_e6fe749031f8_e2060", "spu_recomp.c")
    if os.path.isfile(ssao_c):
        stxt = open(ssao_c, "r", encoding="utf-8").read()
        needle = "void jobmod_e6fe749031f8_e2060_spu_func_00006060(spu_context* ctx) {"
        inject = (
            needle + "\n"
            "    { extern uint8_t* vm_base; static int s_fob_ao_white = 0; "
            "if (!s_fob_ao_white && vm_base) { s_fob_ao_white = 1; "
            "memset(vm_base + 0xCF800000u, 0xFF, 0xF0000u); } }"
        )
        if "s_fob_ao_white" not in stxt and needle in stxt:
            stxt = stxt.replace(needle, inject, 1)
            with open(ssao_c, "w", encoding="utf-8", newline="\n") as f:
                f.write(stxt)
            print("Patched jobmod_e6fe749031f8_e2060 entry to initialize AO VRAM (0xCF800000) to 0xFF.")

    print(f"Remapped {count} Festival of Blood jobmods in {REG}:")
    for name, (old_id, new_id) in sorted(mapping.items(), key=lambda kv: kv[1][1]):
        tag = " [PINNED]" if name in PINNED_IDS else ""
        print(f"  {old_id:3d} -> {new_id:3d}  {name}{tag}")

if __name__ == "__main__":
    main()
