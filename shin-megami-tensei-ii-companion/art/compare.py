"""Check the 5x native viewport of 1240px-wide Android previews against mGBA."""
import argparse
from pathlib import Path
from PIL import Image, ImageDraw, ImageChops

parser = argparse.ArgumentParser()
for arg in ('refs', 'renders', 'out'):
    parser.add_argument('--'+arg, required=True, type=Path)
args = parser.parse_args()
args.out.mkdir(parents=True, exist_ok=True)
pages = 'status demon equip battle comp magic item change'.split()
sheet = Image.new('RGB', (1008, 370*len(pages)), '#17191f')
pen = ImageDraw.Draw(sheet)
total = 0
for i, page in enumerate(pages):
    ref = Image.open(args.refs/f'ref{page}.png').convert('RGB')
    preview = Image.open(args.renders/f'screen-{page}.png').convert('RGB')
    if ref.size != (240,160) or preview.width != 1240 or preview.height < 800:
        raise ValueError(f'Unexpected resolution for {page}')
    pack = preview.crop((20,0,1220,800)).resize(ref.size, Image.Resampling.NEAREST)
    def native(im):
        return im.point(lambda c: c//8)
    diff = ImageChops.difference(native(ref), native(pack))
    count = sum(p != (0,0,0) for p in (diff.get_flattened_data() if hasattr(diff, "get_flattened_data") else diff.getdata()))
    total += count
    print(page, count)
    y = i*370
    for x, label, im in ((16,'GBA',ref),(512,'PACK',pack)):
        pen.text((x,y+13), f'{page.upper()}    /    {label}', fill='white')
        sheet.paste(im.resize((480,320), Image.Resampling.NEAREST),(x,y+36))
    pen.text((828,y+13),f'{count} / 38400 px berbeda',fill='#ff9966' if count else '#8ffac6')
    sheet.crop((0,y,1008,y+370)).save(args.out/f'{page}.png')
sheet.save(args.out/'comparison.png')
raise SystemExit(int(total != 0))
