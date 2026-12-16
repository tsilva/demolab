"""Optional Apple silicon step to regenerate the two packed art banks."""
import subprocess, sys, tempfile, zlib
from pathlib import Path
from shutil import copyfile

def render(source):
    here=Path(__file__).resolve().parent
    with tempfile.TemporaryDirectory() as work:
        root=Path(work)
        for name in ('main.m','score.h'):
            copyfile(source/name,root/name)
        # Render the two eclipses without lettering. The port draws its own title.
        metal=(source/'world.metal').read_bytes()
        title=b'if(part==0||part==7){'
        assert metal.count(title)==1, 'Expected the original Syzygy Metal source'
        data=zlib.compress(metal.replace(title,b'if(false){'),9)
        (root/'blob.h').write_text('static const unsigned char code[]={'+','.join(map(str,data))+'};')
        cmd=('xcrun clang -arch arm64 -mcpu=apple-m1 -mmacosx-version-min=13.0 -Oz '
             '-fno-unwind-tables -fno-asynchronous-unwind-tables -ffast-math -fno-objc-arc '
             '-Wl,-no_data_const,-dead_strip,-x -framework Cocoa -framework Metal '
             '-framework QuartzCore -framework AudioToolbox -lz main.m -o ref -DTEST')
        subprocess.run(cmd.split(),cwd=root,check=True)
        for name,beats in [('clean.raw','16 162 198 235'),('rings.raw','38 146')]:
            with (root/name).open('wb') as f:
                subprocess.run(['./ref','1024',*beats.split()],cwd=root,stdout=f,check=True)
        subprocess.run([sys.executable,here/'art.py'],cwd=root,check=True)
        for name in ('art.bin','ground.bin'):
            copyfile(root/name,here/name)

if __name__=='__main__':render(Path(sys.argv[1]).resolve())
