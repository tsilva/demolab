from pathlib import Path
import struct
h=bytearray(2048)
h[:8]=b'PS-X EXE'
b=Path('payload.bin').read_bytes()
b+=bytes(-len(b)%2048)
struct.pack_into('<IIII',h,16,0x80010000,0,0x80010000,len(b))
struct.pack_into('<I',h,48,0x801fff00)
msg=b'Sony Computer Entertainment Inc. for North America area'
h[76:76+len(msg)]=msg
Path('Syzygy.exe').write_bytes(h+b)
print('PS-X EXE:',len(h+b),'bytes')

# Build a minimal ISO 9660 volume and wrap each logical block in a raw
# XA Mode 2 Form 1 sector. No retail license sectors or BIOS included.
def both(x,size=4):
    return x.to_bytes(size,'little')+x.to_bytes(size,'big')
def entry(name,lba,length,directory=0):
    data=both(lba)+both(length)+bytes([126,12,16,0,0,0,0,2*directory,0,0])+both(1,2)+bytes([len(name)])+name
    data+=bytes(len(data)%2)
    return bytes([len(data)+2,0])+data
cnf=b'BOOT = cdrom:\\SYZYGY.EXE;1\r\nTCB = 4\r\nEVENT = 10\r\nSTACK = 801FFF00\r\n'
exe=h+b
root=entry(b'\x00',20,2048,1)
content=root+entry(b'\x01',20,2048,1)+entry(b'SYSTEM.CNF;1',21,len(cnf))+entry(b'SYZYGY.EXE;1',22,len(exe))
sectors=300
p=bytearray(2048)
p[:8]=b'\1CD001\1\0'
p[8:40]=b'PLAYSTATION'.ljust(32)
p[40:72]=b'SYZYGY'.ljust(32)
p[80:88]=both(sectors)
p[120:132]=both(1,2)*2+both(2048,2)
p[132:140]=both(10)
p[140:144]=struct.pack('<I',18)
p[148:152]=struct.pack('>I',19)
p[156:190]=root
p[190:813]=b' '*623
p[574:585]=b'PLAYSTATION'
p[813:881]=(b'2026121600000000\0')*2+(b'0'*16+b'\0')*2
p[881]=1
p[1024:1032]=b'CD-XA001'
blocks=[b'']*sectors
blocks[16:22]=[p,b'\xffCD001\1',struct.pack('<BBIHBB',1,0,20,1,0,0),struct.pack('>BBIHBB',1,0,20,1,0,0),content,cnf]
for i in range(len(exe)//2048):blocks[22+i]=exe[i*2048:(i+1)*2048]
forward=[];inverse=[0]*256;crc=[]
for i in range(256):
    x=i*2^(0x11d if i>=128 else 0)
    forward.append(x);inverse[x^i]=i
    v=i
    for _ in range(8):v=(v>>1)^(0xd8018001 if v&1 else 0)
    crc.append(v)
def parity(data,m,n,stride,step):
    out=bytearray(2*m)
    for i in range(m):
        idx=(i//2)*stride+i%2
        a=b=0
        for _ in range(n):
            x=data[idx];idx=(idx+step)%(m*n)
            a=forward[a^x];b^=x
        a=inverse[forward[a]^b]
        out[i]=a;out[i+m]=a^b
    return out
def bcd(x):return x//10*16+x%10
with open('Syzygy.bin','wb') as disc:
    for lba,block in enumerate(blocks):
        frame=lba+150
        header=b'\0'+b'\xff'*10+b'\0'+bytes([bcd(frame//4500),bcd(frame//75%60),bcd(frame%75),2])
        data=bytes([0,0,8,0])*2+block.ljust(2048,b'\0')
        check=0
        for v in data:check=crc[(check^v)&255]^(check>>8)
        data+=struct.pack('<I',check)
        data+=parity(bytes(4)+data,86,24,2,86)
        data+=parity(bytes(4)+data,52,43,86,88)
        assert len(data)==2336
        disc.write(header+data)
Path('Syzygy.cue').write_text('FILE "Syzygy.bin" BINARY\n  TRACK 01 MODE2/2352\n    INDEX 01 00:00:00\n')
