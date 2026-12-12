"""Recreate the NSIS header illustration."""
import struct
from pathlib import Path

w, h = 150, 57
stride = (w*3+3) & ~3
rows = []
for y in reversed(range(h)):
    b = bytearray()
    for x in range(w):
        r, g, q = 253-(19*x//w), 250-(29*x//w), 255-(7*x//w)
        dx, dy = abs(x-112), abs(y-28)
        if (max(dx-9,0)**2 + max(dy-9,0)**2)**.5 <= 9:
            r, g, q = 255, 229, 140
            if (dx**.58 + dy**.58) < 12**.58:
                r, g, q = 52, 36, 80
        b += bytes((q,g,r))
    rows.append(bytes(b) + b'\0'*(stride-w*3))
raw = b''.join(rows)
Path('Header.bmp').write_bytes(struct.pack('<2sIHHI', b'BM', 54+len(raw), 0, 0, 54) + struct.pack('<IiiHHIIiiII', 40,w,h,1,24,0,len(raw),2835,2835,0,0) + raw)

