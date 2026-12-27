"""Renders the BidCar demo interior: a stylised right-hand-drive cabin drawn
as a 360-degree panorama from the driver's seat, cut into 12 spin frames
(30 degrees apart), plus the labelled interior shots of the inspection
checklist and an odometer photo for each demo mileage.

Usage: python3 tool/render_demo_interior.py OUT_DIR [mileage ...]
Output: OUT_DIR/frame_NN.png, OUT_DIR/<shot>.png, OUT_DIR/odometer_<km>.png,
OUT_DIR/closeup_door-scuff.png, OUT_DIR/hotspots.json
"""
import json
import math
import sys
from pathlib import Path

import cairocffi as cairo

PANO_W, PANO_H = 3600, 760  # 10 px per degree
PX_PER_DEG = PANO_W / 360
FRAMES = 12
OUT_W, OUT_H = 960, 600
CROP_TOP = 90

DASH = (0.16, 0.17, 0.19)
DASH_HI = (0.25, 0.26, 0.29)
TRIM = (0.30, 0.31, 0.34)
FABRIC = (0.36, 0.33, 0.31)
FABRIC_DARK = (0.27, 0.25, 0.23)
ROOF = (0.84, 0.82, 0.78)


# The panorama's left and right edges meet here, behind the rear-right
# pillar, where nothing straddles the join.
SEAM_DEG = 135


def x_at(deg):
    """Panorama x for a viewing direction; 0 = straight ahead, + = right."""
    return ((deg - SEAM_DEG) % 360) * PX_PER_DEG


def rect(ctx, x, y, w, h, color, r=0):
    ctx.set_source_rgb(*color)
    if r:
        ctx.new_sub_path()
        ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
        ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
        ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
        ctx.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
        ctx.close_path()
    else:
        ctx.rectangle(x, y, w, h)
    ctx.fill()


def vgrad(ctx, x, y, w, h, top, bottom):
    g = cairo.LinearGradient(0, y, 0, y + h)
    g.add_color_stop_rgb(0, *top)
    g.add_color_stop_rgb(1, *bottom)
    ctx.set_source(g)
    ctx.rectangle(x, y, w, h)
    ctx.fill()


def span(ctx, a, b, draw):
    """Calls draw(x0, width) for the panorama span from angle a to b,
    handling the wrap at 180/-180 degrees by drawing twice."""
    x0, x1 = x_at(a), x_at(b)
    if x1 <= x0:
        draw(x0, PANO_W - x0)
        draw(0, x1)
    else:
        draw(x0, x1 - x0)


def outside_view(ctx, a, b, top, bottom, seed):
    def draw(x, w):
        vgrad(ctx, x, top, w, bottom - top, (0.62, 0.78, 0.92), (0.88, 0.92, 0.95))
        # Buildings and trees on the horizon.
        k = seed
        bx = x
        while bx < x + w:
            k = (k * 1103515245 + 12345) % 2 ** 31
            bw = 60 + k % 90
            bh = 40 + (k // 7) % 110
            shade = 0.70 + (k % 13) / 100
            rect(ctx, bx, bottom - bh, min(bw, x + w - bx), bh,
                 (shade, shade * 0.98, shade * 0.95))
            bx += bw + 8
        rect(ctx, x, bottom - 12, w, 12, (0.45, 0.47, 0.45))
    span(ctx, a, b, draw)


def door_panel(ctx, a, b, handle_deg):
    def draw(x, w):
        vgrad(ctx, x, 380, w, PANO_H - 380, TRIM, DASH)
        rect(ctx, x, 470, w, 26, DASH_HI)  # armrest
    span(ctx, a, b, draw)
    hx = x_at(handle_deg)
    rect(ctx, hx - 40, 420, 80, 18, (0.70, 0.71, 0.73), r=8)  # handle
    ctx.set_source_rgb(0.12, 0.12, 0.13)  # speaker
    ctx.arc(hx, 610, 55, 0, 2 * math.pi)
    ctx.fill()
    ctx.set_source_rgb(0.20, 0.20, 0.22)
    for r in (40, 25):
        ctx.arc(hx, 610, r, 0, 2 * math.pi)
        ctx.stroke()


def steering_wheel(ctx, cx, cy, r):
    ctx.set_line_width(r * 0.16)
    ctx.set_source_rgb(0.08, 0.08, 0.09)
    ctx.arc(cx, cy, r, 0, 2 * math.pi)
    ctx.stroke()
    ctx.set_line_width(r * 0.12)
    for ang in (math.pi * 0.05, math.pi * 0.95, math.pi * 1.5):
        ctx.move_to(cx, cy)
        ctx.line_to(cx + r * math.cos(ang), cy - r * math.sin(ang) * -1)
        ctx.stroke()
    ctx.arc(cx, cy, r * 0.28, 0, 2 * math.pi)
    ctx.fill()
    ctx.set_source_rgb(0.65, 0.66, 0.70)
    ctx.arc(cx, cy, r * 0.09, 0, 2 * math.pi)
    ctx.fill()


def dial(ctx, cx, cy, r, needle_deg):
    ctx.set_source_rgb(0.05, 0.05, 0.06)
    ctx.arc(cx, cy, r, 0, 2 * math.pi)
    ctx.fill()
    ctx.set_source_rgb(0.55, 0.57, 0.62)
    ctx.set_line_width(max(1.5, r * 0.04))
    for i in range(11):
        a = math.radians(225 - i * 27)
        ctx.move_to(cx + r * 0.78 * math.cos(a), cy - r * 0.78 * math.sin(a))
        ctx.line_to(cx + r * 0.92 * math.cos(a), cy - r * 0.92 * math.sin(a))
        ctx.stroke()
    a = math.radians(needle_deg)
    ctx.set_source_rgb(0.95, 0.35, 0.20)
    ctx.set_line_width(max(2, r * 0.05))
    ctx.move_to(cx, cy)
    ctx.line_to(cx + r * 0.75 * math.cos(a), cy - r * 0.75 * math.sin(a))
    ctx.stroke()


def infotainment(ctx, x, y, w, h):
    rect(ctx, x - 6, y - 6, w + 12, h + 12, (0.05, 0.05, 0.06), r=10)
    vgrad(ctx, x, y, w, h, (0.10, 0.20, 0.34), (0.06, 0.11, 0.20))
    ctx.set_source_rgba(0.40, 0.75, 0.95, 0.9)
    ctx.set_line_width(max(2, w / 60))
    ctx.move_to(x + w * 0.1, y + h * 0.8)
    ctx.curve_to(x + w * 0.3, y + h * 0.3, x + w * 0.5, y + h * 0.9,
                 x + w * 0.75, y + h * 0.25)
    ctx.stroke()
    ctx.set_source_rgb(0.95, 0.55, 0.15)
    ctx.arc(x + w * 0.75, y + h * 0.25, max(3, w / 40), 0, 2 * math.pi)
    ctx.fill()
    for i in range(4):
        rect(ctx, x + w * (0.08 + i * 0.22), y + h * 0.05, w * 0.16, h * 0.1,
             (0.25, 0.35, 0.50), r=3)


def draw_panorama():
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, PANO_W, PANO_H)
    ctx = cairo.Context(surf)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)
    # Base: roof lining on top, dark trim below, so no gaps show black.
    vgrad(ctx, 0, 0, PANO_W, 170, (0.78, 0.76, 0.72), ROOF)
    vgrad(ctx, 0, 170, PANO_W, PANO_H - 170, TRIM, (0.10, 0.10, 0.11))
    # Windows: windshield ahead, side windows, rear window behind.
    outside_view(ctx, -52, 52, 140, 340, 3)
    outside_view(ctx, 62, 118, 150, 380, 7)
    outside_view(ctx, -118, -62, 150, 380, 11)
    outside_view(ctx, 150, -150, 160, 330, 17)
    # Rear-quarter windows.
    outside_view(ctx, 128, 145, 170, 360, 23)
    outside_view(ctx, -145, -128, 170, 360, 29)
    # Pillars.
    for a, w in ((-57, 10), (57, 10), (123, 8), (-123, 8), (150, 6), (-150, 6)):
        def pillar(x, width, a=a):
            vgrad(ctx, x, 140, width, 260, (0.70, 0.68, 0.64), (0.40, 0.40, 0.42))
        span(ctx, a - w / 2, a + w / 2, pillar)
    # Dashboard ahead.
    def dash(x, w):
        vgrad(ctx, x, 330, w, 150, DASH_HI, DASH)
        vgrad(ctx, x, 480, w, PANO_H - 480, DASH, (0.10, 0.10, 0.11))
    span(ctx, -62, 62, dash)
    for a in (-38, -12, 12):  # air vents
        rect(ctx, x_at(a) - 50, 375, 100, 34, (0.08, 0.08, 0.09), r=6)
        for i in range(4):
            rect(ctx, x_at(a) - 44, 380 + i * 8, 88, 3, (0.22, 0.22, 0.24))
    infotainment(ctx, x_at(0) - 110, 425, 220, 120)
    # Instrument cluster and steering wheel (right-hand drive).
    rect(ctx, x_at(24) - 150, 380, 300, 110, (0.06, 0.06, 0.07), r=40)
    dial(ctx, x_at(24) - 70, 435, 48, 150)
    dial(ctx, x_at(24) + 70, 435, 48, 110)
    steering_wheel(ctx, x_at(24), 560, 165)
    # Centre console and gear lever.
    rect(ctx, x_at(0) - 120, 560, 240, PANO_H - 560, (0.12, 0.12, 0.13))
    rect(ctx, x_at(0) - 14, 600, 28, 90, (0.20, 0.20, 0.22), r=10)
    ctx.set_source_rgb(0.05, 0.05, 0.06)
    ctx.arc(x_at(0), 600, 30, 0, 2 * math.pi)
    ctx.fill()
    # Doors.
    door_panel(ctx, 62, 122, 92)
    door_panel(ctx, -122, -62, -92)
    # Rear seat bench behind, with headrests, and the front passenger seat.
    def bench(x, w):
        vgrad(ctx, x, 360, w, PANO_H - 360, FABRIC, FABRIC_DARK)
    span(ctx, 128, -128, bench)
    for a in (160, 180, 200):
        rect(ctx, x_at(a) - 70, 300, 140, 90, FABRIC, r=26)
    rect(ctx, x_at(-150) - 150, 260, 300, PANO_H - 260, FABRIC_DARK, r=40)
    rect(ctx, x_at(-150) - 85, 200, 170, 100, FABRIC, r=30)
    return surf


def crop(pano, center_deg, path, zoom=1.0, cy=None):
    """A frame looking at center_deg, cut from the panorama."""
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, OUT_W, OUT_H)
    ctx = cairo.Context(surf)
    cx = x_at(center_deg)
    cy = CROP_TOP + OUT_H / (2 * zoom) if cy is None else cy
    for shift in (-PANO_W, 0, PANO_W):  # wrap-around
        ctx.save()
        ctx.translate(OUT_W / 2, OUT_H / 2)
        ctx.scale(zoom, zoom)
        ctx.translate(-(cx + shift), -cy)
        ctx.set_source_surface(pano, 0, 0)
        ctx.paint()
        ctx.restore()
    surf.write_to_png(str(path))


def canvas():
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, OUT_W, OUT_H)
    ctx = cairo.Context(surf)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)
    return surf, ctx


def odometer(path, km):
    surf, ctx = canvas()
    vgrad(ctx, 0, 0, OUT_W, OUT_H, (0.10, 0.10, 0.11), (0.04, 0.04, 0.05))
    dial(ctx, 270, 300, 190, 140)
    dial(ctx, 690, 300, 190, 100)
    rect(ctx, 370, 400, 220, 90, (0.02, 0.03, 0.04), r=12)
    ctx.select_font_face('DejaVu Sans Mono', cairo.FONT_SLANT_NORMAL,
                         cairo.FONT_WEIGHT_BOLD)
    ctx.set_font_size(20)
    ctx.set_source_rgb(0.55, 0.75, 0.95)
    ctx.move_to(390, 432)
    ctx.show_text('ODO')
    ctx.set_font_size(34)
    ctx.set_source_rgb(0.85, 0.93, 1.0)
    text = f'{km:,} km'
    ext = ctx.text_extents(text)
    ctx.move_to(480 - ext[2] / 2, 475)
    ctx.show_text(text)
    surf.write_to_png(str(path))


def front_seats(path):
    surf, ctx = canvas()
    vgrad(ctx, 0, 0, OUT_W, 120, (0.78, 0.76, 0.72), ROOF)
    vgrad(ctx, 0, 120, OUT_W, 160, (0.62, 0.78, 0.92), (0.88, 0.92, 0.95))
    vgrad(ctx, 0, 270, OUT_W, 330, DASH_HI, (0.08, 0.08, 0.09))
    for cx in (260, 700):
        rect(ctx, cx - 150, 250, 300, 380, FABRIC_DARK, r=50)
        rect(ctx, cx - 130, 270, 260, 330, FABRIC, r=44)
        rect(ctx, cx - 75, 150, 150, 110, FABRIC, r=32)
        rect(ctx, cx - 22, 255, 10, 22, (0.6, 0.6, 0.62))
        rect(ctx, cx + 12, 255, 10, 22, (0.6, 0.6, 0.62))
    rect(ctx, 430, 420, 100, 180, (0.12, 0.12, 0.13), r=10)
    surf.write_to_png(str(path))


def roof(path):
    surf, ctx = canvas()
    g = cairo.RadialGradient(480, 260, 40, 480, 300, 620)
    g.add_color_stop_rgb(0, 0.90, 0.88, 0.84)
    g.add_color_stop_rgb(1, 0.66, 0.64, 0.60)
    ctx.set_source(g)
    ctx.paint()
    rect(ctx, 400, 60, 160, 90, (0.80, 0.79, 0.76), r=18)  # dome light
    rect(ctx, 430, 80, 100, 40, (0.97, 0.95, 0.85), r=10)
    for x in (90, 610):  # sun visors
        rect(ctx, x, 470, 260, 110, (0.74, 0.72, 0.68), r=20)
    surf.write_to_png(str(path))


def boot(path, paint=(0.70, 0.11, 0.14)):
    surf, ctx = canvas()
    vgrad(ctx, 0, 0, OUT_W, OUT_H, (0.85, 0.86, 0.88), (0.70, 0.71, 0.74))
    ctx.set_source_rgb(*paint)
    ctx.move_to(40, 120)
    ctx.line_to(920, 120)
    ctx.line_to(880, 560)
    ctx.line_to(80, 560)
    ctx.close_path()
    ctx.fill()
    ctx.set_source_rgb(0.13, 0.13, 0.14)  # boot carpet
    ctx.move_to(150, 200)
    ctx.line_to(810, 200)
    ctx.line_to(780, 500)
    ctx.line_to(180, 500)
    ctx.close_path()
    ctx.fill()
    ctx.set_source_rgb(0.22, 0.22, 0.24)
    ctx.move_to(220, 230)
    ctx.line_to(740, 230)
    ctx.line_to(720, 300)
    ctx.line_to(240, 300)
    ctx.close_path()
    ctx.fill()
    rect(ctx, 440, 380, 80, 20, (0.35, 0.35, 0.38), r=8)  # spare cover handle
    surf.write_to_png(str(path))


def engine_bay(path):
    surf, ctx = canvas()
    vgrad(ctx, 0, 0, OUT_W, OUT_H, (0.20, 0.21, 0.23), (0.08, 0.08, 0.09))
    rect(ctx, 280, 150, 400, 260, (0.30, 0.31, 0.33), r=20)  # engine cover
    rect(ctx, 320, 190, 320, 70, (0.42, 0.43, 0.46), r=12)
    for i in range(4):
        rect(ctx, 340 + i * 75, 290, 50, 80, (0.18, 0.18, 0.20), r=8)
    rect(ctx, 60, 190, 160, 120, (0.10, 0.10, 0.11), r=8)  # battery
    rect(ctx, 80, 170, 30, 24, (0.75, 0.15, 0.15), r=4)
    rect(ctx, 170, 170, 30, 24, (0.15, 0.15, 0.15), r=4)
    rect(ctx, 740, 180, 120, 150, (0.85, 0.82, 0.55), r=16)  # coolant
    rect(ctx, 750, 380, 100, 110, (0.35, 0.55, 0.85), r=16)  # washer fluid
    ctx.set_source_rgb(0.05, 0.05, 0.06)
    ctx.set_line_width(14)
    ctx.move_to(220, 260)
    ctx.curve_to(260, 420, 520, 520, 760, 430)
    ctx.stroke()
    surf.write_to_png(str(path))


def door_scuff(pano, path, hotspot_px, hotspot_py):
    """Close-up of the driver door scuff: the panorama zoomed 3x, marked."""
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, 800, 600)
    ctx = cairo.Context(surf)
    zoom = 3.0
    ctx.save()
    ctx.translate(400, 300)
    ctx.scale(zoom, zoom)
    ctx.translate(-hotspot_px, -hotspot_py)
    ctx.set_source_surface(pano, 0, 0)
    ctx.paint()
    ctx.restore()
    ctx.set_source_rgba(0.85, 0.83, 0.80, 0.8)
    for i in range(6):
        ctx.set_line_width(2 + i % 3)
        ctx.move_to(300 + i * 6, 260 + i * 9)
        ctx.curve_to(360, 250 + i * 10, 440, 290 + i * 6, 510 - i * 4, 300 + i * 8)
        ctx.stroke()
    surf.write_to_png(str(path))


def main(out, mileages):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    pano = draw_panorama()
    for k in range(FRAMES):
        crop(pano, k * 30, out / f'frame_{k:02d}.png')
    # Labelled checklist shots.
    crop(pano, 0, out / 'dashboard.png', zoom=1.0, cy=440)
    crop(pano, 0, out / 'infotainment.png', zoom=3.0, cy=485)
    crop(pano, 180, out / 'rear_seats.png', zoom=1.0, cy=420)
    front_seats(out / 'front_seats.png')
    roof(out / 'roof_lining.png')
    paints = {'red': (0.70, 0.11, 0.14), 'white': (0.90, 0.90, 0.88),
              'blue': (0.12, 0.26, 0.58), 'silver': (0.62, 0.64, 0.67),
              'black': (0.11, 0.11, 0.12)}
    for name, paint in paints.items():
        boot(out / f'boot_{name}.png', paint)
    engine_bay(out / 'engine_bay.png')
    for km in mileages:
        odometer(out / f'odometer_{km}.png', km)
    # A scuff on the driver's door, marked on frame 3 (looking right, 90°).
    frame, deg = 3, 90
    hx, hy = x_at(deg) + 40, 560
    x = 0.5 + (hx - x_at(deg)) / OUT_W
    y = (hy - CROP_TOP) / OUT_H
    door_scuff(pano, out / 'closeup_door-scuff.png', hx, hy)
    hotspot = dict(id='door-scuff', view='interior', frame=frame,
                   x=round(x, 4), y=round(y, 4),
                   title='Scuffs on driver door panel', severity='minor',
                   note='Shoe scuffs on the lower driver door trim. Cosmetic; '
                        'cleans up with trim restorer.')
    (out / 'hotspots.json').write_text(json.dumps([hotspot], indent=2))
    print(json.dumps(hotspot))


if __name__ == '__main__':
    main(sys.argv[1], [int(a) for a in sys.argv[2:]])
