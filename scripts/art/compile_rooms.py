"""Compile a painted room into separate sprites, hit masks and a verified composite.
Run with uv run --with pillow --with numpy --with opencv-python-headless scripts/art/compile_rooms.py
"""
from pathlib import Path
import json
import cv2 as cv
import numpy as np
from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'ArtSource/rooms'
DST = ROOT / 'Sources/GameCatCore/Scenes'
QA = ROOT / '.build/room-review'
SIZE = (540, 768)
SCALE = np.array([540/704,768/1000])


def mask(coords):
    points = np.rint(np.array(coords).reshape(-1, 2)*SCALE).astype(np.int32)
    result = np.zeros(SIZE[::-1], np.uint8)
    if len(points) == 2:
        cv.rectangle(result, *points, 255, -1)
    else:
        cv.fillPoly(result, [points], 255)
    return result


def repair(rgb, m):
    return cv.inpaint(rgb, m, 3, cv.INPAINT_TELEA)


def sprite(rgb, alpha):
    image = Image.fromarray(rgb)
    image.putalpha(Image.fromarray(alpha))
    return image


def emit(room):
    name = room.stem
    spec = json.loads(room.read_text())
    out, review = DST/name, QA/name
    out.mkdir(parents=True, exist_ok=True)
    review.mkdir(parents=True, exist_ok=True)
    def read_image(suffix):
        if 'sheet' not in spec:
            raw = Image.open(SRC/(name + suffix + '.png'))
        else:
            raw = Image.open(SRC.parent/(spec['sheet'] + suffix + '.png'))
            x, w = spec['slot'], raw.width // spec.get('columns', 2)
            raw = raw.crop((w*x, 0, w*(x+1), raw.height))
        return raw.convert('RGB').resize(SIZE, Image.Resampling.LANCZOS)
    ref = read_image('')
    background = np.array(read_image('-clean'))
    if 'sheet' in spec:
        normal = np.array([704,1000])/spec.get('grid',[745,1055])
        for group in ['decor','furniture']:
            for row in spec[group]:
                row[1:] = (np.array(row[1:]).reshape(-1,2)*normal).flatten().tolist()
        spec['items'] = []
        for i,(title,x,y,*polygon) in enumerate(spec['objects']):
            cx,cy = np.array([x,y])*normal
            coords = (np.array(polygon).reshape(-1,2)*normal).flatten().tolist()
            a,b = np.rint(np.array([cx,cy])*SCALE).astype(int)
            parent = next((key for key,*area in reversed(spec['furniture']) if mask(area)[b,a]),'floor')
            spec['items'].append((f'obj{i:02}',title,parent,cx,cy,coords))
    rgb = np.array(ref)
    ref.save(review/'reference.png')
    items, used, bodies = [], np.zeros(SIZE[::-1], np.uint8), []
    for key, title, parent, x, y, coords in spec['items']:
        body = mask(coords)
        cx, cy = np.rint(np.array([x,y])*SCALE).astype(int)
        if 'sheet' in spec:
            # The artist's bounds limit the search. Use the clean plate to refine the
            # contour, rejecting background pixels disconnected from the subject.
            diff = cv.absdiff(rgb,background).max(axis=2)
            silhouette = np.uint8((diff > 36) & (body>0))*255
            silhouette = cv.morphologyEx(silhouette,cv.MORPH_CLOSE,np.ones((5,5),np.uint8))
            contours,_ = cv.findContours(silhouette,cv.RETR_EXTERNAL,cv.CHAIN_APPROX_SIMPLE)
            refined = np.zeros_like(body)
            for poly in contours:
                if cv.contourArea(poly) > 18:
                    cv.drawContours(refined,[poly],0,255,-1)
            if refined[cy,cx]: body = refined & body
        assert body[cy,cx] and not used[cy,cx], (name,key,'bad mask')
        body &= ~used
        used |= body
        bodies.append(body)
        items.append(dict(key=key, name=title, parent=parent, x=int(cx), y=int(cy)+192))
    assert len(items) >= 15 and len(set(i["name"] for i in items)) == len(items)
    # Assign all pixels of the contact shadows to a single object.
    taken = used.copy()
    shapes = []
    for item, body in zip(items,bodies):
        shadow = cv.dilate(body, np.ones((10,10),np.uint8), anchor=(6,6)) & ~taken
        taken |= shadow
        shapes.append(body | shadow)
    clean = rgb.copy()
    clean[taken>0] = background[taken>0]
    # Furniture covers a continuous floor even behind large objects.
    floor = clean.copy()
    floor_mask = np.zeros_like(used)
    pieces = []
    for key,*coords in spec['furniture']:
        m = mask(coords)
        floor_mask |= m
        pieces.append((key,m))
    for index,(key,m) in enumerate(pieces):
        for _, other in pieces[index+1:]:
            m &= ~other
    tile = clean[461:681,172:387]
    texture = np.pad(tile, ((461,87),(172,153),(0,0)),mode="reflect")
    floor[floor_mask>0]=texture[floor_mask>0]
    Image.fromarray(floor).save(out/'floor.png')
    no_decor = clean.copy()
    decor = []
    for key,*coords in spec['decor']:
        m = mask(coords) & ~taken
        if not m.any(): continue
        decor.append((key,m))
        no_decor = repair(no_decor,m)

    # Byte per logical art pixel. Front furniture and touch routing share this mask.
    (out/'cover.bin').write_bytes(floor_mask.tobytes())
    data = dict(items=items, parts=[], decor=[], lanes=spec.get('lanes',[102,426,256]))
    def savepart(key, m, layer, group):
        box = Image.fromarray(m).getbbox()
        if not box: return
        piece = sprite(layer,m).crop(box)
        piece.save(out/(key+'.png'))
        data[group].append(dict(key=key, x=box[0], y=box[1]))
    for key,m in pieces:
        savepart('part-'+key, m, no_decor, 'parts')
    for key,m in decor:
        savepart('decor-'+key, m, clean, 'decor')
    # Prove the runtime static composition, including the foreground in front of enemies.
    composite = Image.fromarray(floor).convert('RGBA')
    for part in data['parts'] + data['decor']:
        composite.alpha_composite(Image.open(out/(part['key']+'.png')), (part['x'],part['y']))
    assert ImageChops.difference(composite.convert('RGB'),Image.fromarray(clean)).getbbox() is None
    composite.save(review/'empty.png')
    # One indexed map covers all targets. Nearest visible pixel wins within 7 art pixels.
    dist = np.stack([cv.distanceTransform(255-m,cv.DIST_L2,5) for m in bodies])
    hits = np.where(dist.min(0)<=7,dist.argmin(0)+1,0).astype(np.uint8)
    for _,m in decor:
        hits[m>0]=0
    (out/'hit.bin').write_bytes(hits.tobytes())
    for i,(item,m,b) in enumerate(zip(items,shapes,bodies)):
        assert hits[item['y']-192,item['x']]==i+1
        assert item['parent'] in {key for key,_ in pieces} | {'floor'}
        contour = cv.dilate(b,np.ones((7,7),np.uint8)) & ~b
        box=Image.fromarray(contour|m).getbbox()
        item.update(left=box[0],top=box[1])
        for prefix,layer in [('item-',sprite(rgb,b)),('shadow-',sprite(rgb,m & ~b)),
                             ('hint-',sprite(np.full_like(rgb,(255,239,124)),contour))]:
            layer.crop(box).save(out/(prefix+item['key']+'.png'))
    def compose(skip=None):
        image = composite.copy()
        for item in items:
            if skip==item['key']: continue
            for prefix in ['shadow-','item-']:
                image.alpha_composite(Image.open(out/(prefix+item['key']+'.png')),(item['left'],item['top']))
        return image.convert('RGB')
    rebuilt=compose()
    diff=ImageChops.difference(ref,rebuilt)
    diff.save(review/'diff.png')
    assert diff.getbbox() is None
    for item,shape in zip(items,shapes):
        removed = compose(item['key'])
        changed = np.any(np.array(removed)!=rgb,axis=2)
        assert not changed[shape==0].any() and changed.any()
        removed.save(review/('without-'+item['key']+'.png'))
    (out/'scene.json').write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')
    print(name,len(pieces),'parts',len(decor),'details,',len(items),'removals, exact composite')


if __name__ == '__main__':
    for room in sorted(SRC.glob('*.json')):
        emit(room)
