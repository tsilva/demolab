"""Two TIA voices. Harmony, phrase, drum entrances and ornaments from Astra's score.h."""
from math import log2
H=[(38,53,57,60,64),(34,53,57,62,65),(41,53,57,60,67),(36,52,55,60,62),(31,50,53,58,62),(33,52,55,57,61)]
FORM=[0,1,2,3,1,4,0,3,0,1,2,3,1,4,0,5,1,2,0,3,4,1,0,5,0,1,2,3,1,3,0,0]
ARP=[1,3,2,4,2,3,1,2,1,3,4,2,3,2,4,3]
PHRASE=[(81,79,77,76,74,72),(77,76,74,72,69,72),(81,84,86,84,81,79),(79,76,72,74,76,79)]
POS=[0,6,8,14,20,26]

def pitch(note,low=False):
    desired=440*2**((note-69)/12)
    # Each control code selects a different divider chain on the TIA.
    modes=[(1,2),(2,6),(3,31),(4,93)]
    def error(m,n):
        return abs(log2(31400/m[1]/n/desired))+(0 if low or m[0]<3 else .11)
    return min((error(m,n),m[0]*32+n-1) for m in modes for n in range(1,33))[1]

def music():
    lo=[];hi=[]
    for i in range(1024):
        k,z=divmod(i,4); part=k//32;j=i//32%4
        chord=H[FORM[i//32]]
        groove=48<=k<62 or 64<=k<126 or 160<=k<223
        fast=part in (2,3,6)
        a=(i if fast else i//2)%16
        b=pitch(chord[0]+(12 if z==3 and k%2 and groove else 0),True)
        top=chord[ARP[a]]+12+12*(a==6)
        if part in (0,4,7) and a%3:top=0
        if k<16:top=chord[1+k//2%4] if k>=4 else 0
        if part in (3,4,5,6,7):
            m=max(t for t,x in enumerate(POS) if x<=i%32)
            if i%32-POS[m]<3 or not z%2:
                key=PHRASE[j][m]
                if j==3 and part in (3,5) and key==72:key=73
                if j==3 and part==7:key=74 if m else 77
                top=key-12
        if z==0 and (groove or (part in (1,4) and k%2==0) or k%32==0):
            b=160 if k%2==0 else 192
        if z==2 and groove:b=224
        if part in (1,2,4,5) and k%32>=28 and (k%32>=30 or z%2):b=192
        lo.append(b if k<254 else 0)
        hi.append(pitch(top) if top and k<252 else 0)
    return bytes(lo+hi)
