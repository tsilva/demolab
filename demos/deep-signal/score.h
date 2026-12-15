#pragma once
#include <stdint.h>

enum { RATE = 48000, DELAY = 16875 };
typedef struct {
    uint64_t frame;
    uint32_t noise;
    unsigned tap;
    float low, hiss, bass;
    float delay[DELAY][2];
} Score;

void renderScore(Score *score, float *out, unsigned count, int muted);
