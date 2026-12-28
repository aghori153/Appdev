"""Renders BidCar's small flat illustrations (onboarding, empty states,
success screens) into assets/illustrations/.

One style for all of them: rounded shapes, BidCar blue with amber and green
accents, and a soft translucent blob behind, so they sit well on both the
light and the dark theme.

    python3 tool/render_illustrations.py
"""

import math
import os

import cairocffi as cairo

W, H = 720, 540  # 3x of the 240 x 180 they are shown at.
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'illustrations')

BLUE = (0x24 / 255, 0x53 / 255, 0xFF / 255)
BLUE_DARK = (0x16 / 255, 0x35 / 255, 0xB8 / 255)
BLUE_LIGHT = (0x8F / 255, 0xA8 / 255, 0xFF / 255)
AMBER = (1.0, 0x8A / 255, 0.0)
GREEN = (0x12 / 255, 0xB7 / 255, 0x6A / 255)
WHITE = (1, 1, 1)
GLASS = (0xCF / 255, 0xDB / 255, 0xFF / 255)
TYRE = (0x1F / 255, 0x26 / 255, 0x37 / 255)
HUB = (0xC9 / 255, 0xCF / 255, 0xDB / 255)


def surface():
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    c = cairo.Context(s)
    c.set_antialias(cairo.ANTIALIAS_BEST)
    return s, c


def blob(c, cx=W / 2, cy=H / 2 + 10, r=230):
    """A soft, slightly wobbly round backdrop."""
    c.save()
    c.set_source_rgba(*BLUE, 0.12)
    c.move_to(cx + r, cy)
    for i in range(1, 361, 4):
        a = math.radians(i)
        rr = r * (1 + 0.05 * math.sin(3 * a) + 0.03 * math.cos(5 * a))
        c.line_to(cx + rr * math.cos(a), cy + rr * 0.82 * math.sin(a))
    c.close_path()
    c.fill()
    c.restore()


def rrect(c, x, y, w, h, r):
    c.new_sub_path()
    c.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    c.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    c.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    c.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    c.close_path()


def car(c, cx, cy, s=1.0, body=BLUE):
    """A friendly side-view hatchback centred on (cx, cy)."""
    c.save()
    c.translate(cx, cy)
    c.scale(s, s)
    # Shadow.
    c.set_source_rgba(0, 0, 0, 0.12)
    c.save()
    c.scale(1, 0.18)
    c.arc(0, 330, 170, 0, 2 * math.pi)
    c.fill()
    c.restore()
    # Body.
    c.set_source_rgb(*body)
    c.move_to(-175, 40)
    c.curve_to(-180, 0, -165, -15, -130, -20)
    c.line_to(-80, -28)
    c.curve_to(-55, -70, -20, -78, 30, -78)
    c.curve_to(70, -78, 95, -60, 120, -28)
    c.curve_to(165, -22, 180, -5, 178, 40)
    c.close_path()
    c.fill()
    # Windows.
    c.set_source_rgb(*GLASS)
    c.move_to(-62, -30)
    c.curve_to(-42, -62, -18, -66, 18, -66)
    c.line_to(18, -30)
    c.close_path()
    c.fill()
    c.move_to(30, -66)
    c.curve_to(62, -66, 82, -54, 102, -30)
    c.line_to(30, -30)
    c.close_path()
    c.fill()
    # Door line and lights.
    c.set_source_rgba(1, 1, 1, 0.35)
    c.set_line_width(3)
    c.move_to(24, -28)
    c.line_to(24, 38)
    c.stroke()
    c.set_source_rgb(*AMBER)
    rrect(c, 160, -6, 16, 12, 5)
    c.fill()
    c.set_source_rgb(1, 0.3, 0.3)
    rrect(c, -176, -4, 12, 12, 4)
    c.fill()
    # Wheels.
    for x in (-105, 110):
        c.set_source_rgb(*TYRE)
        c.arc(x, 42, 36, 0, 2 * math.pi)
        c.fill()
        c.set_source_rgb(*HUB)
        c.arc(x, 42, 16, 0, 2 * math.pi)
        c.fill()
    c.restore()


def badge(c, x, y, r, colour, mark='check'):
    c.save()
    c.set_source_rgb(*WHITE)
    c.arc(x, y, r + 6, 0, 2 * math.pi)
    c.fill()
    c.set_source_rgb(*colour)
    c.arc(x, y, r, 0, 2 * math.pi)
    c.fill()
    c.set_source_rgb(*WHITE)
    c.set_line_width(r * 0.22)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    if mark == 'check':
        c.move_to(x - r * 0.42, y + r * 0.02)
        c.line_to(x - r * 0.1, y + r * 0.34)
        c.line_to(x + r * 0.45, y - r * 0.3)
        c.stroke()
    elif mark == 'plus':
        c.move_to(x - r * 0.4, y)
        c.line_to(x + r * 0.4, y)
        c.move_to(x, y - r * 0.4)
        c.line_to(x, y + r * 0.4)
        c.stroke()
    c.restore()


def number(c, x, y, r, n, colour=BLUE):
    c.save()
    c.set_source_rgb(*colour)
    c.arc(x, y, r, 0, 2 * math.pi)
    c.fill()
    c.set_source_rgb(*WHITE)
    c.select_font_face('DejaVu Sans', cairo.FONT_SLANT_NORMAL,
                       cairo.FONT_WEIGHT_BOLD)
    c.set_font_size(r * 1.2)
    x_bearing, y_bearing, width, height, _, _ = c.text_extents(str(n))
    c.move_to(x - width / 2 - x_bearing, y - height / 2 - y_bearing)
    c.show_text(str(n))
    c.restore()


def arrow_arc(c, cx, cy, rx, ry, start, end, colour, width=12):
    """An elliptical arc with an arrow head at its end (degrees)."""
    c.save()
    c.set_source_rgb(*colour)
    c.set_line_width(width)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.save()
    c.translate(cx, cy)
    c.scale(rx, ry)
    c.arc(0, 0, 1, math.radians(start), math.radians(end))
    c.restore()
    c.stroke()
    a = math.radians(end)
    px, py = cx + rx * math.cos(a), cy + ry * math.sin(a)
    tx, ty = -rx * math.sin(a), ry * math.cos(a)  # Tangent.
    ln = math.hypot(tx, ty)
    tx, ty = tx / ln, ty / ln
    nx, ny = -ty, tx
    size = width * 2.4
    c.move_to(px + tx * size, py + ty * size)
    c.line_to(px + nx * size * 0.8, py + ny * size * 0.8)
    c.line_to(px - nx * size * 0.8, py - ny * size * 0.8)
    c.close_path()
    c.fill()
    c.restore()


def sparkle(c, x, y, r, colour):
    c.save()
    c.set_source_rgb(*colour)
    c.move_to(x, y - r)
    c.curve_to(x + r * 0.15, y - r * 0.15, x + r * 0.15, y - r * 0.15, x + r, y)
    c.curve_to(x + r * 0.15, y + r * 0.15, x + r * 0.15, y + r * 0.15, x, y + r)
    c.curve_to(x - r * 0.15, y + r * 0.15, x - r * 0.15, y + r * 0.15, x - r, y)
    c.curve_to(x - r * 0.15, y - r * 0.15, x - r * 0.15, y - r * 0.15, x, y - r)
    c.fill()
    c.restore()


def intro_inspect():
    s, c = surface()
    blob(c)
    arrow_arc(c, W / 2, H / 2 + 30, 270, 150, 200, 330, BLUE_LIGHT)
    arrow_arc(c, W / 2, H / 2 + 30, 270, 150, 20, 150, BLUE_LIGHT)
    car(c, W / 2, H / 2 + 40, 1.15)
    badge(c, W / 2 + 190, H / 2 - 110, 42, GREEN)
    sparkle(c, 150, 120, 18, AMBER)
    return s


def intro_offer():
    s, c = surface()
    blob(c)
    # A shield: the deposit protects the seller.
    c.save()
    c.translate(W / 2 - 70, H / 2 + 10)
    c.set_source_rgb(*BLUE)
    c.move_to(0, -150)
    c.curve_to(60, -120, 110, -115, 130, -115)
    c.curve_to(130, 10, 90, 90, 0, 140)
    c.curve_to(-90, 90, -130, 10, -130, -115)
    c.curve_to(-110, -115, -60, -120, 0, -150)
    c.fill()
    c.set_source_rgb(*BLUE_DARK)
    c.move_to(0, -150)
    c.curve_to(60, -120, 110, -115, 130, -115)
    c.curve_to(130, 10, 90, 90, 0, 140)
    c.close_path()
    c.fill()
    c.restore()
    badge(c, W / 2 - 70, H / 2, 46, GREEN)
    # A price tag: the offer.
    c.save()
    c.translate(W / 2 + 120, H / 2 + 40)
    c.rotate(math.radians(-20))
    c.set_source_rgb(*AMBER)
    c.move_to(-70, -55)
    c.line_to(60, -55)
    c.line_to(110, 0)
    c.line_to(60, 55)
    c.line_to(-70, 55)
    c.close_path()
    c.fill()
    c.set_source_rgb(*WHITE)
    c.arc(62, 0, 12, 0, 2 * math.pi)
    c.fill()
    c.set_source_rgba(1, 1, 1, 0.85)
    for i, w in enumerate((90, 60)):
        rrect(c, -50, -22 + i * 30, w, 14, 7)
        c.fill()
    c.restore()
    sparkle(c, 560, 110, 16, BLUE_LIGHT)
    return s


def intro_group():
    s, c = surface()
    blob(c)
    cards = [(-150, 30, 2, BLUE_LIGHT), (150, 30, 3, BLUE_LIGHT),
             (0, -10, 1, BLUE)]
    for dx, dy, n, body in cards:
        x, y = W / 2 + dx, H / 2 + dy
        c.save()
        c.set_source_rgba(0, 0, 0, 0.10)
        rrect(c, x - 118, y - 88, 236, 196, 28)
        c.fill()
        c.set_source_rgb(*WHITE)
        rrect(c, x - 120, y - 95, 240, 196, 28)
        c.fill()
        c.restore()
        car(c, x, y + 10, 0.52, body)
        number(c, x - 88, y - 62, 26, n, BLUE if n == 1 else BLUE_LIGHT)
    # Trophy over the first choice.
    x, y = W / 2 + 70, H / 2 - 130
    c.save()
    c.set_source_rgb(*AMBER)
    c.move_to(x - 34, y - 30)
    c.line_to(x + 34, y - 30)
    c.curve_to(x + 34, y + 10, x + 14, y + 22, x, y + 22)
    c.curve_to(x - 14, y + 22, x - 34, y + 10, x - 34, y - 30)
    c.fill()
    rrect(c, x - 8, y + 18, 16, 20, 3)
    c.fill()
    rrect(c, x - 26, y + 36, 52, 12, 5)
    c.fill()
    c.set_line_width(7)
    c.arc(x - 34, y - 12, 14, math.pi / 2, 3 * math.pi / 2)
    c.stroke()
    c.arc(x + 34, y - 12, 14, -math.pi / 2, math.pi / 2)
    c.stroke()
    c.restore()
    return s


def empty_offers():
    s, c = surface()
    blob(c)
    car(c, W / 2 - 30, H / 2 + 60, 0.95, BLUE_LIGHT)
    # Magnifier.
    x, y = W / 2 + 110, H / 2 - 40
    c.save()
    c.set_source_rgba(1, 1, 1, 0.6)
    c.arc(x, y, 80, 0, 2 * math.pi)
    c.fill()
    c.set_source_rgb(*BLUE)
    c.set_line_width(22)
    c.arc(x, y, 80, 0, 2 * math.pi)
    c.stroke()
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.set_line_width(30)
    c.move_to(x + 62, y + 62)
    c.line_to(x + 130, y + 130)
    c.stroke()
    c.restore()
    sparkle(c, 150, 140, 18, AMBER)
    return s


def empty_activity():
    s, c = surface()
    blob(c)
    x, y = W / 2, H / 2 + 10
    c.save()
    c.set_source_rgb(*BLUE)
    c.move_to(x - 120, y + 80)
    c.curve_to(x - 90, y + 40, x - 95, y - 10, x - 90, y - 50)
    c.curve_to(x - 80, y - 130, x + 80, y - 130, x + 90, y - 50)
    c.curve_to(x + 95, y - 10, x + 90, y + 40, x + 120, y + 80)
    c.close_path()
    c.fill()
    c.set_source_rgb(*BLUE_DARK)
    rrect(c, x - 130, y + 72, 260, 26, 13)
    c.fill()
    c.arc(x, y + 112, 26, 0, 2 * math.pi)
    c.fill()
    c.set_source_rgb(*BLUE)
    c.arc(x, y - 132, 16, 0, 2 * math.pi)
    c.fill()
    c.restore()
    # "Zzz": nothing yet.
    for i, (dx, dy, r) in enumerate(((150, -100, 14), (195, -150, 10),
                                     (230, -190, 7))):
        c.set_source_rgba(*BLUE_LIGHT, 1 - i * 0.2)
        c.arc(x + dx, y + dy, r, 0, 2 * math.pi)
        c.fill()
    return s


def empty_listings():
    s, c = surface()
    blob(c)
    car(c, W / 2, H / 2 + 50, 1.05, BLUE_LIGHT)
    badge(c, W / 2 + 175, H / 2 - 90, 44, BLUE, mark='plus')
    sparkle(c, 170, 130, 16, AMBER)
    return s


def success():
    s, c = surface()
    blob(c)
    # Confetti.
    for i in range(26):
        a = i * 2.39996
        r = 150 + (i * 37) % 120
        x = W / 2 + r * math.cos(a)
        y = H / 2 - 40 + r * 0.7 * math.sin(a)
        c.save()
        c.translate(x, y)
        c.rotate(a)
        c.set_source_rgb(*(AMBER, GREEN, BLUE, BLUE_LIGHT)[i % 4])
        rrect(c, -9, -4, 18, 8, 3)
        c.fill()
        c.restore()
    car(c, W / 2, H / 2 + 60, 1.05)
    badge(c, W / 2, H / 2 - 120, 52, GREEN)
    return s


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, draw in [
        ('intro_inspect', intro_inspect),
        ('intro_offer', intro_offer),
        ('intro_group', intro_group),
        ('empty_offers', empty_offers),
        ('empty_activity', empty_activity),
        ('empty_listings', empty_listings),
        ('success', success),
    ]:
        draw().write_to_png(os.path.join(OUT, f'{name}.png'))
        print('wrote', name)


if __name__ == '__main__':
    main()
