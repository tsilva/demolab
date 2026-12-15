#pragma once
#include <stdint.h>
#define SCORE_RATE 48000
#define DURATION (144.0*60.0/116.0)
void score_prepare(void);
void score_render(float *left,float *right,unsigned count);
void master_bus(float *left,float *right,unsigned count);
