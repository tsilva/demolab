static void render(int tick) {
  int t = tick % 900, p = tick / 900, roll = 0, hit = 255 - ((tick * 256 * 256 / 7200) & 255);
  hit = hit * hit >> 8;
  if (p == 6 && t >= 450 && t < 675) {
    static const int seq[] = {2, 3, 1, 5, 2, 4, 3, 1};
    int cut = (t - 450) * 8 / 225;
    p = seq[cut];
    roll = cut * 64;
    t = cut * 84 + ((t - 450) * 8 % 225) * 3 / 16;
  }
  switch (p) {
  case 1:
    orrery(t, roll);
    break;
  case 2:
    transit(t, roll, hit);
    break;
  case 3:
    temple(t, roll, hit);
    break;
  case 4:
    bloom(t, roll, hit);
    break;
  case 5:
    city(t, roll, hit);
    break;
  case 6:
    crystal(t, hit);
    break;
  default:
    dawn(t, p == 7);
  }
  int edge = tick % 900;
  if (tick > 900 - 10 && (edge < 20 || edge > 890)) {
    int br = edge < 20 ? 120 - edge * 6 : (edge - 890) * 9;
    rect(-160, -80, 320, 160, ADD | tint(0x9fc3ff, br));
  }
  if (tick < 140 || tick > 7030) {
    int l = max(0, 255 - min(tick, 7199 - tick) * 2);
    ready();
    gp(0xe1000640);
    rect(-160, -80, 320, 160, ADD | rgb(l, l, l));
  }
}
