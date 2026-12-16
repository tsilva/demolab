// Fixed-point effects for 320x160 in the middle of a 320x240 display.
// Colors are packed as BBGGRR, angles are turns / 1024.
#define ADD 0x02000000
#define ICE 0xffdc69
#define SUN 0x539dff
#define PINK 0x982aff
#define BLUE 0xf45c21
#define WHITE 0xfaffff
typedef struct {
  int x, y;
} Pt;
static inline Pt at(int x, int y) { return (Pt){x, y}; }
static inline Pt polar(Pt o, int a, int r) {
  return at(o.x + (C(a) * r >> 10), o.y + (S(a) * r >> 10));
}
static inline Pt rot(int x, int y, int a) {
  return at((x * C(a) - y * S(a)) >> 10, (x * S(a) + y * C(a)) >> 10);
}
static inline Pt mix(Pt a, Pt b, int w) {
  return at(a.x + ((b.x - a.x) * w >> 8), a.y + ((b.y - a.y) * w >> 8));
}
static inline u32 tint(u32 c, unsigned a) {
  return (((c & 0xff00ff) * a >> 8) & 0xff00ff) | (((c & 0xff00) * a >> 8) & 0xff00);
}
static inline u32 hash(u32 i) {
  i = (i ^ 0x51ab415d) * 0x4ab53715;
  i ^= i >> 13;
  return i * 0x9e3779b9;
}
static inline void pt(Pt a) { gp(xy(a.x, a.y)); }
static inline void line(Pt a, Pt b, u32 c) {
  ready();
  gp(0x40000000 | c);
  pt(a);
  pt(b);
}
static inline void beam(Pt a, Pt b, u32 c, u32 d) {
  ready();
  gp(0x52000000 | c);
  pt(a);
  gp(d);
  pt(b);
}
static inline void tri(Pt a, Pt b, Pt c, u32 i, u32 j, u32 k) {
  ready();
  gp(0x30000000 | i);
  pt(a);
  gp(j);
  pt(b);
  gp(k);
  pt(c);
}
static inline void quad(Pt a, Pt b, Pt c, Pt d, u32 i, u32 j, u32 k, u32 l) {
  ready();
  gp(0x38000000 | i);
  pt(a);
  gp(j);
  pt(b);
  gp(k);
  pt(c);
  gp(l);
  pt(d);
}
static void grad(int x, int y, int w, int h, u32 a, u32 b) {
  quad(at(x, y), at(x + w, y), at(x, y + h), at(x + w, y + h), a, a, b, b);
}
static void glow(Pt p, int r, u32 col) {
  Pt q = at(p.x + r, p.y);
  for (int i = 1; i <= 16; i++) {
    Pt n = polar(p, i * 64, r);
    tri(p, q, n, ADD | col, 0, 0);
    q = n;
  }
}
static void flare(Pt p, int r, u32 col) {
  glow(p, r, col);
  for (int s = -1; s < 2; s += 2) {
    beam(p, at(p.x + r * 3 * s, p.y), col, 0);
    beam(p, at(p.x, p.y + r * s / 2), col, 0);
  }
  rect(p.x - 1, p.y - 1, 3, 3, ADD | WHITE);
}
static void stars(int t, int n) {
  for (int i = 0; i < n; i++) {
    u32 v = hash(i);
    int x = (v + (t >> (3 + (i & 3)))) % 320 - 160, y = (v >> 13) % 160 - 80;
    int br = 24 + (v >> 26) + (S(i * 371 + t * 3) + 1024) / 20;
    rect(x, y, 1, 1, ADD | tint(i & 1 ? 0xffdda4 : 0xb5eaff, br));
    if ((v & 31) == 0)
      glow(at(x, y), 4, tint(ICE, br / 4));
  }
}
static void eclipse(Pt o, int r, int t) {
  glow(o, 4 * r, 0x0d2451);
  glow(o, 2 * r, 0x194eb0);
  for (int i = 0; i < 128; i++) {
    int a = 8 * i + t / 4, b = a + 8;
    int h = (S(a * 13 + t * 3) + C(a * 21 - t) + S(a * 5 + t)) >> 6;
    int z = r + 45 + h + (hash(i) >> 26);
    Pt p = polar(o, a, r), q = polar(o, b, r), tip = polar(o, a + h / 3, z);
    tri(p, q, tip, ADD | tint(SUN, 132 + h * 2), 0x071336, 0);
    beam(p, polar(o, a, z + 19), 0x143986, 0);
    quad(p, q, polar(o, a, r + 9), polar(o, b, r + 9), ADD | 0x8bcfff, 0x8bcfff, 0, 0);
  }
  Pt p = polar(o, 0, r);
  for (int i = 1; i <= 64; i++) {
    Pt q = polar(o, i * 16, r);
    tri(o, p, q, 0x070102, 0x100617, 0x100617);
    line(p, q, 0xccffff);
    p = q;
  }
  flare(polar(o, -t / 2 - 35, r), 14, 0x88ccff);
}
static void title(int y, int a, int t) {
  // Line letters with circular G and a narrow traveling specular.
  static const signed char pen[][4] = {
      {5, -7, -3, -7}, {-3, -7, -6, -4}, {-6, -4, -6, -2}, {-6, -2, -3, 0}, {-3, 0, 3, 0},
      {3, 0, 6, 2},    {6, 2, 6, 4},     {6, 4, 3, 7},     {3, 7, -6, 7},   {-6, -7, 0, 0},
      {6, -7, 0, 0},   {0, 0, 0, 7},     {-6, -7, 6, -7},  {6, -7, -6, 7},  {-6, 7, 6, 7}};
  for (int i = 0; i < 6; i++) {
    int x = 24 * i - 60;
    u32 c = tint(0xccedff, a) | ADD;
    glow(at(x, y), 20, tint(SUN, a / 6));
    if (i == 4) {
      Pt p = at(x + 7, y);
      for (int j = 1; j <= 12; j++) {
        Pt q = polar(at(x, y), 64 * j, 7);
        line(p, q, c);
        p = q;
      }
      line(at(x, y), at(x + 7, y), c);
    } else
      for (int k = !i ? 0 : i == 2 ? 12 : 9; k < (!i ? 9 : i == 2 ? 15 : 12); k++)
        line(at(x + pen[k][0], y + pen[k][1]), at(x + pen[k][2], y + pen[k][3]), c);
  }
  int x = t / 2 - 87;
  if (abs(x) < 68)
    flare(at(x, y), 6, tint(SUN, a / 2));
}
static void dawn(int t, int end) {
  int h = 18 + (S(t) >> 9);
  grad(-160, -80, 320, 100, 0x1d0a0f, 0x1b366f);
  stars(t, 150);
  int dy = end ? -50 + t / 13 : 18 - min(t, 675) * 58 / 675;
  int r = end ? 49 - t / 60 : 30 + t / 52;
  eclipse(at(0, dy), r, t);
  grad(-160, h, 320, 80, 0x212d62, 0x120819);
  if (end) {
    for (int i = 0; i < 130; i++) {
      int y = i / 2;
      u32 v = hash(i + t / 6);
      int x = (int)(v % 132) - 66 + (S(y * 42 + t * 4) >> 6);
      int w = 1 + (int)((v >> 11) % 22);
      int l = max(0, 220 - abs(x) * 3 - (int)(v >> 25));
      beam(at(x - w, h + y), at(x + w, h + y), tint(SUN, l), 0);
    }
    line(at(-160, h), at(160, h), 0x699ecb);
  } else {
    for (int k = 0; k < 4; k++) {
      Pt p = at(-165, h);
      u32 col = tint(0x503869, 195 - k * 51);
      for (int x = -160; x <= 164; x += 4) {
        int f = x + t * (k + 1) / 7;
        int height =
            abs(x) * (55 + (S(f * 5 + k * 172) >> 5) + (C(f * 13) >> 6) + (S(f * 41) >> 7)) / 160;
        Pt q = at(x, h + 11 + k * 11 - height);
        quad(p, q, at(p.x, 80), at(x, 80), col, col, 0x10050b, 0x10050b);
        line(p, q, tint(SUN, 85 - k * 20));
        p = q;
      }
    }
    for (int i = 0; i < 56; i++) {
      int w = 1 + ((i * i) >> 8), x = (S(4 * i + t * 2) * w >> 10);
      line(at(x - w, 20 + i), at(x + w, 20 + i), tint(SUN, 180 - i * 2));
    }
  }
  if (end && t > 360) {
    int b = min(255, (t - 360) * 255 / 396);
    ready();
    gp(0xe1000640);
    rect(-160, -80, 320, 160, ADD | rgb(b, b, b));
    ready();
    gp(0xe1000620);
  }
  int a = min(255, end ? (t - 393) * 2 : min(t - 196, 818 - t) * 2);
  if (a > 0)
    title(end ? -3 : 37, a, t - (end ? 465 : 292));
}
static void orrery(int t, int roll) {
  grad(-160, -80, 320, 160, 0x21100a, 0x080307);
  stars(t, 175);
  Pt o = at(S(t * 2) / 51, C(t) / 105);
  int size = 74 + t / 22 + max(0, t - 780) * max(0, t - 780) / 106;
  glow(o, 122, 0x542104);
  for (int half = 0; half < 2; half++) {
    if (half) {
      glow(o, 39, 0xb65221);
      glow(o, 19, 0xfba662);
      flare(at(o.x - 4, o.y - 4), 9, ICE);
    }
    for (int k = 0; k < 8; k++) {
      int rad = (30 + 9 * k) * size / 100, angle = roll + t / 3 + 134 * k + S(t + k * 73) / 9;
      int tilt = 120 + S(t + k * 237) / 7, v = C(tilt);
      int start = half * 512;
      Pt a = at(0, 0), b = a;
      for (int i = 0; i <= 24; i++) {
        int f = start + i * 512 / 24;
        int x = C(f) * rad >> 10, y = (S(f) * v >> 10) * rad >> 10;
        Pt point = rot(x, y, angle);
        Pt p = at(point.x + o.x, point.y + o.y);
        Pt q = mix(o, p, 256 + max(8, 1024 / rad));
        if (i) {
          u32 m = (k % 3) ? 0x72bcff : ICE;
          int l = abs(S(2 * f + t * 2 + k * 363));
          int shine = 60 + (l * l >> 13) + (l > 970 ? 52 : 0);
          quad(a, p, b, q, tint(m, shine), tint(m, shine), 0x1d1416, 0x130c12);
          line(b, q, tint(m, shine / 2));
          if ((i + k + t / 6) % 3)
            line(a, p, ADD | tint(m, shine / 2));
          if ((i + k * 7 + t / 3) % 6 == 0)
            line(p, q, 0xefffff);
          if (i == 6 && k % 3 == 0)
            flare(p, 6, m);
        }
        a = p;
        b = q;
      }
    }
  }
}
static void transit(int t, int roll, int hit) {
  int depth = t * 16 + (hit >> 2), a = roll + t / 2 + (S(t * 2) >> 4);
  Pt o = at(S(t * 2) / 45, C(t * 3) / 58);
  glow(o, 110, 0x9a3909);
  flare(o, 14, ICE);
  for (int i = 16; i >= 0; i--) {
    int k = i + (depth >> 8), z = 256 + i * 256 - (depth & 255);
    int r = min(270, (75600 + S(k * 114 + t) * 12) / z);
    int spin = a + k * 16;
    Pt c = at(o.x + (r * S(k * 51) >> 12), o.y + (r * C(k * 42) >> 12));
    u32 hue = k % 3 ? ICE : SUN;
    int br = 250 - i * 13;
    for (int j = 0; j < 6; j++) {
      int f = spin + j * 1024 / 6, g = spin + (j + 1) * 1024 / 6;
      Pt p = polar(c, f, r), q = polar(c, g, r), x = polar(c, f, r + r / 4),
         y = polar(c, g, r + r / 4);
      u32 u = tint(hue, br);
      quad(p, q, x, y, ADD | tint(u, 110), tint(u, 48), 0, 0);
      line(p, q, ADD | u);
      line(p, x, u);
      if (i < 8) {
        line(polar(c, f, r - 3), polar(c, g, r - 3), tint(u, 180));
        for (int l = 1; l < 8; l++)
          beam(mix(p, q, l * 32), mix(x, y, l * 32), l % 2 ? u : tint(u, 80), 0);
      }
      if (j == k % 6 && i < 6)
        flare(p, 6, u);
    }
  }
}
static void temple(int t, int roll, int hit) {
  int d = t * 3, a = roll + t / 2 + S(t * 3) / 20;
  Pt o = at(S(t * 2) / 35, C(t * 3) / 48);
  grad(-160, -80, 320, 160, 0x241808, 0x462516);
  glow(o, 70, 0xa48546);
  flare(o, 18, 0xf0ffff);
  for (int i = 5; i >= 0; i--) {
    int k = (d >> 8) + i;
    int r = (295 + hit / 5) >> (i / 2);
    r = r * 256 / (362 - ((d & 255) * 106 >> 8));
    if (i & 1)
      r = r * 181 / 256;
    int ang = a + k * 15;
    for (int j = 0; j < 4; j++) {
      int f = ang + 256 * j + 128;
      Pt p = polar(o, f, r), q = polar(o, f + 256, r);
      Pt b = mix(o, p, 180), e = mix(o, q, 180);
      u32 h = (j + k) % 3 ? 0xeead70 : 0x5ba9fc;
      int light = 110 + S(f + t * 2) / 9;
      quad(p, q, b, e, tint(h, light), tint(h, light / 2), 0x1e0a09, 0x240e09);
      line(p, q, ADD | h);
      int cells = i < 3 ? 9 : 5;
      for (int n = 0; n < cells; n++) {
        int u = n * 256 / cells, v = (n + 1) * 256 / cells;
        Pt l = mix(p, q, u + 3), m = mix(p, q, v - 3);
        Pt h1 = mix(b, e, u + 3), h2 = mix(b, e, v - 3);
        Pt p0 = mix(l, h1, 37), p1 = mix(m, h2, 37), p2 = mix(l, h1, 214), p3 = mix(m, h2, 214);
        quad(p0, p1, p2, p3, 0x09050a, 0x0b080f, 0x251712, 0x302113);
        line(p2, p3, tint(h, 176));
        if ((n + j + k) % 3 == 1) {
          line(p0, p2, h);
          line(mix(p0, p2, 160), mix(p1, p3, 160), ADD | tint(h, 130));
        }
      }
    }
  }
}
static void bloom(int t, int roll, int hit) {
  grad(-160, -80, 320, 160, 0x19061c, 0x15090e);
  stars(t, 94);
  Pt o = at(0, 0);
  glow(o, 110, 0x441047);
  for (int k = 0; k < 12; k++) {
    Pt last = o;
    int turn = t / 3 + roll + 14 * k + S(t + k * 29) / 14;
    for (int j = 0; j <= 64; j++) {
      int a = 16 * j, b = a + turn;
      int f = 5 * b + (S(2 * b + t) >> 3);
      int r = (58 + (C(f) >> 6) + (S(2 * f + t) >> 8)) * (24 + 8 * k + hit / 16) / 100 +
              (S(3 * b + t + k * 90) >> 8);
      Pt p = at((C(a) * r * 5) >> 12, (S(a) * r) >> 10);
      u32 h = k < 3 ? SUN : k < 8 ? PINK : 0xf48373;
      if (j) {
        int l = 143 + (S(f + t) >> 4);
        line(last, p, ADD | tint(h, l));
        quad(last, p, mix(o, last, 205), mix(o, p, 205), ADD | tint(h, l / 4), tint(h, l / 4), 0,
             0);
        if ((j + 5 * k) % 45 == 0)
          glow(p, 4, h);
      }
      last = p;
    }
  }
  flare(o, 12 + hit / 32, SUN);
}
static int smooth(int x, int n) {
  int u = min(256, max(0, x * 256 / n));
  return (u * u * (768 - 2 * u)) >> 16;
}
static void city(int t, int roll, int hit) {
  int a = roll + (S(t * 2) >> 5) + 2 * smooth(t - 309, 169) + 2 * smooth(t - 675, 197);
  int dx = S(t) / 46, dy = C(t * 2) / 104;
  Pt o = rot(dx, dy, a), sun = rot(dx, dy - 16, a);
  grad(-160, -80, 320, 160, 0x27071b, 0x20062a);
  stars(t, 85);
  glow(sun, 128, 0x351785);
  glow(sun, 62, 0x103ae2);
  for (int i = -32; i < 32; i++) {
    if (i > 0 && ((i + t / 7) % 6 < 2))
      continue;
    int w = 0;
    while ((w + 1) * (w + 1) + i * i <= 1024)
      w++;
    line(rot(dx - w, dy + i - 16, a), rot(dx + w, dy + i - 16, a), rgb(255, 154 - 3 * i, 48 + i));
  }
  quad(rot(-214, dy, a), rot(214, dy, a), rot(-214, 213, a), rot(214, 213, a), 0x520b52, 0x520b52,
       0x190814, 0x190814);
  for (int j = -7; j <= 7; j++) {
    beam(o, rot(dx + 55 * j, 185 + dy, a), 0x241755, 0xde443f);
  }
  int z = t * 11;
  for (int i = 18; i >= 0; i--) {
    int k = i + (z >> 8), d = 256 * i + 300 - (z & 255);
    int r = min(265, (41000 + hit * 7) / d), r2 = r * 160 / (160 + r);
    if (r > 216)
      continue;
    int y = dy + r / 2;
    line(rot(dx - r, y, a), rot(dx + r, y, a), tint(0xee5566, min(220, r * 3)));
    for (int side = -1; side <= 1; side += 2) {
      u32 seed = hash(k * 7 + side);
      int x = dx + side * r, xx = dx + side * r2;
      int h = min(310, r * (7 + (int)(seed % 22)) / 9);
      int width = r * (4 + ((seed >> 9) & 7)) / 8;
      u32 neon = (seed & 1) ? 0xf4cb44 : 0x912fff;
      Pt l = rot(x, y, a), m = rot(x, y - h, a), n = rot(x + side * width, y, a),
         b = rot(x + side * width, y - h, a);
      Pt u = rot(xx, dy + r2 / 2, a), v = rot(xx, dy + r2 / 2 - h * r2 / r, a);
      quad(l, m, u, v, 0x330d22, 0x2d0b1c, 0x63225d, 0x662457);
      quad(l, m, n, b, 0x140715, 0x310d21, 0x180719, 0x180518);
      line(l, m, neon);
      line(m, b, tint(neon, 156));
      line(m, v, tint(neon, 140));
      line(u, l, ADD | neon);
      if (r >= 26) {
        for (int f = 40; f < 250; f += 61) {
          Pt a0 = mix(l, n, f), b0 = mix(m, b, f);
          line(a0, b0, tint(neon, 41));
        }
      }
      int rows = 4 + (seed >> 28);
      for (int j = 1; j < rows; j++) {
        if ((seed >> (j % 16)) & 1) {
          int f = j * 256 / rows;
          Pt e = mix(l, m, f), g = mix(n, b, f);
          line(e, g, tint(neon, 80 + (j & 3) * 34));
          if (r > 22)
            for (int w = 0; w < 4; w++)
              if ((seed >> (w + j)) & 1)
                line(mix(e, g, 12 + w * 61), mix(e, g, 38 + w * 61), ADD | 0x80a1fb);
          line(mix(l, m, f), mix(u, v, f), tint(0x278eff, 190));
        }
      }
      if (r > 30 && i % 2)
        flare(m, 5, neon);
    }
  }
  flare(o, 10 + hit / 36, 0x5184ff);
}
// Rotate the twenty faces of a regular icosahedron. Each facet opens into
// a series of smaller triangular bevels. Far faces are backface culled.
static void crystal(int t, int hit) {
  grad(-160, -80, 320, 160, 0x160c03, 0x1b1104);
  stars(t, 180);
  Pt o = at(0, 0);
  int scale = 60 + S(t * 3) / 128 + hit / 26;
  glow(o, 145, 0x665302);
  for (int j = 0; j < 3; j++) {
    Pt last = o;
    for (int i = 0; i <= 64; i++) {
      int r = scale + 23 + j * 9;
      Pt q =
          rot(C(i * 16) * r / 750, S(i * 16) * (28 + S(t + j * 82) / 31) / 1024, t / 4 + j * 337);
      if (i)
        line(last, q, tint(0xa6ff60, 100));
      last = q;
    }
  }
  Pt p[12];
  int z[12];
  for (int i = 0; i < 12; i++) {
    int ring = i >= 5;
    int a = (i % 5) * 1024 / 5 + ring * 102 + t * 2;
    int x = i < 10 ? C(a) * 916 / 1024 : 0;
    int y = i < 10 ? S(a) * 916 / 1024 : 0;
    int depth = i < 10 ? (ring ? -458 : 458) : (i == 10 ? 1024 : -1024);
    Pt b = rot(x, depth, t * 2);
    Pt c = rot(y, b.y, t + 117);
    z[i] = c.y;
    p[i] = rot(b.x * scale / (1024 - c.y / 6), c.x * scale / (1024 - c.y / 6), t / 3);
  }
  for (int i = 0; i < 20; i++) {
    int j = i % 5, k = (j + 1) % 5;
    int u = i < 5 ? 10 : i < 10 ? k : i < 15 ? k : 11;
    int v = i < 5 ? j : i < 10 ? j : i < 15 ? j + 5 : k + 5;
    int w = i < 5 ? k : i < 10 ? j + 5 : i < 15 ? k + 5 : j + 5;
    Pt a = p[u], b = p[v], c = p[w];
    if ((b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x) <= 0)
      continue;
    Pt g = at((a.x + b.x + c.x) / 3, (a.y + b.y + c.y) / 3);
    u32 col = (i % 4 == 0) ? SUN : (i % 3) ? 0xbaff26 : ICE;
    int light = 115 + (z[u] + z[v] + z[w]) / 40 + (C(i * 131 + t * 4) >> 4);
    u32 shade = tint(col, max(15, light));
    tri(a, b, c, shade, tint(col, 34), 0x150506);
    for (int k = 0; k < 4; k++) {
      int f = 224 - k * 61;
      Pt s = mix(g, a, f), q = mix(g, b, f), r = mix(g, c, f);
      tri(s, q, r, tint(col, 40), 0x160e03, shade);
      line(s, q, k ? shade : col);
      line(q, r, ADD | tint(shade, 128));
      line(r, s, ADD | shade);
      if (k != 3) {
        int f2 = f - 21;
        tri(mix(g, a, f2), mix(g, b, f2), mix(g, c, f2), shade, tint(col, 26), 0x130c02);
      }
    }
    if (light > 198)
      flare(g, 11, col);
  }
  flare(polar(o, t * 2, scale + 4), 15, ICE);
}
