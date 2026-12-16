"""Generate ChromaLens's original raster icon using only the Python standard library."""
import math, struct, zlib, sys

size = 1024
def smooth(x): return max(0, min(1, x))
def mix(a, b, t): return tuple(int(a[i]*(1-t)+b[i]*t) for i in range(3))
stops = [(0.00, (72, 234, 193)), (.25, (77, 172, 247)), (.50, (180, 115, 235)), (.75, (246, 142, 143)), (1., (72, 234, 193))]
def spectrum(t):
    for (a, c), (b, d) in zip(stops, stops[1:]):
        if a <= t <= b: return mix(c, d, (t-a)/(b-a))
    return stops[-1][1]

def pixel(x, y):
    px, py = x - 511.5, y - 511.5
    # Rounded ceramic app tile.
    qx, qy = abs(px)-319, abs(py)-319
    sd = math.hypot(max(qx,0), max(qy,0)) + min(max(qx,qy),0) - 152
    alpha = int(255*smooth(0.5-sd))
    if alpha == 0: return (0,0,0,0)
    radius = math.hypot(px,py)
    glow = smooth(1-radius/680)
    base = (int(15+20*glow), int(21+29*glow), int(32+40*glow))
    # Lens ring and six prism segments.
    angle = (math.atan2(py,px)+math.pi) / (2*math.pi)
    tint = spectrum(angle)
    rim = smooth(1-abs(radius-339)/5)
    ring = smooth((radius-239)/3) * smooth((316-radius)/3)
    seam = smooth((abs((angle*6)%1-0.5)-0.445)/0.02)
    if ring: base = mix(base, tint, ring*(1-0.89*seam))
    if rim: base = mix(base, tint, rim*0.55)
    inner = smooth(1-abs(radius-211)/4)
    base = mix(base, (176, 244, 229), inner*0.65)
    # Neutral sampling target in the aperture.
    marker = max(smooth(2.0-abs(px))*smooth((60-abs(py))/2),
                 smooth(2.0-abs(py))*smooth((60-abs(px))/2),
                 smooth(2.5-abs(radius-78)))
    base = mix(base, (222, 254, 245), marker)
    return (*base, alpha)

raw = bytearray()
for y in range(size):
    raw.append(0)
    for x in range(size): raw.extend(pixel(x,y))
def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind+data)&0xffffffff)
with open(sys.argv[1], "wb") as f:
    f.write(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR", struct.pack(">IIBBBBB",size,size,8,6,0,0,0))+chunk(b"IDAT",zlib.compress(raw,9))+chunk(b"IEND",b""))
