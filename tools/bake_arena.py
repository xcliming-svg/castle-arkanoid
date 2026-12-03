"""Bake Castle Arkanoid world art from the three licensed SakPix originals.

Run with Python 3, Pillow and NumPy. No dependency on the HTML or the
extracted demo atlas. All paths are relative to this project.
"""
import base64
import hashlib
import io
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "demo/🏰 MEDIEVAL KINGDOMS — SIDE-SCROLLER TILESET"
OUT = ROOT / "data/arena/art"
DATA = json.loads(Path(__file__).with_name("arena_sources.json").read_text("utf8"))
SHEETS = {
    1: ("1. Medieval Terrain & Cobblestone Ground.png", "d568f1589df1ad6fb41c611ac9a37a5e370aa385e1e81139bbfe31de3abd5c1e"),
    3: ("3. Medieval Castles & Royal Architecture.png", "ad030bb8d8aba22912ca2a1756070b5b61002aed1d325720fbdc70ff1f61cd34"),
    9: ("9. Medieval Nature, Forest Edges & Farmland.png", "91f49d4e200abff64a9b54ffb67597a34ee8d0ee48a08fd7594ccf26a1d011c2"),
}
CELL = 32
LUMA = np.array([.2126, .7152, .0722])


def rounded(x):
    return np.floor(x + .5).astype(int)


def load_parts():
    sheets = {}
    for number, (name, digest) in SHEETS.items():
        path = SOURCE / name
        if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Unexpected source sheet: {path}")
        sheets[number] = Image.open(path).convert("RGBA")
    parts = {}
    for key, (number, x, y, w, h) in DATA["crops"].items():
        sheet = sheets[number]
        if not (0 <= x < x+w <= sheet.width and 0 <= y < y+h <= sheet.height):
            raise ValueError(f"Crop outside sheet: {key}")
        parts[key] = sheet.crop((x, y, x+w, y+h))
    return parts


def hash01(x, y, seed):
    # The Canvas function uses Math.imul and unsigned right shifts.
    x, y = np.asarray(x, dtype=np.uint32), np.asarray(y, dtype=np.uint32)
    h = (x * 374761393) ^ (y * 668265263) ^ np.uint32((seed * 1274126177) & 0xffffffff)
    h = (h ^ (h >> 13)) * np.uint32(1274126177)
    return (h ^ (h >> 16)).astype(float) / 4294967295


def noise(x, y, seed):
    ix, iy = np.floor(x), np.floor(y)
    u, v = x-ix, y-iy
    u, v = u*u*(3-2*u), v*v*(3-2*v)
    a, b = hash01(ix, iy, seed), hash01(ix+1, iy, seed)
    c, d = hash01(ix, iy+1, seed), hash01(ix+1, iy+1, seed)
    return (a+(b-a)*u)*(1-v)+(c+(d-c)*u)*v


def geometry(season):
    scale, rows, *_ = DATA["seasons"][season]
    width, top = int(1024*scale), rows*CELL
    body = top + 22
    slot = math.floor((body+3)/scale+.5)
    bottom = math.floor((slot+61)*scale + slot*scale-body+.5)
    return width, bottom+math.floor(7*scale+.5), top, bottom


def sites(key, season):
    width, _, top, _ = geometry(season)
    if season == "spring":
        result = DATA["spring"][key]
        if key == "gravel":
            return [(round_half(x*width/800), round_half(y*top/383), t) for x,y,t in result]
        return result
    ww, _, wt, _ = geometry("winter")
    result = []
    for x, y, *rest in DATA["wide"][key]:
        x, y = x-(ww-width)//2, y-(wt-top)
        reach = math.ceil(max(rest[:2])*1.55) if key == "snow" else CELL
        if x+reach > 0 and y+reach > 0 and x < width and y < top:
            result.append((x,y,*rest))
    return result


def round_half(value):
    return math.floor(value + .5)


def expand(image, column, square=False):
    a = np.array(image)
    a = np.insert(a, [column, column], a[:, [column-1]], axis=1)
    if square:
        a = np.concatenate([a[:15], a[14:15], a[14:15], a[15:]])
    return Image.fromarray(a)


def palette(sprite, base, kind):
    a = np.array(sprite)
    rgb = a[:,:,:3].astype(float)
    if kind == "pebble":
        tint = base*.70 + rgb*.30
    elif kind == "grass":
        tint = base*.42 + np.array([97,123,78])*.58 + (rgb @ LUMA - 95)[:,:,None]*.42
    else:
        value = rgb @ LUMA - np.array([119,84,62]) @ LUMA
        tint = base + (value*np.where(value < 0, .50, .58))[:,:,None]
    a[:,:,:3] = rounded(tint).clip(0,255)
    return Image.fromarray(a)


def dirt_variants(native, base):
    native = np.array(native)
    y, x = np.indices((CELL, CELL))
    edge = np.minimum.reduce([x,y,31-x,31-y])
    weight = ((edge-1)/3).clip(0,1)[:,:,None]
    original = native[:,:,:3].astype(float)
    result = []
    for index in range(16):
        grain = np.roll(original, ((index*11+5)%CELL, (index*7+3)%CELL), axis=(0,1))
        tile = native.copy()
        tile[:,:,:3] = rounded(original + (base+(grain-base)*.85-original)*weight)
        result.append(Image.fromarray(tile))
    return result


def snow_mask(width, top, fields):
    mask = np.zeros((top,width), dtype=np.uint8)
    for index,(cx,cy,rx,ry,angle) in enumerate(fields):
        r = math.ceil(max(rx,ry)*1.55)
        bounds = np.s_[max(0,cy-r):min(top,cy+r+1), max(0,cx-r):min(width,cx+r+1)]
        y,x = np.ogrid[bounds]
        dx,dy = x-cx,y-cy
        co,si = math.cos(angle),math.sin(angle)
        edge = ((dx*co+dy*si)/rx)**2 + ((-dx*si+dy*co)/ry)**2
        edge += (noise(x/53,y/41,105+index)-.5)*1.02 + (noise(x/15,y/12,121+index)-.5)*.33
        t = ((1.18-edge)/.90).clip(0,1)
        a = .55*t*t*(3-2*t)
        a[(t<.25) & (hash01(x,y,137+index)<.24)] = 0
        mask[bounds] = np.maximum(mask[bounds], rounded(rounded(a*16)*255/16))
    return mask


def cracks(image, points, top):
    # Bresenham includes both endpoints. The reference blends shared endpoints twice.
    pixels = image.load()
    ink = np.array([88,69,51])
    def segment(x,y,ex,ey):
        dx, dy = abs(ex-x), -abs(ey-y)
        sx, sy = (1 if x<ex else -1), (1 if y<ey else -1)
        err = dx+dy
        while True:
            if 0 <= x < image.width and 0 <= y < top:
                rgb = np.asarray(pixels[x,y][:3])
                pixels[x,y] = (*rounded(rgb*.36+ink*.64),255)
            if (x,y)==(ex,ey):
                break
            e = 2*err
            if e>=dy:
                err += dy
                x += sx
            if e<=dx:
                err += dx
                y += sy
    for i,(x,y) in enumerate(points):
        direction = 1 if i%2 else -1
        x,y = x+12,y+12
        for j in range(6):
            nx = x+direction*(3+math.floor(hash01(i,j,23)*5))
            ny = y+round_half((hash01(i,j,37)-.5)*11)
            segment(x,y,nx,ny)
            if j in (1,3):
                sign = 1 if j==1 else -1
                fx,fy = nx+direction*3,ny+sign*(5+math.floor(hash01(i,j,51)*5))
                segment(nx,ny,fx,fy)
                segment(fx,fy,fx+direction*4,fy+sign*3)
            x,y = nx,ny


def season_art(season, parts):
    width,height,top,bottom = geometry(season)
    base = np.array(DATA["seasons"][season][2:])
    field = Image.new("RGBA",(width,height+CELL))
    dirt = expand(palette(parts["dirt"],base,"dirt"),15,True)
    variants = dirt_variants(dirt,base) if season != "spring" else [dirt]
    for y in range(0,height,CELL):
        for x in range(0,width,CELL):
            index = int(hash01(x//CELL,y//CELL,241)*16)%len(variants)
            field.paste(variants[index],(x,y))
    gravel = [palette(parts[k],base,k) for k in ("gravelA","gravelB")]
    for x,y,index in sites("gravel",season):
        field.alpha_composite(gravel[index],(x,y))
    surface = field.crop((0,0,width,top))
    mask = None
    if season == "summer":
        grass = palette(parts["grass"],base,"grass")
        for x,y in sites("grass",season):
            surface.alpha_composite(grass,(x,y))
    elif season == "autumn":
        cracks(surface,sites("cracks",season),top)
    elif season == "winter":
        mask = snow_mask(width,top,sites("snow",season))
        a = np.array(surface)
        amount = mask[:,:,None]/255
        a[:,:,:3] = rounded(a[:,:,:3]*(1-amount)+np.array([208,216,218])*amount)
        surface = Image.fromarray(a)
    field.paste(surface,(0,0))
    field.paste((0,0,0,0),(0,height,width,height+CELL))
    positions = []
    pebble = palette(parts["pebble"],base,"pebble")
    for index,(x,y,flip) in enumerate(sites("pebbles",season)):
        p = pebble.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if flip else pebble
        if mask is not None:
            snow = Image.fromarray(mask).crop((x,y,x+CELL,y+CELL))
            a = np.array(p)
            a[:,:,3] = rounded(a[:,:,3]*(1-.65*np.minimum(1,np.array(snow)/140)))
            p = Image.fromarray(a)
        # Clip decoration to the construction area before storing its atlas patch.
        patch = Image.new("RGBA",(CELL,CELL))
        x0,y0,x1,y1 = max(0,-x),max(0,-y),min(CELL,width-x),min(CELL,top-y)
        patch.paste(p.crop((x0,y0,x1,y1)),(x0,y0))
        field.paste(patch,(index*CELL,height))
        positions.extend([x,y])
    return field, {"field":f"Rect2i(0, 0, {width}, {height})","wall_top":top,
                   "wall_bottom":bottom,"sites":"PackedInt32Array("+", ".join(map(str,positions))+")"}


def castle_art(parts):
    keys = [k for k,v in DATA["crops"].items() if v[0]==3]
    atlas = Image.new("RGBA",(CELL*len(keys),CELL))
    rects = {}
    for i,key in enumerate(keys):
        part = parts[key]
        if key in ("wideStone","wallCapCrop"):
            part = expand(part,14 if key=="wallCapCrop" else 15)
        atlas.paste(part,(i*CELL,0))
        rects[key] = f"Rect2i({i*CELL}, 0, {part.width}, {part.height})"
    rects = ",\n".join(f'"{k}": {v}' for k,v in rects.items())
    return atlas, {"regions":"{\n"+rects+"\n}"}


def save(name, image, fields):
    payload = io.BytesIO()
    image.save(payload,format="PNG",optimize=True)
    encoded = base64.b64encode(payload.getvalue()).decode("ascii")
    lines = ['[gd_resource type="Resource" script_class="ArenaArtwork" format=3]', '',
             '[ext_resource type="Script" path="res://scripts/environment/arena_artwork.gd" id="1"]',
             '', '[resource]','script = ExtResource("1")',f'png = PackedByteArray("{encoded}")']
    lines.extend(f"{key} = {value}" for key,value in fields.items())
    path = OUT / (name+".tres")
    temp = path.with_suffix(".tmp")
    temp.write_text("\n".join(lines)+"\n", encoding="utf8")
    temp.replace(path)


if __name__ == "__main__":
    parts = load_parts()
    OUT.mkdir(parents=True,exist_ok=True)
    with np.errstate(over="ignore"):
        for season in DATA["seasons"]:
            save(season,*season_art(season,parts))
        save("castle",*castle_art(parts))
