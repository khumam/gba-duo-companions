// gbc-harness: headless mGBA for GB/GBC. usage: gbc-harness rom   (commands on stdin)
//  keys HEX N   (A 1 B 2 SELECT 4 START 8 RIGHT 10 LEFT 20 UP 40 DOWN 80) | run N | ppm FILE
//  dump FILE    WRAM banks 0..7 (32 KB) then HRAM (127 bytes)
//  vram FILE    VRAM 16 KB, 64 palette colours (u16, BG 0..31 then OBJ), OAM 160 bytes
//  ss FILE | load FILE   save / load a state (skip the intro on later runs)
//  rd ADDR LEN (one hex line, as gba-harness prints it) | wr ADDR VALUE WIDTH (hex, hex, bytes; a bus write)
//  A game.sav / rom.sav next to the ROM is loaded as the save.
// Build: skills/tools/harness/build-gbc.sh. Drive with harness/play.py (--harness gbc-harness), same steps as GBA
// except vram: (use raw:vram_/abs/path). Memory dumps are what packkit/run.lua reads for a GB / GBC ROM.
#include <mgba/core/core.h>
#include <mgba/core/blip_buf.h>
#include <mgba/core/serialize.h>
#include <mgba/internal/gb/gb.h>
#include <mgba-util/vfs.h>
#include <stdio.h>
#include <string.h>

int main(int argc, char** argv) {
    struct mCore* c = mCoreFind(argv[1]);
    if (!c) { fprintf(stderr, "no core\n"); return 1; }
    c->init(c);
    static color_t buf[256 * 224];
    c->setVideoBuffer(c, buf, 160);
    mCoreInitConfig(c, NULL);
    mCoreLoadFile(c, argv[1]);
    mCoreAutoloadSave(c);
    c->reset(c);
    struct GB* gb = (struct GB*) c->board;
    char cmd[64], arg[512];
    while (scanf("%63s", cmd) == 1) {
        if (!strcmp(cmd, "keys")) {
            int k, n;
            scanf("%x %d", &k, &n);
            for (int i = 0; i < n; i++) { c->setKeys(c, k); c->runFrame(c); }
        } else if (!strcmp(cmd, "run")) {
            int n;
            scanf("%d", &n);
            for (int i = 0; i < n; i++) { c->setKeys(c, 0); c->runFrame(c); }
        } else if (!strcmp(cmd, "ppm")) {
            scanf("%511s", arg);
            FILE* o = fopen(arg, "wb");
            fprintf(o, "P6\n160 144\n255\n");
            for (int i = 0; i < 160 * 144; i++) {
                unsigned p = buf[i];
                fputc(p & 255, o); fputc((p >> 8) & 255, o); fputc((p >> 16) & 255, o);
            }
            fclose(o);
        } else if (!strcmp(cmd, "ss")) {
            scanf("%511s", arg);
            struct VFile* vf = VFileOpen(arg, O_CREAT | O_TRUNC | O_RDWR);
            if (!vf || !mCoreSaveStateNamed(c, vf, SAVESTATE_SAVEDATA)) fprintf(stderr, "state not saved\n");
            if (vf) vf->close(vf);
        } else if (!strcmp(cmd, "load")) {
            scanf("%511s", arg);
            struct VFile* vf = VFileOpen(arg, O_RDONLY);
            if (!vf || !mCoreLoadStateNamed(c, vf, SAVESTATE_SAVEDATA)) fprintf(stderr, "state not loaded\n");
            if (vf) vf->close(vf);
        } else if (!strcmp(cmd, "dump")) {
            scanf("%511s", arg);
            FILE* o = fopen(arg, "wb");
            fwrite(gb->memory.wram, 1, 0x8000, o);
            fwrite(gb->memory.hram, 1, 127, o);
            fclose(o);
        } else if (!strcmp(cmd, "vram")) {
            scanf("%511s", arg);
            FILE* o = fopen(arg, "wb");
            fwrite(gb->video.vram, 1, 0x4000, o);
            fwrite(gb->video.palette, 2, 64, o);
            fwrite(&gb->video.oam, 1, 160, o);
            fclose(o);
        } else if (!strcmp(cmd, "rd")) {
            unsigned a, n;
            scanf("%x %u", &a, &n);
            for (unsigned i = 0; i < n; i++) printf("%02x", (unsigned) c->rawRead8(c, a + i, -1) & 255);
            printf("\n");
            fflush(stdout);
        } else if (!strcmp(cmd, "wr")) {
            unsigned a, v, w;
            scanf("%x %x %u", &a, &v, &w);
            for (unsigned i = 0; i < w; i++) c->busWrite8(c, a + i, (v >> (8 * i)) & 255);
        } else {
            fprintf(stderr, "unknown command %s\n", cmd);
            return 1;
        }
    }
    c->deinit(c);
    return 0;
}
