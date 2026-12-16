// SYZYGY, a native R3000A adaptation of Astra's Apple silicon demo
typedef unsigned int u32;
typedef unsigned short u16;
typedef unsigned char u8;
#include "tables.h"
#define IO32(a) (*(volatile u32 *)(0x1f800000u + (a)))
#define IO16(a) (*(volatile u16 *)(0x1f800000u + (a)))
#define STAT IO32(0x1814)
#define IRQ IO16(0x1070)
#define mark ((volatile u32 *)0x8000ff00)
#define S(a) sintab[(a) & 1023]
#define C(a) S((a) + 256)
static inline int min(int a, int b) { return a < b ? a : b; }
static inline int max(int a, int b) { return a > b ? a : b; }
static inline int abs(int a) { return a < 0 ? -a : a; }
static inline u32 xy(int x, int y) { return (u16)x | ((u32)y << 16); }
static inline u32 rgb(int r, int g, int b) { return r | (g << 8) | (b << 16); }
static inline void ready(void) {
  while (!(STAT & 0x04000000)) {
  }
}
static inline void gp(u32 x) { IO32(0x1810) = x; }
static void init(void) {
  IO16(0x1074) = 0;
  IO32(0x10f0) = 0; // No BIOS DMA jobs during the exhibition
  STAT = 0;
  STAT = 0x08000001;
  STAT = 0x06c60260;
  STAT = 0x07042018;
  STAT = 0x05000000;
  STAT = 0x03000000;
}
static void begin(int y) {
  while (!(STAT & 0x04000000)) {
  }
  gp(0xe1000620);
  gp(0xe3000000 | ((y + 40) << 10));
  gp(0xe4000000 | ((y + 199) << 10) | 319);
  gp(0xe5000000 | ((y + 120) << 11) | 160);
  gp(0x02000000);
  gp(xy(0, y));
  gp(xy(320, 240));
}
static void rect(int x, int y, int w, int h, u32 c) {
  ready();
  gp(0x60000000 | c);
  gp(xy(x, y));
  gp(xy(w, h));
}
#include "music.h"
#include "scene.h"
#include "end.h"
int main(void) {
  init();
  setupSound();
  int y = 256;
  for (int t = 0;; t = (t + 1) % 7200) {
    music(t);
    begin(y);
    render(t);
    while (!(STAT & 0x04000000)) {
    }
    IRQ = 0;
    while (!(IRQ & 1)) {
    }
    STAT = 0x05000000 | (y << 10);
    mark[0] = t;
    mark[1] = t / 900;
    mark[2] = t * 1024 / 7200;
    mark[3] = 0x53595a59;
    y ^= 256;
  }
}
