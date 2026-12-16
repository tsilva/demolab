#!/bin/sh
set -eu
python3 capture.py
ffmpeg -v error -y -i sheet.ppm -vf scale=2080:528:flags=neighbor Syzygy.png
python3 capture.py video | ffmpeg -v error -y -f rawvideo -video_size 256x192 -pixel_format rgb24 \
  -framerate 3500000/69888 -i pipe:0 -i beeper.wav \
  -vf 'crop=256:128:0:32,scale=1024:512:flags=neighbor' \
  -af 'highpass=f=75,lowpass=f=3650,lowpass=f=4400,volume=0.4' \
  -c:v libx264 -preset veryfast -crf 15 -pix_fmt yuv420p -threads 3 \
  -c:a aac -b:a 144k -movflags +faststart -video_track_timescale 3500000 Syzygy.mp4
