// Port of score.h. 128 BPM, 32 beats per movement. Hardware mixing
// with alternating string banks, staggered echoes and a short noise loop.
#define SPU(a) IO16(0x1c00 + (a))
static void setupSound(void) {
  SPU(0x1aa) = 0;
  for (int i = 0; i < 24; i++) {
    SPU(16 * i) = SPU(16 * i + 2) = 0;
  }
  SPU(0x18c) = SPU(0x18e) = 0xffff;
  SPU(0x190) = SPU(0x192) = SPU(0x194) = SPU(0x196) = SPU(0x198) = SPU(0x19a) = 0;
  SPU(0x1ac) = 4;
  SPU(0x1a6) = sampleAddress[0];
  for (unsigned i = 0; i < sizeof sound / 2; i += 32) {
    for (int j = 0; j < 32; j++)
      SPU(0x1a8) = sound[i + j];
    SPU(0x1aa) = 0xc010;
    for (volatile int j = 0; j < 80; j++) {
    }
    while (SPU(0x1ae) & 1024) {
    }
  }
  SPU(0x1aa) = 0xc000;
  SPU(0x180) = SPU(0x182) = 0x3fff;
}
static const int harmony[][5] = {{38, 53, 57, 60, 64}, {34, 53, 57, 62, 65}, {41, 53, 57, 60, 67},
                                 {36, 52, 55, 60, 62}, {31, 50, 53, 58, 62}, {33, 52, 55, 57, 61}};
static const int form[] = {0, 1, 2, 3, 1, 4, 0, 3, 0, 1, 2, 3, 1, 4, 0, 5,
                           1, 2, 0, 3, 4, 1, 0, 5, 0, 1, 2, 3, 1, 3, 0, 0};
static const int arp[] = {1, 3, 2, 4, 2, 3, 1, 2, 1, 3, 4, 2, 3, 2, 4, 3};
static const int phrase[][6] = {{81, 79, 77, 76, 74, 72},
                                {77, 76, 74, 72, 69, 72},
                                {81, 84, 86, 84, 81, 79},
                                {79, 76, 72, 74, 76, 79}};
static const int pos[] = {0, 6, 8, 14, 20, 26, 32};
typedef struct {
  int start, len, level, pan, inst;
} Voice;
static Voice voice[24];
static int keys, now, glass;
static void play(int v, int inst, int midi, int len, int level, int pan) {
  Voice *a = &voice[v];
  a->start = now;
  a->len = len;
  a->level = level;
  a->pan = pan;
  a->inst = inst;
  int i = v * 16;
  SPU(i + 4) = inst >= 4 ? 1024 : pitch[midi] + (v % 3 - 1);
  SPU(i + 6) = sampleAddress[inst];
  SPU(i + 14) = sampleAddress[inst];
  SPU(i + 8) = 0x00ff;
  SPU(i + 10) = 0;
  keys |= 1 << v;
}
static void step(int n) {
  int k = n / 4, z = n % 4, j = n / 32 % 4, p = k / 32;
  const int *c = harmony[form[n / 32]];
  int drums = (k >= 48 && k < 62) || (k >= 64 && k < 126) || (k >= 160 && k < 223);
  if (!(n % 32)) {
    int base = (n / 32 & 1) * 4;
    for (int i = 0; i < 4; i++)
      play(base + i, 1, c[i + 1], 282, 1630, (i & 1) ? 58 : -58);
    if (!drums)
      play(8, 0, c[0], 250, 3400, 0);
  }
  if (!z && (drums || ((p == 1 || p == 4) && !(k % 2))))
    play(9, 4, 0, 28, drums ? 11000 : 6900, 0);
  if (drums) {
    if (!z && k % 2)
      play(10, 5, 0, 20, 8000, -8);
    if (z == 2 || (p >= 3 && z))
      play(11, 6, 0, z == 2 ? 10 : 5, z == 2 ? 4500 : 2150, z == 2 ? 33 : -46);
    if (z)
      play(8, 0, c[0] + 12 * (z == 3 && k % 2), 7, z == 2 ? 7400 : 6100, 0);
  }
  if (k >= 16 && k < 248) {
    int fast = p == 2 || p == 3 || p == 6;
    int idx = (fast ? n : n / 2) % 16;
    if ((fast || !(z % 2)) && (!(p == 0 || p == 4 || p == 7) || idx % 3 == 0)) {
      int key = c[arp[idx]] + 12 + 12 * (idx == 6);
      play(12 + (glass++ & 3), 2, key, 35, z ? 2170 : 3370, (idx % 3 - 1) * 52);
    }
  }
  if (p >= 3)
    for (int m = 0; m < 6; m++)
      if (n % 32 == pos[m]) {
        int key = phrase[j][m];
        if (j == 3 && (p == 3 || p == 5) && key == 72)
          key = 73;
        if (j == 3 && p == 7) {
          if (m > 1)
            continue;
          key = m ? 74 : 77;
        }
        if (p == 4 || p == 7)
          play(16 + (m & 1), 2, key - 12, 112, 4900, 8);
        else {
          int l = (pos[m + 1] - pos[m]) * 7;
          play(16, 3, key - 12, l, 4400, -14);
          play(17, 3, key, l, 1950, 27);
        }
        play(18 + (m & 1), 2, key - 12, 85, 1550, m % 2 ? 70 : -70);
        voice[18 + (m & 1)].start += 21;
      }
  if ((p == 1 || p == 2 || p == 4 || p == 5) && k % 32 >= 28)
    play(10, 5, 0, 10, 1600 + 230 * (n % 16), n % 2 ? 36 : -36);
  if (k % 32 == 24 && !z && p < 7)
    play(20, 7, 0, 225, 3600, 0);
  if (!(n % 128))
    play(21, 0, 26, 164, 5350, 0);
}
static void music(int t) {
  now = t;
  keys = 0;
  if (!t) {
    glass = 0;
    for (int i = 0; i < 24; i++)
      voice[i].len = 0;
  }
  int n = t * 1024 / 7200;
  if (!t || n != (t - 1) * 1024 / 7200)
    step(n);
  for (int i = 0; i < 24; i++) {
    Voice *a = &voice[i];
    int age = t - a->start, l = a->len, v = a->level;
    if (age < 0 || age >= l)
      v = 0;
    else if (a->inst == 1)
      v = v * min(26, age) / 26 * min(86, l - age) / 86;
    else if (a->inst == 2)
      v = v * 100 / (100 + age * 400 / l + age * age * 2600 / (l * l));
    else if (a->inst == 7)
      v = v * age * age / (l * l);
    else if (a->inst < 4)
      v = v * min(l - age, 4) / 4;
    v = v * min(128, min(t * 6, 7199 - t)) * 3 >> 9;
    SPU(i * 16) = v * (100 - a->pan) / 100;
    SPU(i * 16 + 2) = v * (100 + a->pan) / 100;
  }
  if (keys & 65535)
    SPU(0x188) = keys;
  if (keys >> 16)
    SPU(0x18a) = keys >> 16;
}
