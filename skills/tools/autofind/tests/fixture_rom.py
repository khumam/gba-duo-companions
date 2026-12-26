"""A tiny synthetic GBA game used by the autofind tests (assembled with clang's ARM backend).

Behaviour: boots from a 32 KiB SRAM save (checksum-checked), keeps live values in EWRAM, a save-buffer
copy at 0x02000300 that only START rewrites, a Save on B (live hp, gold and the odd u16 back into SRAM with a fresh checksum), and a menu that loads hp, gold and the odd-address u16 while SELECT is held.
"""
from __future__ import annotations

import subprocess
import tempfile
from pathlib import Path

MAP = {"hp": 0x02000100, "gold": 0x02000104, "odd": 0x02000201, "tick": 0x02000110, "buf_hp": 0x02000304,
       "scene": 0x03000010, "sram_hp": 0x04, "sram_gold": 0x10, "sram_odd": 0x18, "sram_sum": 0x1E}

ASM = r"""
.arm
.text
.global _start
_start:
    b init
    .space 0xBC
    .asciz "SRAM_V113"
    .balign 4
init:
    ldr r4, =0x0E000000
    mov r5, #0
    mov r6, #0
sumloop:
    ldrb r1, [r4, r6]
    add r6, r6, #1
    ldrb r2, [r4, r6]
    add r6, r6, #1
    orr r1, r1, r2, lsl #8
    add r5, r5, r1
    cmp r6, #0x1E
    blt sumloop
    mov r5, r5, lsl #16
    mov r5, r5, lsr #16
    ldrb r1, [r4, #0x1E]
    ldrb r2, [r4, #0x1F]
    orr r1, r1, r2, lsl #8
    cmp r1, r5
    bne main
    ldr r7, =0x02000300
    mov r6, #0
copyloop:
    ldrb r1, [r4, r6]
    strb r1, [r7, r6]
    add r6, r6, #1
    cmp r6, #32
    blt copyloop
    ldrb r1, [r4, #4]
    ldrb r2, [r4, #5]
    orr r1, r1, r2, lsl #8
    ldr r0, =0x02000100
    strh r1, [r0]
    ldrb r1, [r4, #0x10]
    ldrb r2, [r4, #0x11]
    orr r1, r1, r2, lsl #8
    ldrb r2, [r4, #0x12]
    orr r1, r1, r2, lsl #16
    ldrb r2, [r4, #0x13]
    orr r1, r1, r2, lsl #24
    ldr r0, =0x02000104
    str r1, [r0]
    ldr r0, =0x02000201
    ldrb r1, [r4, #0x18]
    strb r1, [r0]
    ldrb r1, [r4, #0x19]
    strb r1, [r0, #1]
    ldr r0, =0x03000010
    mov r1, #255
    strb r1, [r0]
main:
    ldr r8, =0x04000006
    ldr r9, =0x04000130
    ldr r10, =0x02000110
    ldr r11, =0x02000120
    ldr r12, =0x02000100
vw:
    ldrh r1, [r8]
    cmp r1, #160
    bne vw
    ldrh r1, [r10]
    add r1, r1, #1
    strh r1, [r10]
    ldrh r3, [r9]
    mvn r3, r3
    mov r3, r3, lsl #22
    mov r3, r3, lsr #22
    ldr r4, [r11]
    str r3, [r11]
    bic r5, r3, r4
    tst r5, #1
    beq noa
    ldrh r1, [r12]
    sub r1, r1, #1
    strh r1, [r12]
noa:
    tst r5, #8
    beq nost
    ldrh r1, [r12]
    mov r2, #0
    ldr r0, =0x02000304
    stmia r0, {r1, r2}
nost:
    tst r3, #4
    beq nosel
    ldrh r1, [r12]
    ldr r0, =0x02000104
    ldr r1, [r0]
    ldr r0, =0x02000201
    ldrb r1, [r0]
    ldrb r1, [r0, #1]
nosel:
    tst r5, #2
    beq nosave
    ldr r4, =0x0E000000
    ldr r0, =0x02000100
    ldrh r1, [r0]
    strb r1, [r4, #4]
    mov r1, r1, lsr #8
    strb r1, [r4, #5]
    ldr r0, =0x02000104
    ldr r1, [r0]
    strb r1, [r4, #0x10]
    mov r1, r1, lsr #8
    strb r1, [r4, #0x11]
    mov r1, r1, lsr #8
    strb r1, [r4, #0x12]
    mov r1, r1, lsr #8
    strb r1, [r4, #0x13]
    ldr r0, =0x02000201
    ldrb r1, [r0]
    strb r1, [r4, #0x18]
    ldrb r1, [r0, #1]
    strb r1, [r4, #0x19]
    mov r7, #0
    mov r6, #0
sl2:
    ldrb r1, [r4, r6]
    add r6, r6, #1
    ldrb r2, [r4, r6]
    add r6, r6, #1
    orr r1, r1, r2, lsl #8
    add r7, r7, r1
    cmp r6, #0x1E
    blt sl2
    strb r7, [r4, #0x1E]
    mov r7, r7, lsr #8
    strb r7, [r4, #0x1F]
nosave:
vl:
    ldrh r1, [r8]
    cmp r1, #160
    beq vl
    b vw
.ltorg
"""


def build_fixture(path: str) -> dict:
    """Assemble the fixture game to `path` and return its address map."""
    with tempfile.TemporaryDirectory() as d:
        src = Path(d) / "fx.s"
        src.write_text(ASM)
        out = Path(d) / "fx.bin"
        res = subprocess.run(["clang", "--target=armv4t-none-eabi", "-mcpu=arm7tdmi", "-nostdlib", "-fuse-ld=lld",
                              "-Wl,--oformat=binary", "-Wl,-Ttext=0x08000000", "-o", str(out), str(src)],
                             capture_output=True, text=True)
        if res.returncode != 0:
            raise RuntimeError("cannot assemble fixture: " + res.stderr[-400:])
        rom = bytearray(out.read_bytes())
    rom += bytes(max(0, 0x41000 - len(rom)))  # > 256 KiB, or mGBA loads it as a multiboot image into EWRAM
    rom[0xB2] = 0x96  # cartridge magic
    Path(path).write_bytes(bytes(rom))
    return dict(MAP)


def make_save(hp: int = 120, gold: int = 1234, odd: int = 777, valid: bool = True) -> bytes:
    """A 32 KiB SRAM image; bytes 0x1E..0x1F hold the u16 sum of the 15 u16 words before them."""
    sav = bytearray(0x8000)
    sav[4:6] = hp.to_bytes(2, "little")
    sav[0x10:0x14] = gold.to_bytes(4, "little")
    sav[0x18:0x1A] = odd.to_bytes(2, "little")
    total = sum(int.from_bytes(sav[i:i + 2], "little") for i in range(0, 0x1E, 2)) & 0xFFFF
    sav[0x1E:0x20] = ((total if valid else total ^ 0x5A5A) & 0xFFFF).to_bytes(2, "little")
    return bytes(sav)
