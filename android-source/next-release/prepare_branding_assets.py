#!/usr/bin/env python3
"""Prepare Android launcher bitmaps from the exact owner-approved square logo.
The full logo is preserved for legacy launcher icons. For adaptive launcher
icons, substantial artwork remains inside the smallest common circular mask;
decorative star may be cropped by some device masking paths."""
import argparse, base64, hashlib, io, json
from pathlib import Path
from PIL import Image, ImageDraw
SOURCE_SHA='052d57c042eeefd13dbbd087c0bf91587226676859ca6e1bd7e84c7de5a54b3d'
def sha(b):return hashlib.sha256(b).hexdigest()
p=argparse.ArgumentParser()
p.add_argument('logo',nargs='?',default='logo-source.png')
p.add_argument('--output',default='branding_assets.json')
args=p.parse_args()
source=Path(args.logo); assert sha(source.read_bytes())==SOURCE_SHA
logo=Image.open(source).convert('RGB');assert logo.size==(1254,1254)
L=Image.Resampling.LANCZOS
legacy=logo.resize((512,512),L)
# Extend the approved image's four corner colours to the full adaptive layer.
n=480; grid=Image.new('RGB',(2,2))
for x,y in [(0,0),(1,0),(0,1),(1,1)]:
    box=(0 if not x else logo.width-24,0 if not y else logo.height-24,
         24 if not x else logo.width,24 if not y else logo.height)
    grid.putpixel((x,y),logo.crop(box).resize((1,1),L).getpixel((0,0)))
background=grid.resize((n,n),Image.Resampling.BICUBIC)
foreground=background.copy()
# 280/480 source art uses almost all of the central 320px adaptive viewport;
# dark artwork fits within radius 155px (measured on the pinned source).
side=280; center=(n-side)//2
pic=logo.resize((side,side),L)
mask=Image.new('L',(side,side))
pix=mask.load()
for y in range(side):
    for x in range(side):
        k=min(x,y,side-1-x,side-1-y)
        pix[x,y]=round(255*min(1,k/8))
foreground.paste(pic,(center,center),mask)
def item(im):
    q=io.BytesIO();im.save(q,'PNG',optimize=True)
    data=q.getvalue();return {'sha256':sha(data),'base64':base64.b64encode(data).decode('ascii')}
data={'source_sha256':SOURCE_SHA,'assets':{'res/drawable/app_icon.png':item(legacy),
   'res/drawable/app_icon_background.png':item(background),'res/drawable/app_icon_foreground.png':item(foreground)}}
Path(args.output).write_text(json.dumps(data,separators=(',',':'))+'\n',encoding='utf-8')
# Preview the Android central circular 72/108 viewport at typical small scale.
view=foreground.crop((80,80,400,400)).resize((160,160),L)
out=Image.new('RGBA',(176,176),(0,0,0,0));m=Image.new('L',(160,160));ImageDraw.Draw(m).ellipse((0,0,159,159),fill=255)
out.paste(view,(8,8),m);out.save('adaptive-preview.png')
print('Branding sha256',sha(Path(args.output).read_bytes()))
for key,val in data['assets'].items():print(key,val['sha256'])
