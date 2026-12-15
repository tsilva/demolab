#!/usr/bin/env python3
"""Build the self-contained arm64 intro using only Apple's SDK and Python stdlib."""
import pathlib
import subprocess
import zlib

here = pathlib.Path(__file__).resolve().parent
root = here
scratch = root
scratch.mkdir(exist_ok=True)
source = (here / "scene.metal").read_bytes()
packed = zlib.compress(source, 9)
(scratch / "shader.h").write_text(
    f"#define SHADER_SIZE {len(source)}\nstatic const unsigned char shader[]={{"
    + ",".join(map(str, packed)) + "};\n"
)
binary = root / "Ribeira64"
subprocess.run([
    "xcrun", "clang", "-arch", "arm64", "-mmacosx-version-min=13.0", "-Os",
    "-fno-objc-arc", "-fno-unwind-tables", "-fno-asynchronous-unwind-tables",
    "-I", str(scratch), str(here / "main.m"), "-o", str(binary),
    "-framework", "Cocoa", "-framework", "Metal", "-framework", "MetalKit",
    "-framework", "QuartzCore", "-framework", "CoreText", "-framework", "AudioToolbox",
    "-lz", "-Wl,-dead_strip", "-Wl,-no_data_const", "-Wl,-x",
], check=True)
subprocess.run(["strip", "-x", str(binary)], check=True)
subprocess.run(["codesign", "--force", "--sign", "-", str(binary)], check=True)
size = binary.stat().st_size
print(f"Ribeira64: {size:,} bytes / 65,536 bytes; shader {len(source):,} -> {len(packed):,} bytes")
if size > 65536:
    raise SystemExit("64 KiB limit exceeded")
