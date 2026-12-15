#!/usr/bin/env python3
"""Embed shader.metal into shaders.inc, compressed as a C byte array."""
import re, sys, zlib

src = open("shader.metal").read()
if "--minify" in sys.argv:
    src = re.sub(r"//[^\n]*", "", src)
    src = re.sub(r"/\*.*?\*/", "", src, flags=re.S)
    src = "\n".join(l.strip() for l in src.splitlines() if l.strip()) + "\n"
raw = src.encode()
if "--plain" in sys.argv:
    esc = src.replace("\\", "\\\\").replace('"', '\\"').replace("\n", '\\n"\n"')
    open("shaders.inc", "w").write("static const char kShaderRaw[] =\n\"" + esc + "\";\n")
    print(f"embedded raw shader: {len(raw)} bytes")
else:
    comp = zlib.compress(raw, 9)
    with open("shaders.inc", "w") as f:
        f.write("static const unsigned int kShaderRawLen = %d, kShaderZL = %d;\n" % (len(raw), len(comp)))
        f.write("static const unsigned char kShaderZ[] = {\n")
        for i in range(0, len(comp), 24):
            f.write(",".join(str(b) for b in comp[i:i+24]) + ",\n")
        f.write("};\n")
    print(f"embedded zlib shader: {len(raw)} -> {len(comp)} bytes ({100.0*len(comp)/len(raw):.1f}%)")
