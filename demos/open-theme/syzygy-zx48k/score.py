"""Arrange score.h into 1024 sixteenths for three software oscillators."""
from math import sin, pi
from struct import pack

H = [(38,53,57,60,64), (34,53,57,62,65), (41,53,57,60,67),
     (36,52,55,60,62), (31,50,53,58,62), (33,52,55,57,61)]
FORM = [0,1,2,3,1,4,0,3,0,1,2,3,1,4,0,5,1,2,0,3,4,1,0,5,0,1,2,3,1,3,0,0]
ARP = [1,3,2,4,2,3,1,2,1,3,4,2,3,2,4,3]
MELODY = [(81,79,77,76,74,72),(77,76,74,72,69,72),
          (81,84,86,84,81,79),(79,76,72,74,76,79)]
POS = [0,6,8,14,20,26]

def track():
    out = bytearray()
    for row in range(1024):
        k, z = divmod(row,4)
        part, b = divmod(k,32)
        j = b//8
        chord = H[FORM[row//32]]
        drums = 48<=k<62 or 64<=k<126 or 160<=k<223
        index = (row if part in (2,3,6) else row//2)%16
        arp = chord[ARP[index]] + 12 + 12*(index==6)
        if part in (0,4,7) and index%3: arp = 0
        if k<16 or k>=248: arp = 0
        bass = chord[0] + (12 if drums and k%2 and z==3 else 0)
        lead = chord[1+(k//2)%4]
        if part in (3,4,5,6,7):
            m = max(i for i,t in enumerate(POS) if row%32 >= t)
            lead = MELODY[j][m]
            if j==3 and part in (3,5) and lead==72: lead=73
            if j==3 and part==7: lead = (77,74,74,74,74,74)[m]
            lead -= 12
            if part in (4,7) and row%32-POS[m]>3: lead=0
        if k<8: lead = 0
        if k>=252: lead = 0
        if k>=254: bass = 0
        # The high bits trigger a downward kick sweep or a noise burst.
        if z==0 and (drums or (part in (1,4) and k%2==0) or b==0): bass |= 128
        if drums and k%2 and z==0 or part in (1,2,4,5) and b>=28:
            arp |= 128
        if drums and z==2: lead |= 128
        out.extend((arp,bass,lead))
    return out

def pitches(period):
    def delta(m):
        return 0 if not m else round(65536*period*440*2**((m-69)/12)/3500000)
    return b''.join(pack('<H',delta(m)) for m in range(96))
