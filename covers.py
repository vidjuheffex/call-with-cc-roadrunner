"""Draw the journal's geometric, two-ink cover illustrations."""

import json
from pathlib import Path
from random import Random

OUTPUT = Path("assets/covers")
INKS = ("#ef4925", "#136c68", "#3756b0", "#e19a14", "#b83f55", "#729145")


def cover(uid):
    """Seed each print by its permanent slug so reordering leaves it intact."""
    rng = Random(uid)
    paper = rng.choice(("#ede6d5", "#e8e5d9", "#f1e5d0"))
    color = rng.choice(INKS)
    x, y, radius = rng.randint(295, 675), rng.randint(235, 370), rng.randint(167, 232)
    turn = rng.randint(-85, 85)
    flip = rng.choice((-1, 1))
    # Interpolate two cubic splines. Reversing the sweep at the controls
    # creates dense folds separated by broad fans of open paper.
    pivot = rng.randint(365, 590)
    waist = rng.randint(165, 455)
    spread = rng.randint(65, 310)
    rise = rng.randint(-245, 135)
    bend = rng.randint(640, 1040)
    twist = rng.randint(-360, 360)
    sweep = rng.randint(350, 1080)
    lift = rng.randint(-220, 200)
    curves = []
    for i in range(79):
        t = i / 78
        path = (
            f"M-320 {rise + t * 900:.1f} "
            f"C{200 + twist * t:.1f} {bend - t * sweep:.1f} {pivot - twist * t:.1f} {rise + t * 950:.1f} "
            f"{655 + twist * (t - 0.5):.1f} {waist + t * spread:.1f} "
            f"S900 {lift - 270 + t * 1080:.1f} 1320 {rise + t * 900:.1f}"
        )
        curves.append(f'<path d="{path}"/>')
    body = (
        f'<circle cx="{x}" cy="{y}" r="{radius}" fill="{color}"/>'
        f'<g transform="translate(480 320) rotate({turn}) scale({flip} 1) translate(-480 -320)" '
        'stroke="#1e211c" stroke-width="2.1" fill="none">'
        + "".join(curves)
        + "</g>"
    )
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 960 640">
    <defs><filter id="noise"><feTurbulence type="fractalNoise" baseFrequency=".63" numOctaves="3" stitchTiles="stitch"/>
    <feColorMatrix type="saturate" values="0"/></filter></defs>
    <rect width="960" height="640" fill="{paper}"/>
    {body}
    <rect width="960" height="640" opacity=".30" filter="url(#noise)" style="mix-blend-mode:multiply"/>
    </svg>"""


def generate(posts):
    """Generate only missing heroes and retire unused illustrations."""
    OUTPUT.mkdir(exist_ok=True)
    current = set()
    for post in posts:
        if post["hero"]:
            continue
        uid = post["uid"]
        path = OUTPUT / f"{uid}.svg"
        path.write_text(cover(uid))
        current.add(path)
    for path in OUTPUT.glob("*.svg"):
        if path not in current:
            path.unlink()


if __name__ == "__main__":
    generate(json.loads(Path(".cache/catalog.json").read_text())["posts"])
