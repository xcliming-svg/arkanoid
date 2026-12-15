"""Generate only five local QA resources from the approved 23 crops.
Raster algorithms derived from castle-arkanoid/tools/bake_arena.py (2519a20).
No writes to the reference project; no runtime Python dependency.
"""
import argparse
import base64
import re
import shutil
import tempfile
import sys
import hashlib
import io
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'local/battlefield_environment/art'
SOURCE = None
def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"Duplicate manifest key: {key}")
        result[key] = value
    return result

DATA = json.loads(Path(__file__).with_name("battlefield_environment_sources.json").read_text("utf8"),
                  object_pairs_hook=unique_object)
SHEETS = {
    1: ("1. Medieval Terrain & Cobblestone Ground.png", "d568f1589df1ad6fb41c611ac9a37a5e370aa385e1e81139bbfe31de3abd5c1e"),
    3: ("3. Medieval Castles & Royal Architecture.png", "ad030bb8d8aba22912ca2a1756070b5b61002aed1d325720fbdc70ff1f61cd34"),
    9: ("9. Medieval Nature, Forest Edges & Farmland.png", "91f49d4e200abff64a9b54ffb67597a34ee8d0ee48a08fd7594ccf26a1d011c2"),
}
CELL = 32
LUMA = np.array([.2126, .7152, .0722])


def rounded(x):
    return np.floor(x + .5).astype(int)


def load_parts(source=None, data=None):
    source = SOURCE if source is None else source
    data = DATA if data is None else data
    sheets = {}
    for number, (name, digest) in SHEETS.items():
        path = source / name
        if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Unexpected source sheet: {path}")
        sheets[number] = Image.open(path).convert("RGBA")
    parts = {}
    for key, (number, x, y, w, h) in data["crops"].items():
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


def save(name, image, fields, output):
    payload = io.BytesIO()
    image.save(payload,format="PNG",optimize=True)
    encoded = base64.b64encode(payload.getvalue()).decode("ascii")
    lines = ['[gd_resource type="Resource" script_class="BattlefieldArtwork" format=3]', '',
             '[ext_resource type="Script" path="res://scripts/world/environment/battlefield_artwork.gd" id="1"]',
             '', '[resource]','script = ExtResource("1")',f'png = PackedByteArray("{encoded}")']
    lines.extend(f"{key} = {value}" for key,value in fields.items())
    path = output / (name+".tres")
    temp = path.with_suffix(".tmp")
    # Match the repository LF contract on every platform, including Windows.
    temp.write_text("\n".join(lines)+"\n", encoding="utf8", newline="\n")
    temp.replace(path)



NAMES = ("spring", "summer", "autumn", "winter", "castle")
EXPECTED_CROPS = {"wideStone":[3,1,24,30,8],"wallCapCrop":[3,225,2,30,22],"roundBody3":[3,38,58,20,5],"roundWindow":[3,38,48,20,15],"roof2":[3,36,34,24,14],"roof3":[3,68,35,24,25],"roof8":[3,228,36,24,22],"nativeHead5":[3,136,34,16,29],"nativeHead6":[3,161,38,30,25],"narrowLeft3":[3,38,58,3,5],"nativeCenter6":[3,45,58,6,5],"narrowRight3":[3,55,58,3,5],"wideLeft10":[3,38,58,10,5],"wideRight10":[3,48,58,10,5],"windowEnd5":[3,46,53,4,5],"windowEnd6":[3,46,55,4,3],"smallFlag":[3,138,195,16,14],"dirt":[1,1,65,30,30],"gravelA":[1,132,68,25,25],"gravelB":[1,163,67,25,26],"statue":[3,6,228,20,28],"pebble":[9,128,224,32,32],"grass":[9,32,64,32,32]}
EXPECTED_SEASONS = {"spring":[1,15,159,155,115],"summer":[1.25,19,120,139,96],"autumn":[1.5,23,150,118,83],"winter":[2,31,164,175,181]}

def read_resource(path):
    text = path.read_text("utf8")
    match = re.search(r'png = PackedByteArray\("([A-Za-z0-9+/=]+)"\)', text)
    if not match:
        raise ValueError(f"Invalid PNG resource: {path}")
    with Image.open(io.BytesIO(base64.b64decode(match[1], validate=True))) as im:
        im.load()
        image = im.convert("RGBA")
    metadata = text[match.end():].strip()
    return image.size, image.tobytes(), metadata

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def compare(left, right):
    results = {}
    expected = {n + ".tres" for n in NAMES}
    for folder in (left, right):
        if {p.name for p in folder.iterdir()} != expected:
            raise ValueError(f"Unexpected file set: {folder}")
    for name in NAMES:
        a, b = left / (name+".tres"), right / (name+".tres")
        x, y = read_resource(a), read_resource(b)
        if x != y:
            raise ValueError(f"RGBA/metadata mismatch: {name}")
        results[name] = {"size": x[0], "rgba_sha256": hashlib.sha256(x[1]).hexdigest(),
                         "candidate_sha256": digest(a), "reference_sha256": digest(b)}
    return results

def generate(folder, parts):
    folder.mkdir()
    with np.errstate(over="ignore"):
        for season in DATA["seasons"]:
            save(season, *season_art(season, parts), folder)
        save("castle", *castle_art(parts), folder)

def publish(candidate, target, inject=False):
    if target.is_symlink() or target.parent.is_symlink():
        raise ValueError("Symlink output forbidden")
    # A failed restore must survive cleanup of the temporary bake directory.
    backup = target.with_name("." + target.name + ".previous")
    if backup.exists() or backup.is_symlink():
        raise FileExistsError(f"Previous art awaits recovery: {backup}")
    had_previous = target.exists()
    if had_previous:
        if not target.is_dir() or {p.name for p in target.iterdir()} != {n+".tres" for n in NAMES}:
            raise ValueError("Refusing to replace an unexpected existing art directory")
        target.rename(backup)
    try:
        if inject:
            raise RuntimeError("Injected publish failure")
        candidate.rename(target)
    except BaseException:
        if had_previous:
            try:
                backup.rename(target)
            except OSError as error:
                raise RuntimeError(f"Restore failed, previous art retained at {backup}") from error
        raise
    if had_previous:
        shutil.rmtree(backup)

def main():
    global SOURCE
    parser = argparse.ArgumentParser()
    parser.add_argument("--source-root", required=True, type=Path)
    parser.add_argument("--reference-art", required=True, type=Path)
    parser.add_argument("--reference-manifest", required=True, type=Path)
    parser.add_argument("--output", type=Path, default=OUT)
    parser.add_argument("--report", required=True, type=Path)
    args = parser.parse_args()
    SOURCE = args.source_root.resolve(strict=True)
    if args.output.resolve() != OUT.resolve():
        raise ValueError("Output must be local/battlefield_environment/art")
    if list(DATA["crops"].items()) != list(EXPECTED_CROPS.items()) or DATA["seasons"] != EXPECTED_SEASONS:
        raise ValueError("Unapproved crops or seasons")
    if DATA["sheets"] != {str(k): list(v) for k,v in SHEETS.items()} or DATA["version"] != 1:
        raise ValueError("Unapproved sources")
    if len(DATA["crops"]) != 23 or set(DATA) != {"seasons","crops","spring","wide","version","sheets"}:
        raise ValueError("Unexpected manifest key set")
    original = json.loads(args.reference_manifest.read_text("utf8"), object_pairs_hook=unique_object)
    if original != {k: v for k,v in DATA.items() if k not in {"sheets","version"}}:
        raise ValueError("Reference manifest differs")
    if list(original["crops"]) != list(DATA["crops"]):
        raise ValueError("Reference atlas slot order differs")
    source_hashes = {str(k): digest(SOURCE / v[0]) for k,v in SHEETS.items()}
    parts = load_parts()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="bake-", dir=OUT.parent) as temp:
        tmp = Path(temp)
        first, second = tmp / "first", tmp / "second"
        generate(first, parts)
        generate(second, parts)
        repeat = compare(first, second)
        reference = compare(first, args.reference_art.resolve(strict=True))
        fixture = tmp / "fixture"
        fixture.mkdir()
        shutil.copytree(first, fixture / "art")
        before = {p.name: digest(p) for p in (fixture / "art").iterdir()}
        try:
            publish(second, fixture / "art", inject=True)
        except RuntimeError:
            pass
        else:
            raise AssertionError("Expected publication failure")
        if before != {p.name: digest(p) for p in (fixture / "art").iterdir()}:
            raise AssertionError("Previous art not restored")
        missing = tmp / "missing_source"
        missing.mkdir()
        input_faults = []
        for fault in ("missing", "hash", "bounds"):
            try:
                if fault == "missing":
                    load_parts(missing)
                elif fault == "hash":
                    (missing / SHEETS[1][0]).write_bytes(b"invalid fixture")
                    load_parts(missing)
                else:
                    bad_data = dict(DATA)
                    bad_data["crops"] = dict(DATA["crops"], dirt=[1,999999,65,30,30])
                    load_parts(SOURCE,bad_data)
            except (ValueError, OSError):
                input_faults.append(fault)
            else:
                raise AssertionError(f"Bad input accepted: {fault}")
            if before != {p.name: digest(p) for p in (fixture / "art").iterdir()}:
                raise AssertionError("Input failure changed previous art")
        broken = tmp / "broken.tres"
        broken.write_text('png = PackedByteArray("AAAA")', "utf8")
        try:
            read_resource(broken)
        except (ValueError, OSError):
            pass
        else:
            raise AssertionError("Corrupt PNG accepted")
        if source_hashes != {str(k): digest(SOURCE / v[0]) for k,v in SHEETS.items()}:
            raise ValueError("Source changed during generation")
        publish(first, OUT)
        args.report.write_text(json.dumps({"sources": source_hashes, "repeat": repeat,
            "reference": reference, "publish_rollback": True, "corrupt_png_rejected": True,
            "input_faults": input_faults, "reference_manifest_sha256": digest(args.reference_manifest),
            "python": sys.version, "numpy": np.__version__}, indent=2), "utf8")
    print("ARKANOID_ENVIRONMENT_BAKE_OK")

if __name__ == "__main__":
    main()
