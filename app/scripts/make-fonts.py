"""Makes the small font files from the full ones. Run it when a screen uses a new icon (tests/speed.test.tsx tells you).
pip install fonttools brotli; then: python scripts/make-fonts.py"""
import json, pathlib, re
from fontTools import subset
from fontTools.ttLib import TTFont

app = pathlib.Path(__file__).resolve().parent.parent
def cut(src, out, codes, flavor=None):
    o = subset.Options(); o.layout_features = ['*']; o.flavor = flavor
    f = TTFont(src); s = subset.Subsetter(o); s.populate(unicodes=codes); s.subset(f)
    out.parent.mkdir(exist_ok=True); subset.save_font(f, out, o)
    print(out.name, out.stat().st_size)

vendor = app / 'node_modules/@expo/vector-icons/build/vendor/react-native-vector-icons'
full = json.loads((vendor / 'glyphmaps/MaterialIcons.json').read_text())
used = {'content-copy': full['content-copy'], 'door-front': full['door-front'], 'help-outline': full['help-outline']}
for p in (app / 'src').rglob('*.ts*'):
    if 'l10n' in p.parts or 'demo' in p.parts: continue
    for n in re.findall(r"""['"]([a-z][a-z0-9_-]+)['"]""", p.read_text(encoding='utf8')):
        a = n.replace('_', '-'); b = re.sub('-(outlined|rounded)$', '', a)  # as iconName in src/ui/icons.tsx
        hit = next((x for x in (a, b + '-outline', b) if x in full), None)
        if hit: used[hit] = full[hit]
(app / 'assets/icons.json').write_text(json.dumps(dict(sorted(used.items())), indent=0) + '\n', newline='\n')
print(len(used), 'icons')
cut(vendor / 'Fonts/MaterialIcons.ttf', app / 'assets/icons.ttf', used.values())

# websites: Hindi/Marathi letters are their own file, which the browser only fetches when a page shows them (public/index.html)
hindi = {*range(0x900, 0x980), *range(0xA8E0, 0xA900), *range(0x1CD0, 0x1D00), 0x200C, 0x200D, 0x25CC}
for weight, name in ((400, 'Regular'), (500, 'Medium'), (600, 'SemiBold')):
    src = app / f'assets/fonts/Poppins-{name}.ttf'; have = set(TTFont(src).getBestCmap())
    cut(src, app / f'public/fonts/poppins-{weight}-latin-1.woff2', have - hindi, 'woff2')
    cut(src, app / f'public/fonts/poppins-{weight}-hindi-1.woff2', have & (hindi | set(range(0x20, 0x7F))), 'woff2')
