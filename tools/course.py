"""The course layout. Players run toward -Z; every stage starts at a checkpoint.

Edit a stage in build(), then run `python tools/build.py`. The build stops if a
jump is too long for a Roblox character.
"""
import colorsys
import math
from dataclasses import dataclass, field

GRAVITY, JUMP_HEIGHT, WALK_SPEED = 196.2, 7.2, 16.0  # Roblox defaults

LAVA = (255, 70, 40)
DARK = (55, 60, 80)


@dataclass
class Part:
    name: str
    size: tuple
    pos: tuple
    color: tuple
    material: str = "SmoothPlastic"
    tag: str = ""
    attrs: dict = field(default_factory=dict)
    cls: str = "Part"
    transparency: float = 0.0
    collide: bool = True
    folder: str = ""


def hue(h):
    return tuple(round(c * 255) for c in colorsys.hsv_to_rgb(h % 1, 0.55, 0.95))


def max_gap(rise):
    """Longest edge-to-edge jump at walking speed, with a 10% safety margin."""
    v = math.sqrt(2 * GRAVITY * JUMP_HEIGHT)
    inside = v * v - 2 * GRAVITY * rise
    return 0 if inside < 0 else 0.9 * WALK_SPEED * (v + math.sqrt(inside)) / GRAVITY


class Course:
    def __init__(self):
        self.parts = []
        self.path = []  # (part, how you reach it), in order
        self.z, self.y, self.stage, self.color = 0.0, 50.0, 0, DARK

    def add(self, *args, **kw):
        part = Part(*args, **kw)
        part.folder = part.folder or f"Stage{self.stage:02d}"
        self.parts.append(part)
        return part

    def plat(self, w, d, gap=5, x=0, dy=0, name="Platform", how="jump", **kw):
        """Add a platform whose near edge is `gap` studs past the last one's far edge."""
        self.y += dy
        self.z -= gap
        color = kw.pop("color", self.color)
        part = self.add(name, (w, 1, d), (x, self.y - 0.5, self.z - d / 2), color, **kw)
        self.z -= d
        self.path.append((part, how))
        return part

    def mover(self, w, d, gap, travel, period, phase=0.0):
        self.plat(w, d, gap, name="Mover", tag="Mover", color=(255, 200, 90),
                  attrs={"MoveX": travel, "Period": period, "Phase": phase})

    def vanish(self, w, d, gap, x=0):
        self.plat(w, d, gap, x, name="Vanish", tag="Vanish", color=(150, 235, 255), material="Glass")

    def spinner(self, z, length, speed):
        self.add("Hub", (4, 3, 4), (0, self.y + 1.5, z), DARK)
        self.add("Spinner", (length, 1, 1), (0, self.y + 1.5, z), LAVA, "Neon",
                 tag="Spinner", attrs={"Speed": speed}, collide=False)

    def checkpoint(self, title, gap=5, dy=0):
        self.stage += 1
        self.color = hue(0.36 + self.stage * 0.09)
        self.plat(14, 12, gap, dy=dy, name=f"Checkpoint{self.stage:02d}", cls="SpawnLocation",
                  folder="Checkpoints", color=(110, 240, 140), material="Neon",
                  attrs={"Stage": self.stage, "Title": title})


def build():
    c = Course()

    # Start area: a big pad with the first checkpoint on top of it
    pad = c.add("StartPad", (32, 1, 32), (0, c.y - 1.5, -6), DARK, "Slate", folder="Course")
    c.add("Leaderboard", (1, 17, 24), (-15.5, c.y + 7.5, -6), DARK, folder="Course")
    c.checkpoint("Warm Up", gap=0)
    c.path = [(pad, "start")]
    c.z = -22

    for x in (0, 3, -3, 3, 0):
        c.plat(8, 8, 5, x=x, dy=1)

    c.checkpoint("Balance Beams")
    c.plat(2, 20, 4)
    c.plat(1.5, 16, 4, x=3)
    c.plat(1.5, 16, 4, x=-1)
    c.plat(1, 14, 4)

    c.checkpoint("Lava Hop")
    floor = c.plat(14, 56, 0, how="walk")
    near = floor.pos[2] + 28
    for i, depth in enumerate((2, 3, 3, 4, 4)):
        c.add("Lava", (14, 0.8, depth), (0, c.y + 0.4, near - 8 - i * 10), LAVA, "Neon", tag="Lava")

    c.checkpoint("Zigzag Climb")
    for i in range(8):
        c.plat(6, 6, 4, x=5 if i % 2 else -5, dy=4)

    c.checkpoint("Don't Stop", dy=2)
    for x in (0, 3, 0, -3, 0, 3, 0):
        c.vanish(6, 6, 6, x=x)

    c.checkpoint("Sweepers")
    floor = c.plat(24, 78, 0, how="walk")
    for i, speed in enumerate((1.3, -1.6, 1.9)):
        c.spinner(floor.pos[2] + 26 - i * 26, 22, speed)

    c.checkpoint("Moving Day")
    c.mover(9, 9, 5, travel=9, period=6)
    c.plat(6, 6, 5)
    c.mover(8, 8, 5, travel=10, period=6)
    c.mover(8, 8, 5, travel=10, period=6, phase=0.5)
    c.plat(6, 6, 5)

    c.checkpoint("Tower Climb")
    for height, gap in ((24, 0), (20, 4)):
        base = c.y
        c.plat(12, 10, gap, how="jump" if gap else "walk")
        c.add("Ladder", (2, height, 2), (0, base + height / 2, c.z + 1), (230, 230, 240), "Metal", cls="TrussPart")
        c.plat(12, 6, 0, dy=height, name="TowerTop", how="climb")
        c.add("Wall", (12, height + 8, 5), (0, base + height / 2 - 5, c.z + 3), c.color, "Slate")

    c.checkpoint("Laser Hall")
    floor = c.plat(12, 60, 0, how="walk")
    for i in range(5):
        c.add("Laser", (12, 10, 0.6), (0, c.y + 5, floor.pos[2] + 22 - i * 11), (255, 40, 90), "Neon", tag="Laser",
              attrs={"OnTime": 1.2, "OffTime": 1.7, "Phase": (i * 0.4) % 1}, collide=False, transparency=0.25)

    c.checkpoint("The Gauntlet")
    for x in (2, -2, 2, 0):
        c.plat(4, 4, 5, x=x, dy=2)
    c.vanish(5, 5, 6)
    c.vanish(5, 5, 6, x=2)
    c.plat(5, 5, 6)  # somewhere solid to wait for the mover
    c.mover(8, 8, 5, travel=9, period=5)
    c.plat(3, 16, 5)
    c.plat(26, 26, 5, name="Finish", folder="Course", color=(255, 205, 70), material="Neon")

    check(c)
    return c


def check(c):
    """Stop the build if any jump on the path is impossible."""
    problems = []
    for (a, _), (b, how) in zip(c.path, c.path[1:]):
        if how == "climb":
            continue
        dx = max(0, abs(a.pos[0] - b.pos[0]) - (a.size[0] + b.size[0]) / 2)
        dz = max(0, abs(a.pos[2] - b.pos[2]) - (a.size[2] + b.size[2]) / 2)
        rise = b.pos[1] - a.pos[1]  # every platform is 1 stud thick
        gap = math.hypot(dx, dz)
        if gap > max_gap(rise):
            problems.append(f"{a.name} -> {b.name} at z={b.pos[2]:.0f}: gap {gap:.1f}, limit {max_gap(rise):.1f}")
    if problems:
        raise SystemExit("Impossible jumps:\n  " + "\n  ".join(problems))
