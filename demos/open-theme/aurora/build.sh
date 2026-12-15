#!/bin/sh
set -eu
clang -arch arm64 -O2 -Wl,-dead_strip aurora.s -o aurora
