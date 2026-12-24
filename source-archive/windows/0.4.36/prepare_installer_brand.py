"""Render installer surfaces from the approved TongChat icon."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
root=Path(__file__).resolve().parents[1]
logo=Image.open(root/'app/tongchat-brand.png').convert('RGBA')
def panel(w,h,side):
    s=3; w,h=w*s,h*s
    img=Image.new('RGBA',(w,h))
    pink=(255,233,244); blue=(221,228,255); violet=(242,231,255)
    for y in range(h):
        for x in range(w):
            a=(x/w)*0.65+(y/h)*0.35
            c=tuple(round(pink[i]*(1-a)+blue[i]*a) for i in range(3))
            img.putpixel((x,y),c+(255,))
    if side:
        n=116*s; x=(w-n)//2; y=int(h*.27)
        d=ImageDraw.Draw(img)
        for cx,cy,r in [(25,34,3),(141,75,4),(25,230,4),(124,260,3),(77,285,2)]:
            xx,yy=cx*s,cy*s;rr=r*s
            d.polygon([(xx,yy-rr),(xx+rr//3,yy-rr//3),(xx+rr,yy),(xx+rr//3,yy+rr//3),(xx,yy+rr),(xx-rr//3,yy+rr//3),(xx-rr,yy),(xx-rr//3,yy-rr//3)],fill=(153,109,210,185))
        shade=Image.new('RGBA',img.size)
        ImageDraw.Draw(shade).rounded_rectangle((x+3*s,y+5*s,x+n-2*s,y+n+5*s),radius=24*s,fill=(109,70,170,45))
        img=Image.alpha_composite(img,shade.filter(ImageFilter.GaussianBlur(6*s)))
    else:
        n=43*s;x=w-n-11*s;y=(h-n)//2
    img.alpha_composite(logo.resize((n,n),Image.Resampling.LANCZOS),(x,y))
    return img.resize((w//s,h//s),Image.Resampling.LANCZOS).convert('RGB')
panel(164,314,True).save(root/'installer/brand-wizard.bmp')
panel(150,57,False).save(root/'installer/brand-header.bmp')
