"""Assemble the score driver once and mirror its switching code into every F4 bank."""
from pathlib import Path
import os,subprocess
from art import bank
from score import music
subprocess.run([os.environ.get('DASM','dasm'),'kernel.asm','-f3','-ocode','-lcode.lst','-scode.sym'],check=True)
code=Path('code').read_bytes()
assert len(code)==2048
rom=b''.join(bank(i)+code[-512:] for i in range(7))+music()+code
assert len(rom)==32768
Path('Syzygy.bin').write_bytes(rom)
