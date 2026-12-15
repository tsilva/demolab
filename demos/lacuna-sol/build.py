#!/usr/bin/env python3
"""Build the complete standalone arm64 demo with Apple's Command Line Tools."""
import pathlib, subprocess, zlib
here = pathlib.Path(__file__).resolve().parent
raw = (here / 'universe.metal').read_bytes()
packed = zlib.compress(raw, 9)
header = '#define SHADER_RAW_SIZE %d\nstatic const unsigned char shaderData[]={%s};\n' % (len(raw), ','.join(map(str, packed)))
(here / 'shader.h').write_text(header)
out = here / 'LACUNA'
subprocess.run(['xcrun', 'clang', '-arch', 'arm64', '-mmacosx-version-min=13.0', '-Oz', '-fobjc-arc', '-fno-unwind-tables', '-fno-asynchronous-unwind-tables', '-fvisibility=hidden', '-Wl,-dead_strip,-no_data_const,-no_function_starts', '-framework', 'Cocoa', '-framework', 'Metal', '-framework', 'QuartzCore', '-framework', 'AudioToolbox', '-lz', str(here / 'lacuna.m'), '-o', str(out)], check=True)
subprocess.run(['strip', '-x', str(out)], check=True)
subprocess.run(['codesign', '--force', '--sign', '-', str(out)], check=True)
size = out.stat().st_size
print(f'{out}: {size:,} bytes ({size/1024:.2f} KiB)')
if size > 64000:
    raise SystemExit('SIZE LIMIT EXCEEDED: executable must be <= 64,000 bytes')
