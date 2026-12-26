// rlefind ROM want.bin... : for each tile blob, the run (offset, skip) of the game's RLE stream that yields it
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static unsigned char R[1<<25], W[1<<16];
static int rest(long o, int p, int n) {
  while (p < n) {
    int c = R[o++], k = c & 0x80 ? c & 0x7f : c & 0x3f, m;
    if (!k) return 0;
    m = k < n - p ? k : n - p;
    if (c & 0x80) { if (memcmp(W + p, R + o, m)) return 0; o += k; }
    else { int v = c & 0x40 ? 0 : R[o++]; for (int i = 0; i < m; i++) if (W[p + i] != v) return 0; }
    p += m;
  }
  return 1;
}
int main(int argc, char **argv) {
  FILE *f = fopen(argv[1], "rb"); long len = fread(R, 1, sizeof R, f); fclose(f);
  for (int a = 2; a < argc; a++) {
    f = fopen(argv[a], "rb"); int n = fread(W, 1, sizeof W, f); fclose(f);
    int lead = 1; while (lead < n && W[lead] == W[0]) lead++;
    long found = -1; int skip = 0;
    for (long o = 0x200000; o < len - 2 * n && found < 0; o++) {
      int c = R[o], k = c & 0x80 ? c & 0x7f : c & 0x3f;
      if (!k) continue;
      if (c & 0x80) {
        for (int j = k < n ? k : n; j > 0; j--)
          if (R[o + 1 + k - j] == W[0] && !memcmp(R + o + 1 + k - j, W, j) && rest(o + 1 + k, j, n)) { found = o; skip = k - j; break; }
      } else {
        int v = c & 0x40 ? 0 : R[o + 1];
        if (v == W[0])
          for (int j = k < lead ? k : lead; j > 0; j--)
            if (rest(o + (c & 0x40 ? 1 : 2), j, n)) { found = o; skip = k - j; break; }
      }
    }
    printf("%s %ld %d\n", argv[a], found, skip);
  }
}
