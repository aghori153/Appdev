"""Renders the BidCar demo exterior 360 spins: a flat-shaded low-poly car on
a studio background, 36 frames 10 degrees apart, in several paint colours,
plus close-ups of the damage points and their exact (frame, x, y) positions
for the hotspots (written to hotspots.json).

Usage: python3 tool/render_demo_spin.py OUT_DIR
Output: OUT_DIR/<colour>/frame_NN.png, OUT_DIR/<colour>/closeup_<id>.png
(convert to JPG into assets/demo/exterior/).
"""
import json
import math
import sys
from pathlib import Path

import cairocffi as cairo
import numpy as np

W, H = 960, 600
FRAMES = 36
START_DEG = 215  # frame 0: front three-quarter view
ELEV = math.radians(16)
CAM_DIST = 10.0
FOCAL = 1450.0
TARGET_Z = 0.7
LIGHT = np.array([-0.35, -0.55, 0.75])
LIGHT /= np.linalg.norm(LIGHT)

PAINTS = {
    'red': np.array([0.70, 0.11, 0.14]),
    'white': np.array([0.90, 0.90, 0.88]),
    'blue': np.array([0.12, 0.26, 0.58]),
    'silver': np.array([0.62, 0.64, 0.67]),
    'black': np.array([0.11, 0.11, 0.12]),
}
RED = PAINTS['red']
GLASS = np.array([0.10, 0.14, 0.20])
TYRE = np.array([0.09, 0.09, 0.10])
RIM = np.array([0.72, 0.74, 0.78])
LAMP = np.array([0.95, 0.95, 0.88])
TAIL = np.array([0.80, 0.07, 0.07])
TRIM = np.array([0.15, 0.15, 0.17])


def prism(profile, y0, y1, colors):
    """Extrudes an x-z profile between y0 and y1. colors(i) gives the colour
    of the edge face i -> i+1; sides use colors('side')."""
    faces = []
    p0 = [np.array([x, y0, z]) for x, z in profile]
    p1 = [np.array([x, y1, z]) for x, z in profile]
    faces.append((p0, colors('side')))
    faces.append((p1[::-1], colors('side')))
    n = len(profile)
    for i in range(n):
        j = (i + 1) % n
        faces.append(([p0[i], p0[j], p1[j], p1[i]], colors(i)))
    center = np.mean(p0 + p1, axis=0)
    return [(f, c, center, False) for f, c in faces]


def wheel(cx, cy_out, cz, r=0.36, width=0.26, n=18):
    faces = []
    y0, y1 = (cy_out - width, cy_out) if cy_out > 0 else (cy_out, cy_out + width)
    ring0 = [np.array([cx + r * math.cos(t), y0, cz + r * math.sin(t)])
             for t in np.linspace(0, 2 * math.pi, n, endpoint=False)]
    ring1 = [p + np.array([0, y1 - y0, 0]) for p in ring0]
    center = np.array([cx, (y0 + y1) / 2, cz])
    for i in range(n):
        j = (i + 1) % n
        faces.append(([ring0[i], ring0[j], ring1[j], ring1[i]], TYRE, center, False))
    outer = ring1 if cy_out > 0 else ring0
    faces.append((outer, TYRE, center, False))
    # Rim: a smaller disc just outside the tyre face.
    off = 0.012 if cy_out > 0 else -0.012
    rim = [np.array([cx + 0.6 * r * math.cos(t), outer[0][1] + off,
                     cz + 0.6 * r * math.sin(t)])
           for t in np.linspace(0, 2 * math.pi, n, endpoint=False)]
    faces.append((rim, RIM, center, False))
    return faces


def build_car():
    faces = []
    body = [(-2.2, 0.30), (2.2, 0.30), (2.27, 0.62), (2.22, 0.82),
            (1.35, 0.96), (-1.65, 0.97), (-2.22, 0.88), (-2.28, 0.60)]
    # Edge order: 0 bottom, 1 front bumper, 2 front upper, 3 bonnet,
    # 4 belt, 5 boot, 6 rear upper, 7 rear bumper.
    body_col = lambda i: TRIM if i in (0,) else RED
    faces += prism(body, -0.88, 0.88, body_col)
    cabin = [(-1.62, 0.97), (1.30, 0.97), (0.62, 1.46), (-1.05, 1.48)]
    # Edge 1 is the windshield, 3 the rear glass; sides are side windows.
    cabin_col = lambda i: GLASS if i in ('side', 1, 3) else (RED if i == 2 else TRIM)
    faces += prism(cabin, -0.78, 0.78, cabin_col)
    for cx in (1.38, -1.38):
        for side in (0.92, -0.92):
            faces += wheel(cx, side, 0.36)
    # Headlights and tail lights: thin plates on the front and back.
    for s in (1, -1):
        # Only the lens face of each lamp (edge 1 of the head lamp profile,
        # edge 3 of the tail lamp) is kept, as a decal: drawn after the body so
        # the panel under it can't cover it, and culled when facing away.
        head = prism([(2.235, 0.66), (2.28, 0.66), (2.25, 0.78), (2.205, 0.78)],
                     s * 0.42, s * 0.78, lambda i: LAMP)
        tail = prism([(-2.27, 0.68), (-2.225, 0.68), (-2.20, 0.82), (-2.245, 0.82)],
                     s * 0.45, s * 0.80, lambda i: TAIL)
        for f, c, center, _ in (head[2 + 1], tail[2 + 3]):
            faces.append((f, c, center, True))
    return faces


CAR = build_car()


def repaint(colour):
    """Swaps the body paint for one of PAINTS."""
    global CAR, RED
    RED = PAINTS[colour]
    CAR = build_car()


def camera(deg):
    th = math.radians(deg)
    rz = np.array([[math.cos(th), -math.sin(th), 0],
                   [math.sin(th), math.cos(th), 0], [0, 0, 1]])
    return rz


def to_camera(p, rz):
    """World -> camera space. Camera looks along +y, tilted down by ELEV."""
    q = rz @ p - np.array([0, 0, TARGET_Z])
    # Camera above the car looking down: tilt the world towards the camera.
    ce, se = math.cos(ELEV), math.sin(ELEV)
    y = q[1] * ce - q[2] * se
    z = q[1] * se + q[2] * ce
    return np.array([q[0], y + CAM_DIST, z])


def project(c, scale=1.0, cx=W / 2, cy=H * 0.55):
    f = FOCAL * scale
    return (cx + f * c[0] / c[1], cy - f * c[2] / c[1])


def shade(color, normal):
    lit = 0.42 + 0.58 * max(0.0, float(normal @ LIGHT))
    spec = max(0.0, float(normal @ np.array([0, -1, 0.35]) / 1.06)) ** 18 * 0.35
    return np.clip(color * lit + spec, 0, 1)


def draw_background(ctx, w, h):
    grad = cairo.LinearGradient(0, 0, 0, h)
    grad.add_color_stop_rgb(0, 0.965, 0.970, 0.980)
    grad.add_color_stop_rgb(0.62, 0.925, 0.933, 0.948)
    grad.add_color_stop_rgb(1, 0.875, 0.885, 0.905)
    ctx.set_source(grad)
    ctx.paint()


def draw_shadow(ctx, rz, scale, cx, cy):
    pts = [project(to_camera(np.array([x, y, 0.0]), rz), scale, cx, cy)
           for x, y in [(-2.5, -1.1), (2.5, -1.1), (2.5, 1.1), (-2.5, 1.1)]]
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    mx, my = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    rx, ry = (max(xs) - min(xs)) / 2, (max(ys) - min(ys)) / 2
    ctx.save()
    ctx.translate(mx, my)
    ctx.scale(rx, max(ry, 1))
    grad = cairo.RadialGradient(0, 0, 0, 0, 0, 1)
    grad.add_color_stop_rgba(0, 0, 0, 0, 0.42)
    grad.add_color_stop_rgba(0.7, 0, 0, 0, 0.18)
    grad.add_color_stop_rgba(1, 0, 0, 0, 0)
    ctx.set_source(grad)
    ctx.arc(0, 0, 1, 0, 2 * math.pi)
    ctx.fill()
    ctx.restore()


def render(ctx, deg, scale=1.0, cx=W / 2, cy=H * 0.55):
    rz = camera(deg)
    draw_shadow(ctx, rz, scale, cx, cy)
    polys = []
    for verts, color, center, decal in CAR:
        cam = [to_camera(v, rz) for v in verts]
        c_center = to_camera(center, rz)
        centroid = np.mean(cam, axis=0)
        # Newell normal, flipped to point away from the part's centre.
        n = np.zeros(3)
        for i in range(len(cam)):
            a, b = cam[i], cam[(i + 1) % len(cam)]
            n += np.array([(a[1] - b[1]) * (a[2] + b[2]),
                           (a[2] - b[2]) * (a[0] + b[0]),
                           (a[0] - b[0]) * (a[1] + b[1])])
        norm = np.linalg.norm(n)
        if norm < 1e-9:
            continue
        n /= norm
        if n @ (centroid - c_center) < 0:
            n = -n
        if n @ (-centroid) <= 0:  # facing away from the camera at the origin
            continue
        polys.append((decal, centroid[1], cam, shade(color, n)))
    for _, _, cam, rgb in sorted(polys, key=lambda p: (p[0], -p[1])):
        pts = [project(c, scale, cx, cy) for c in cam]
        ctx.move_to(*pts[0])
        for p in pts[1:]:
            ctx.line_to(*p)
        ctx.close_path()
        ctx.set_source_rgb(*rgb)
        ctx.fill_preserve()
        ctx.set_line_width(0.6)
        ctx.stroke()


def facing(point_normal, deg):
    rz = camera(deg)
    n = rz @ point_normal
    ce, se = math.cos(ELEV), math.sin(ELEV)
    ny = n[1] * ce - n[2] * se
    return -ny  # > 0 means it faces the camera


DAMAGE = [
    dict(id='rear-bumper', point=[-2.27, -0.55, 0.52], normal=[-1, -0.25, 0],
         title='Scratches on rear bumper', severity='minor', kind='scratch',
         note='Surface scratches about 12 cm long on the right of the rear '
              'bumper. Clear coat only; polishes out.'),
    dict(id='front-door', point=[0.45, 0.885, 0.66], normal=[0, 1, 0],
         title='Dent in front-left door', severity='moderate', kind='dent',
         note='Shallow dent about 4 cm across below the handle. Paint intact; '
              'suitable for paintless dent repair.'),
    dict(id='headlight', point=[2.255, -0.60, 0.72], normal=[1, -0.35, 0],
         title='Cracked right headlight', severity='major', kind='crack',
         note='Crack across the right headlight lens with some moisture '
              'inside. Lens replacement recommended.'),
    dict(id='rear-door', point=[-0.75, -0.885, 0.58], normal=[0, -1, 0],
         title='Scratch on rear-right door', severity='minor', kind='scratch',
         note='Light key scratch about 20 cm long. Through the clear coat in '
              'one spot; touch-up recommended.'),
]

def best_frame(normal):
    scores = [(facing(np.array(normal, float), START_DEG + k * 10), k)
              for k in range(FRAMES)]
    return max(scores)[1]


def draw_damage_mark(ctx, kind, x, y, s):
    """Damage marks on a close-up, centred at (x, y), s = zoom factor."""
    rng = np.random.default_rng(7)
    if kind == 'scratch':
        for i in range(7):
            ctx.set_source_rgba(0.93, 0.90, 0.88, 0.85)
            ctx.set_line_width(rng.uniform(0.8, 2.0) * s / 3)
            ox, oy = rng.uniform(-30, 30) * s / 3, rng.uniform(-18, 18) * s / 3
            ctx.move_to(x + ox - 70 * s / 3, y + oy - 6 * s / 3)
            ctx.curve_to(x + ox - 20 * s / 3, y + oy - 10 * s / 3,
                         x + ox + 20 * s / 3, y + oy + 4 * s / 3,
                         x + ox + 75 * s / 3, y + oy + 10 * s / 3)
            ctx.stroke()
    elif kind == 'dent':
        r = 55 * s / 3
        grad = cairo.RadialGradient(x - r * 0.2, y - r * 0.2, r * 0.1, x, y, r)
        grad.add_color_stop_rgba(0, 0, 0, 0, 0.42)
        grad.add_color_stop_rgba(0.6, 0, 0, 0, 0.18)
        grad.add_color_stop_rgba(1, 1, 1, 1, 0.0)
        ctx.set_source(grad)
        ctx.save()
        ctx.translate(x, y)
        ctx.scale(1.3, 0.8)
        ctx.translate(-x, -y)
        ctx.arc(x, y, r, 0, 2 * math.pi)
        ctx.fill()
        ctx.restore()
        ctx.set_source_rgba(1, 1, 1, 0.35)
        ctx.set_line_width(2 * s / 3)
        ctx.arc(x + r * 0.2, y + r * 0.15, r * 0.75, math.pi * 1.1, math.pi * 1.7)
        ctx.stroke()
    else:
        ctx.set_source_rgba(0.25, 0.25, 0.28, 0.9)
        for _ in range(4):
            px, py = x - 60 * s / 3, y + rng.uniform(-20, 20) * s / 3
            ctx.move_to(px, py)
            ctx.set_line_width(rng.uniform(1.2, 2.4) * s / 3)
            for _ in range(9):
                px += rng.uniform(10, 18) * s / 3
                py += rng.uniform(-9, 9) * s / 3
                ctx.line_to(px, py)
            ctx.stroke()


def render_frame(path, deg):
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H)
    ctx = cairo.Context(surf)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)
    draw_background(ctx, W, H)
    render(ctx, deg)
    surf.write_to_png(str(path))


def render_closeup(path, d, deg, x, y):
    """The same view 3x larger, centred on the damage, with its marks."""
    zoom = 3.0
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, 800, 600)
    ctx = cairo.Context(surf)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)
    draw_background(ctx, 800, 600)
    cx = 400 - (x - W / 2) * zoom
    cy = 300 - (y - H * 0.55) * zoom
    render(ctx, deg, scale=zoom, cx=cx, cy=cy)
    draw_damage_mark(ctx, d['kind'], 400, 300, zoom)
    surf.write_to_png(str(path))


def main(out):
    out = Path(out)
    hotspots = {}
    for d in DAMAGE:
        k = best_frame(d['normal'])
        deg = START_DEG + k * 10
        x, y = project(to_camera(np.array(d['point']), camera(deg)))
        hotspots[d['id']] = dict(
            id=d['id'], frame=k, x=round(x / W, 4), y=round(y / H, 4),
            title=d['title'], note=d['note'], severity=d['severity'],
            px=x, py=y, deg=deg)
    for colour in PAINTS:
        repaint(colour)
        folder = out / colour
        folder.mkdir(parents=True, exist_ok=True)
        for k in range(FRAMES):
            render_frame(folder / f'frame_{k:02d}.png', START_DEG + k * 10)
        for d in DAMAGE:
            h = hotspots[d['id']]
            render_closeup(folder / f'closeup_{d["id"]}.png', d, h['deg'],
                           h['px'], h['py'])
    clean = {k: {f: v[f] for f in ('id', 'frame', 'x', 'y', 'title', 'note',
                                    'severity')} for k, v in hotspots.items()}
    (out / 'hotspots.json').write_text(json.dumps(clean, indent=2))
    print(json.dumps(clean, indent=2))


if __name__ == '__main__':
    main(sys.argv[1])
