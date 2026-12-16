"""Generate a portable static gallery and a standalone source archive per demo."""
import argparse
from collections import Counter
from html import escape
from datetime import date
from hashlib import sha256
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import math
from pathlib import Path
import plistlib
import re
import shutil
from struct import unpack_from
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parent
OUT = ROOT / 'dist'


THEME_FOLDERS = {'Open theme': 'open-theme', 'Porto': 'gunas-da-ribeira'}


# Models.dev release_date for the exact OpenAI and OpenRouter model IDs.
MODEL_RELEASES = {
    'gpt-6-astra': '2026-09-04',
    'gpt-6-sol': '2026-09-22',
    'gpt-6.1-sol': '2026-09-29',
    'gpt-6.1-terra': '2026-10-26',
    'gpt-6.2-sol': '2026-11-17',
    'gpt-6.2-astra': '2026-11-17',
    'gpt-6.3-astra': '2026-12-11',
    'deepseek/deepseek-v4.1-flash-1214': '2026-12-14',
}


def macos_app_binary(archive, name):
    contents = f'{name}.app/Contents'
    plist = plistlib.loads(archive.read(f'{contents}/Info.plist'))
    assert plist['CFBundlePackageType'] == 'APPL' and plist['CFBundleExecutable'] == name
    member = archive.getinfo(f'{contents}/MacOS/{name}')
    assert member.external_attr >> 16 & 0o111, f'{name} must be executable'
    binary = archive.read(member)
    magic, cpu, _, file_type = unpack_from('<4I', binary)
    assert (magic, cpu, file_type) == (0xFEEDFACF, 0x0100000C, 2), 'Expected an arm64 Mach-O executable'
    return binary


def validate(d):
    assert re.fullmatch('[a-z0-9-]+', d['id'])
    assert re.fullmatch('[0-9a-f]{64}', d['sha256'])
    assert 0 < d['bytes'] <= 65536
    assert d['youtubeId'] is None or re.fullmatch('[A-Za-z0-9_-]{11}', d['youtubeId'])
    assert d['harness'].strip() and re.fullmatch(r'[0-9]+(?:\.[0-9]+)+', d['harnessVersion'])
    assert d['calls'] and d['duration'] > 0
    prev = 0
    for t, fresh, cached, output, reasoning, cost in d['calls']:
        assert prev <= t <= d['seconds']
        assert all(type(n) is int and n >= 0 for n in (fresh, cached, output, reasoning))
        assert reasoning <= output and math.isfinite(cost) and cost >= 0
        if d['rates']:
            rates = d['rates']
            estimate = (fresh*rates['uncached_input'] + cached*rates['cached_input'] + output*rates['output'])/1e6
            assert math.isclose(estimate, cost, abs_tol=1e-10)
        prev = t
    for t, action in d['actions']:
        assert 0 <= t <= d['seconds'] and action in {'Read','Edit','Shell','Tools','Build','Test / capture','Review frames'}
    if 'tapeSha256' in d:
        tape = ROOT/'site'/'downloads'/f"{d['id']}.tap"
        assert sha256(tape.read_bytes()).hexdigest() == d['tapeSha256']
    download = d.get('download')
    assert download or 'portOf' not in d, f"Missing playable download for {d['id']}"
    if download:
        ext = download['extension']
        assert (ext, download['format']) in {
            ('adf', 'ADF'), ('app.zip', 'macOS App'), ('bin', 'ROM'), ('chd', 'CHD'), ('com', 'COM'),
            ('gb', 'GB ROM'), ('nes', 'NES'), ('tap', 'TAP'), ('vec', 'VEC'), ('z80', 'Z80'), ('zip', 'ZIP'),
        }
        path = ROOT/'site'/'downloads'/f"{d['id']}.{ext}"
        file = path.read_bytes()
        assert sha256(file).hexdigest() == download['sha256'], f"Download checksum mismatch for {path.name}"
        # Disk and tape hashes cover their full containers. The executable
        # measures the program inside, so it has its own size and hash.
        binary = None
        binary_record = d
        if ext in {'zip', 'app.zip'}:
            with ZipFile(path) as archive:
                assert archive.testzip() is None
                if ext == 'app.zip':
                    assert d['platform'] == 'Mac'
                    binary = macos_app_binary(archive, d['binary'])
                    binary_record = download['executable']
                else:
                    binary = archive.read(d['binary'])
        elif ext == 'adf':
            assert len(file) == 901120 and file.startswith(b'DOS\0')
        elif ext == 'chd':
            assert file.startswith(b'MComprHD')
        elif ext not in {'tap', 'z80'}:
            binary = file
        if binary is not None:
            assert len(binary) == binary_record['bytes'] and sha256(binary).hexdigest() == binary_record['sha256']
    for n in range(3):
        assert (ROOT/'site'/'stills'/f"{d['id']}-{n}.jpg").is_file()


HOST = 'https://demolab.tsilva.eu'


def segment(text):
    value = re.sub('[^a-z0-9]+', '-', text.lower()).strip('-')
    assert value
    return value


def assign_routes(records):
    by_id = {d['id']: d for d in records}
    for d in records:
        original = by_id[d.get('portOf', d['id'])]
        assert 'portOf' not in original and original['group'] == d['group']
        platform = 'Apple Silicon' if d['platform'] == 'Mac' else d['platform']
        d['path'] = '/' + segment(original['title']) + '/' + segment(platform)
    counts = Counter(d['path'] for d in records)
    for d in records:
        if counts[d['path']] > 1:
            d['path'] += '/' + segment(d['model'])
    assert len({d['path'] for d in records}) == len(records), 'Duplicate demo URL'


def write_pages(html, records):
    # Each public route has a static entry page. Keep relative files on the
    # gallery so dist/index.html also works without a web server.
    template = re.sub(r'(src|href)="(?!https://|#)', r'\1="/', html)
    template = template.replace('href="#gallery"', 'href="/#gallery"')
    urls = [HOST + '/']
    for d in records:
        url = HOST + d['path']
        urls.append(url)
        title = ' · '.join([d['title'], 'Apple Silicon' if d['platform']=='Mac' else d['platform'], d['model'], 'DemoLab'])
        page = template.replace('<body>', f'<body data-run="{d["id"]}">')
        page = page.replace('<title>DemoLab · 64K experiments</title>', f'<title>{escape(title)}</title>')
        page = page.replace(f'href="{HOST}/"', f'href="{url}"')
        target = OUT / (d['path'].lstrip('/') + '.html')
        target.parent.mkdir(exist_ok=True, parents=True)
        target.write_text(page)
    sitemap = OUT / 'sitemap.xml'
    entries = ''.join(f'  <url><loc>{url}</loc></url>\n' for url in sorted(urls[1:]))
    sitemap.write_text(sitemap.read_text().replace('</urlset>', entries + '</urlset>'))


class PreviewHandler(SimpleHTTPRequestHandler):
    def translate_path(self, path):
        target = Path(super().translate_path(path))
        clean = Path(str(target) + '.html')
        return str(clean if not target.exists() and clean.is_file() else target)


def build():
    if not __debug__:
        raise RuntimeError('Run without Python optimization to keep data checks enabled.')
    records = []
    for path in sorted((ROOT/'data').glob('*.json')):
        d = json.loads(path.read_text())
        assert path.stem == d['id']
        d['released'] = MODEL_RELEASES[d['modelId']]
        assert date.fromisoformat(d['released']) <= date.fromisoformat(d['date'])
        validate(d)
        d['sourcePath'] = f"demos/{THEME_FOLDERS[d['group']]}/{d['id']}"
        records.append(d)
    assign_routes(records)
    themes = {p for p in (ROOT/'demos').iterdir() if p.is_dir()}
    assert themes == {ROOT/'demos'/name for name in THEME_FOLDERS.values()}
    sources = {p for theme in themes for p in theme.iterdir() if p.is_dir()}
    assert sources and sources == {ROOT/d['sourcePath'] for d in records}
    assert not any(p.is_symlink() for p in themes | sources)
    videos = [x['youtubeId'] for x in records if x['youtubeId']]
    assert len(videos) == len(set(videos))
    if OUT.is_symlink():
        raise ValueError('Refusing to build through a symlink')
    if OUT.exists():
        if not (OUT/'.demolab-build').is_file():
            raise ValueError('Move the existing dist directory first')
        shutil.rmtree(OUT)
    shutil.copytree(ROOT/'site', OUT)
    (OUT/'.demolab-build').touch()
    (OUT/'sources').mkdir()
    for d in records:
        slug = d['id']
        if (OUT/'hero'/f'{slug}.mp4').is_file():
            d['preview'] = {}
            for ext in ('mp4', 'jpg'):
                asset = OUT/'hero'/f'{slug}.{ext}'
                version = sha256(asset.read_bytes()).hexdigest()[:16]
                target = asset.rename(asset.with_name(f'{slug}.{version}.{ext}'))
                d['preview'][ext] = target.relative_to(OUT).as_posix()
        src = ROOT/d['sourcePath']
        with ZipFile(OUT/'sources'/f'{slug}.zip','w') as archive:
            for path in sorted(src.rglob('*')):
                if path.is_dir() or path.name == '.DS_Store':
                    continue
                assert not path.is_symlink() and not any(p.startswith('.') for p in path.relative_to(src).parts)
                info = ZipInfo(f'{slug}/{path.relative_to(src)}')
                archive.writestr(info, path.read_bytes(), compress_type=ZIP_DEFLATED)
            assert archive.namelist() and archive.testzip() is None
    data = json.dumps(records, ensure_ascii=False, separators=(',',':'), allow_nan=False)
    (OUT/'catalog.json').write_text(data+'\n')
    (OUT/'catalog.js').write_text('const catalog = '+data+';\n')
    # A previous visit may have cached scripts beyond the lifetime of the HTML.
    index = OUT/'index.html'
    html = index.read_text()
    for asset in ('style.css', 'catalog.js', 'hero.js', 'app.js'):
        version = sha256((OUT/asset).read_bytes()).hexdigest()[:16]
        html = html.replace(f'"{asset}"', f'"{asset}?v={version}"')
    index.write_text(html)
    write_pages(html, records)
    print(f'{len(records)} runs, {len(videos)} linked YouTube videos', flush=True)


if __name__ == '__main__':
    args = argparse.ArgumentParser()
    args.add_argument('--serve', action='store_true')
    args.add_argument('--port', default='auto')
    options = args.parse_args()
    build()
    if options.serve:
        from functools import partial
        port = 0 if options.port == 'auto' else int(options.port)
        with ThreadingHTTPServer(('127.0.0.1', port), partial(PreviewHandler, directory=OUT)) as server:
            print(f'http://127.0.0.1:{server.server_port}/', flush=True)
            server.serve_forever()
