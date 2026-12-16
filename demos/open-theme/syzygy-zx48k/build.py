"""Generate and cross-assemble Syzygy for an unexpanded Sinclair Spectrum 48K."""
import os,subprocess,sys,struct
from math import sin,cos,pi
from pathlib import Path
from score import track,pitches
from letter import logo

def word(i): return struct.pack('<H',i)
def block(flag,data):
    r=bytearray([flag])+data
    c=0
    for v in r: c ^= v
    return word(len(r)+1)+r+bytes([c])
def tape_file(kind,name,addr,data):
    header=bytes([kind])+name.encode().ljust(10)+word(len(data))+word(addr)+word(32768 if kind else len(data))
    return block(0,header)+block(255,data)
def n(x):
    return str(x).encode()+b'\x0e\0\0'+word(x)+b'\0'
def generate():
    data=Path('art.bin').read_bytes()+track()
    assert len(data)==0xcd00-0x6000
    for amp in (62,36,22):
        data+=bytes(round(amp*sin(i*pi/128))%256 for i in range(256))
    data+=bytes(2048)
    data+=bytes(i//8 for i in range(256))+bytes(192>>(i%8) for i in range(256))
    def row(y): return 0x4000+((y&192)<<5)+((y&7)<<8)+((y&56)<<2)
    data+=bytes(row(i+32)&255 if i<128 else 0 for i in range(256))
    data+=bytes(row(i+32)>>8 if i<128 else 0xfc for i in range(256))
    assert len(data)==0xdc00-0x6000
    Path('tables.bin').write_bytes(data)
    Path('reverse.bin').write_bytes(b''.join(data[i:i+32] for i in range(0x4be0,0x49ff,-32)))
    sine=lambda f: bytes(round(f(i*pi/128))%256 for i in range(256))
    wave=sine(lambda a:3*sin(a))+sine(lambda a:2.4*sin(a)+1.4*cos(3*a))+sine(lambda a:4*sin(a)+1.7*sin(2*a))
    Path('waves.bin').write_bytes(wave)
    Path('type.bin').write_bytes(logo())
    Path('eight.inc').write_text(' ldi\n'*8)
    Path('notes.bin').write_bytes(pitches(546))
    Path('load.inc').write_text(''.join(
        ' ldi\n'*8+' ld a,128\n ld (iy+'+str(4*i+1)+'),a\n ld (iy+'+str(4*i+3)+'),a\n defs 5,0\n call tone\n'
        for i in range(4)))
    Path('tile.inc').write_text(' ld a,(hl)\n ld (de),a\n inc h\n inc d\n'*8)
    Path('colors.inc').write_text(''.join(
        f' ld a,(de)\n inc de\nphase{i}:\n add a,0\n ld l,a\n ld a,(hl)\n ld (bc),a\n inc bc\n'
        for i in range(4)))
def main():
    generate()
    with open('symbols.txt','w') as f:
        subprocess.run([os.environ.get('Z80ASM','z80asm'),'-L','-o','show.bin','show.asm'],check=True,stderr=f)
    code=Path('show.bin').read_bytes()
    assert len(code)<=0xfe00-0x6000
    # BORDER 0: PAPER 0: INK 7: CLEAR 24575: CLS: LOAD "" CODE: RANDOMIZE USR 56320
    b=b'\xe7'+n(0)+b':\xda'+n(0)+b':\xd9'+n(7)+b':\xfd'+n(24575)+b':\xfb:\xef""\xaf:\xf9\xc0'+n(0xdc00)+b'\r'
    basic=b'\0\x0a'+word(len(b))+b
    tap=tape_file(0,'SYZYGY',10,basic)+tape_file(3,'ECLIPSE',24576,code)
    Path('Syzygy.tap').write_bytes(tap)
    print(len(code),'bytes at 6000h,',len(tap),'bytes on tape')
if __name__=='__main__':main()
