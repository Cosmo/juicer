#!/usr/bin/env python3
"""Draws Juicer/AppIcon.icon: a glass of juice with a straw.

Every outline is made of straight lines and circular arcs that meet at a common tangent, with the
points calculated from the measurements below. Icon Composer adds the glass, so the layers are flat.

Run it from anywhere: python3 Design/make-icon.py
"""
import json
from math import atan2, cos, hypot, sin, sqrt
from pathlib import Path

ICON = Path(__file__).resolve().parent.parent / "Juicer" / "AppIcon.icon"

# Measurements on the 1024 pt canvas.
CENTER = 512
RIM, BOTTOM = 290, 886              # top and bottom of the glass
RIM_WIDTH, BOTTOM_WIDTH = 452, 352
RIM_CORNER, BOTTOM_CORNER = 40, 84
WALL = 34                           # between the glass and the juice, the same on every side
JUICE = 466                         # the juice's surface
JUICE_CORNER = 18
STRAW = (560, 614), (650, 134)      # centres of the straw's round ends; the lower one is behind the juice
STRAW_WIDTH = 60


class Outline:
    """A closed outline that refuses joints with a kink."""

    def __init__(self, x, y):
        self.start = self.at = (x, y)
        self.first = self.heading = None
        self.data = f"M{number(x)} {number(y)}"

    def _join(self, leaving, arriving, end):
        if self.heading is None:
            self.first = leaving
        else:
            check_same(self.heading, leaving)
        self.heading, self.at = arriving, end

    def line(self, x, y):
        dx, dy = x - self.at[0], y - self.at[1]
        length = hypot(dx, dy)
        self._join((dx / length, dy / length), (dx / length, dy / length), (x, y))
        self.data += f"L{number(x)} {number(y)}"

    def arc(self, center, radius, x, y):
        """Clockwise around center."""
        ends = [((px - center[0]) / radius, (py - center[1]) / radius) for px, py in (self.at, (x, y))]
        for end in ends:
            assert abs(hypot(*end) - 1) < 1e-9, "the arc's end isn't on its circle"
        self._join((-ends[0][1], ends[0][0]), (-ends[1][1], ends[1][0]), (x, y))
        self.data += f"A{number(radius)} {number(radius)} 0 0 1 {number(x)} {number(y)}"

    def close(self):
        check_same(self.at, self.start)
        check_same(self.heading, self.first)
        return self.data + "Z"


def check_same(a, b):
    assert hypot(a[0] - b[0], a[1] - b[1]) < 1e-9, f"{a} and {b} don't meet"


def number(value):
    return f"{value:.4f}".rstrip("0").rstrip(".")


def rounded(corners):
    """A convex shape through the corners (x, y, radius), listed clockwise."""
    joints = []
    for i, (x, y, radius) in enumerate(corners):
        sides = [(px - x, py - y) for px, py, _ in (corners[i - 1], corners[(i + 1) % len(corners)])]
        (ax, ay), (bx, by) = [(dx / hypot(dx, dy), dy / hypot(dx, dy)) for dx, dy in sides]
        cosine = ax * bx + ay * by
        reach = radius * sqrt((1 + cosine) / (1 - cosine))      # from the corner to where the arc begins
        depth = radius / sqrt((1 - cosine) / 2)                 # from the corner to the arc's centre
        middle = hypot(ax + bx, ay + by)
        joints.append(((x + ax * reach, y + ay * reach), (x + bx * reach, y + by * reach),
                       (x + (ax + bx) / middle * depth, y + (ay + by) / middle * depth), radius))
    outline = Outline(*joints[0][1])
    for begin, end, center, radius in joints[1:] + joints[:1]:
        outline.line(*begin)
        outline.arc(center, radius, *end)
    return outline.close()


def tapered(top, bottom, inset, top_corner, bottom_corner):
    """The shape of the glass between two heights, with its sides moved in by inset."""
    slope = (RIM_WIDTH - BOTTOM_WIDTH) / 2 / (BOTTOM - RIM)

    def half(y):
        return RIM_WIDTH / 2 - slope * (y - RIM) - inset * sqrt(1 + slope**2)

    return rounded([(CENTER - half(top), top, top_corner), (CENTER + half(top), top, top_corner),
                    (CENTER + half(bottom), bottom, bottom_corner), (CENTER - half(bottom), bottom, bottom_corner)])


def straw():
    (x0, y0), (x1, y1) = STRAW
    radius, angle = STRAW_WIDTH / 2, atan2(y1 - y0, x1 - x0)
    dx, dy = -radius * sin(angle), radius * cos(angle)
    outline = Outline(x0 - dx, y0 - dy)
    outline.line(x1 - dx, y1 - dy)
    outline.arc((x1, y1), radius, x1 + dx, y1 + dy)
    outline.line(x0 + dx, y0 + dy)
    outline.arc((x0, y0), radius, x0 - dx, y0 - dy)
    return outline.close()


def svg(path):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">\n'
            f'  <path d="{path}"/>\n</svg>\n')


def color(rgb, alpha=1):
    return "display-p3:" + ",".join(f"{int(rgb[i:i + 2], 16) / 255:.5f}" for i in (0, 2, 4)) + f",{alpha:.5f}"


def gradient(top, bottom):
    return {"linear-gradient": [color(top), color(bottom)],
            "orientation": {"start": {"x": 0.5, "y": 0}, "stop": {"x": 0.5, "y": 1}}}


# From front to back: outline, opacity of the white, translucency of the glass.
LAYERS = {
    "Juice": (tapered(JUICE, BOTTOM - WALL, WALL, JUICE_CORNER, BOTTOM_CORNER - WALL), 1, 0.1),
    "Glass": (tapered(RIM, BOTTOM, 0, RIM_CORNER, BOTTOM_CORNER), 0.38, 0.5),
    "Straw": (straw(), 1, 0.1),
}


def main():
    assets = ICON / "Assets"
    assets.mkdir(parents=True, exist_ok=True)
    groups = []
    for name, (path, alpha, translucency) in LAYERS.items():
        (assets / f"{name}.svg").write_text(svg(path))
        groups.append({
            "layers": [{"fill": {"solid": color("FFFFFF", alpha)}, "glass": True, "image-name": f"{name}.svg", "name": name}],
            "shadow": {"kind": "neutral", "opacity": 0.5}, "specular": True,
            "translucency": {"enabled": True, "value": translucency}})
    icon = {
        "fill-specializations": [
            {"value": gradient("FF4D8D", "D6005A")},
            {"appearance": "dark", "value": gradient("4A0A2A", "19020D")},
        ],
        "groups": groups,
        "supported-platforms": {"squares": ["macOS"]},
    }
    (ICON / "icon.json").write_text(json.dumps(icon, indent=2) + "\n")


if __name__ == "__main__":
    main()
