#include <dlfcn.h>
#include <limits.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
typedef struct {
  const char *key, *value;
} Var;
static int frame, fmt, exit_frame = -1;
static char dir[PATH_MAX];
static Var prefs[] = {{"puae_model", "A1200OG"},
                      {"puae_kickstart", "aros"},
                      {"puae_cpu_compatibility", "exact"},
                      {"puae_statusbar", "disabled"},
                      {"puae_statusbar_startup", "disabled"},
                      {"puae_gfx_colors", "24bit"},
                      {"puae_video_standard", "PAL"},
                      {"puae_video_resolution", "lores"},
                      {"puae_video_vresolution", "single"},
                      {"puae_floppy_sound", "0"},
                      {"puae_use_boot_hd", "disabled"},
                      {NULL, NULL}};
static void logger(int level, const char *s, ...) {
  va_list ap;
  va_start(ap, s);
  vfprintf(stderr, s, ap);
  va_end(ap);
}
static bool env(unsigned cmd, void *arg) {
  switch (cmd) {
  case 3:
    *(bool *)arg = false;
    return true;
  case 8:
    return true;
  case 9:
  case 30:
  case 31:
    *(const char **)arg = dir;
    return true;
  case 10:
    fmt = *(int *)arg;
    fprintf(stderr, "pixel fmt %d\n", fmt);
    return true;
  case 15: {
    Var *v = arg;
    for (Var *p = prefs; p->key; p++)
      if (!strcmp(p->key, v->key)) {
        v->value = p->value;
        return true;
      }
    v->value = NULL;
    return false;
  }
  case 16:
    for (Var *p = arg; p->key; p++)
      fprintf(stderr, "%s %s\n", p->key, p->value);
    return true;
  case 17:
    *(bool *)arg = false;
    return true;
  case 27:
    *(void **)arg = logger;
    return true;
  case 37:
    *(unsigned *)arg = 0;
    return true;
  case 52:
    *(unsigned *)arg = 0;
    return true;
  default:
    return false;
  }
}
static void poll(void) {}
static int16_t input(unsigned p, unsigned dev, unsigned idx, unsigned id) {
  return (dev == 2 && id == 2 && exit_frame > 0 && frame >= exit_frame &&
          frame < exit_frame + 1);
}
static FILE *audio, *video;
static size_t batch(const int16_t *d, size_t n) {
  if (audio)
    fwrite(d, 4, n, audio);
  return n;
}
static void sample(int16_t l, int16_t r) {
  int16_t pair[] = {l, r};
  batch(pair, 1);
}
static int interval = 100;
static void capture(const void *data, unsigned w, unsigned h, size_t pitch) {
  if (!data)
    return;
  if (w > 2048)
    abort();
  static unsigned oldw, oldh;
  if (w != oldw || h != oldh) {
    fprintf(stderr, "frame %d %u x %u fmt %d\n", frame, w, h, fmt);
    oldw = w;
    oldh = h;
  }
  if (frame % interval && !video)
    return;
  FILE *f = NULL;
  if (frame % interval == 0) {
    char name[80];
    snprintf(name, 80, "test/f%05d.ppm", frame);
    f = fopen(name, "wb");
    fprintf(f, "P6\n%d %d\n255\n", w, h);
  }
  unsigned char row[3 * 2048];
  for (unsigned y = 0; y < h; y++) {
    const uint8_t *p = (const uint8_t *)data + y * pitch;
    for (unsigned x = 0; x < w; x++) {
      if (fmt == 1) {
        row[3 * x] = p[x * 4 + 2];
        row[3 * x + 1] = p[x * 4 + 1];
        row[3 * x + 2] = p[x * 4];
      } else {
        uint16_t c = ((const uint16_t *)p)[x];
        row[3 * x] = (c >> 8) & 248;
        row[3 * x + 1] = (c >> 3) & 252;
        row[3 * x + 2] = (c << 3) & 248;
      }
    }
    if (f)
      fwrite(row, 3, w, f);
    if (video)
      fwrite(row, 3, w, video);
  }
  if (f)
    fclose(f);
}
typedef struct {
  const char *path;
  const void *data;
  size_t size;
  const char *meta;
} Game;
typedef struct {
  unsigned w, h, mw, mh;
  float ratio;
  double fps, sample_rate;
} Info;
static unsigned be32(const unsigned char *p) {
  return ((unsigned)p[0] << 24) | ((unsigned)p[1] << 16) | (p[2] << 8) | p[3];
}

int main(int argc, char **argv) {
  if (argc < 4)
    return 1;
  void *core = dlopen(argv[1], RTLD_NOW);
  if (!core) {
    puts(dlerror());
    return 2;
  }
#define call(fn, type) ((type)dlsym(core, "retro_" #fn))
#define set(fn, cb) call(set_##fn, void (*)(void *))(cb)
  getcwd(dir, sizeof dir);
  strcat(dir, "/test");
  char path[PATH_MAX];
  if (!realpath(argv[2], path))
    return 3;
  Game game = {path, NULL, 0, NULL};
  if (argc > 4)
    interval = atoi(argv[4]);
  if (argc > 5)
    exit_frame = atoi(argv[5]);
  set(environment, env);
  set(video_refresh, capture);
  set(audio_sample, sample);
  set(audio_sample_batch, batch);
  set(input_poll, poll);
  set(input_state, input);
  call(init, void (*)(void))();
  if (!call(load_game, bool (*)(Game *))(&game))
    return 4;
  Info av;
  call(get_system_av_info, void (*)(Info *))(&av);
  fprintf(stderr, "AV %f %f\n", av.fps, av.sample_rate);
  audio = fopen("test/audio.s16", "wb");
  if (getenv("VIDEO")) {
    video = fopen(getenv("VIDEO"), "wb");
    if (!video)
      return 7;
  }
  unsigned char *ram = call(get_memory_data, void *(*)(unsigned))(2);
  size_t n = call(get_memory_size, size_t (*)(unsigned))(2);
  fprintf(stderr, "RAM size %zu\n", n);
  FILE *pcm = NULL;
  if (getenv("FAST_PCM")) {
    pcm = fopen("test/paula.raw", "wb");
    if (!pcm)
      return 8;
  }
  int offset = -1;
  FILE *trace = fopen("test/trace", "w");
  for (frame = 0; frame < atoi(argv[3]); frame++) {
    call(run, void (*)(void))();
    if (offset >= 0 && memcmp(ram + offset - 8, "RIFT2026", 8))
      offset = -1;
    if (offset < 0 && frame >= 220 && frame % 5 == 0 && ram)
      for (int j = 0; j + 24 <= n; j += 2) {
        if (ram[j] == 82 && !memcmp(ram + j, "RIFT2026", 8)) {
          offset = j + 8;
        }
      }
    if (offset >= 0) {
      unsigned char *v = ram + offset;
      // Each frame, inspect upcoming Chip RAM samples ahead of Paula DMA.
      // Checking just the final buffer would miss transient underruns.
      unsigned tick = v[0] * 256 + v[1];
      if (pcm && tick < 2100) {
        size_t front = be32(v + 8), back = be32(v + 12);
        size_t base = (front < back ? front : back) + 204800;
        if (base + 336128 > n)
          return 9;
        // PAL consumes just under 160 bytes per tick at period 444.
        fwrite(ram + base + tick * 160, 1, tick == 2099 ? 288 : 160, pcm);
      }
      fprintf(trace, "%d %d %d %ld\n", frame, v[0] * 256 + v[1],
              v[2] * 256 + v[3], ftell(audio) / 4);
    }
  }
  if (pcm)
    fclose(pcm);
  fclose(trace);
  call(unload_game, void (*)(void))();
  call(deinit, void (*)(void))();
  fclose(audio);
  return 0;
}
