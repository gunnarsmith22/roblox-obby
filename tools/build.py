"""Builds Obby.rbxlx (a Roblox Studio place file) from src/ and tools/course.py.

    python tools/build.py             build Obby.rbxlx
    python tools/build.py --test      build build/ObbyTest.rbxlx, with the self-test added
    python tools/build.py --bot       build build/ObbyBot.rbxlx, with a bot that plays the course

A rebuild replaces Obby.rbxlx, including anything changed by hand in Studio,
so the previous file is kept as build/Obby.previous.rbxlx.
"""
import base64
import shutil
import struct
import sys
from pathlib import Path
from xml.sax.saxutils import escape, quoteattr

sys.dont_write_bytecode = True
import course

ROOT = Path(__file__).resolve().parent.parent
MATERIALS = {"SmoothPlastic": 272, "Neon": 288, "Slate": 800, "Metal": 1088, "Glass": 1568}
item_count = 0


def item(cls, name, props=(), children=()):
    global item_count
    item_count += 1
    return (f'<Item class="{cls}" referent="RBX{item_count}"><Properties><string name="Name">{escape(name)}</string>'
            f"{''.join(props)}</Properties>{''.join(children)}</Item>\n")


def prop(kind, name, value):
    if isinstance(value, bool):
        value = str(value).lower()
    return f"<{kind} name={quoteattr(name)}>{value}</{kind}>"


def xyz(v):
    return f"<X>{v[0]}</X><Y>{v[1]}</Y><Z>{v[2]}</Z>"


def cframe(v):
    rotation = "".join(f"<R{r}{c}>{int(r == c)}</R{r}{c}>" for r in range(3) for c in range(3))
    return prop("CoordinateFrame", "CFrame", xyz(v) + rotation)


def attributes(attrs):
    """Roblox's binary attribute format: a count, then each name, type and value."""
    out = struct.pack("<I", len(attrs))
    for key, value in attrs.items():
        out += struct.pack("<I", len(key)) + key.encode()
        if isinstance(value, str):
            raw = value.encode()
            out += b"\x02" + struct.pack("<I", len(raw)) + raw
        else:
            out += b"\x06" + struct.pack("<d", value)
    return prop("BinaryString", "AttributesSerialize", base64.b64encode(out).decode())


def part_xml(p):
    r, g, b = p.color
    props = [
        prop("bool", "Anchored", True),
        prop("bool", "CanCollide", p.collide),
        cframe(p.pos),
        prop("Vector3", "size", xyz(p.size)),
        prop("Color3uint8", "Color3uint8", 0xFF000000 | r << 16 | g << 8 | b),
        prop("token", "Material", MATERIALS[p.material]),
        prop("float", "Transparency", p.transparency),
        prop("token", "TopSurface", 0),
        prop("token", "BottomSurface", 0),
    ]
    if p.tag:
        props.append(prop("BinaryString", "Tags", base64.b64encode(p.tag.encode()).decode()))
    if p.attrs:
        props.append(attributes(p.attrs))
    if p.cls == "SpawnLocation":
        props += [prop("bool", "Neutral", True), prop("int", "Duration", 0)]
    return item(p.cls, p.name, props)


def script(path):
    name, *kind = path.name.removesuffix(".luau").split(".")
    cls = {"server": "Script", "client": "LocalScript"}[kind[0]] if kind else "ModuleScript"
    source = path.read_text(encoding="utf-8").replace("]]>", "]]]]><![CDATA[>")
    return item(cls, name, [f'<ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>'])


def scripts(folder):
    return [script(p) for p in sorted((ROOT / folder).glob("*.luau"))]


def build(mode=""):
    c = course.build()
    if mode == "Bot":
        for i, (p, how) in enumerate(c.path, 1):
            p.attrs = {**p.attrs, "Order": i, "How": how}
    folders = {}
    for p in c.parts:
        folders.setdefault(p.folder, []).append(part_xml(p))
    top = folders.pop("Course")
    course_xml = item("Folder", "Course", children=top + [item("Folder", k, children=v) for k, v in folders.items()])

    server, client = scripts("src/server"), scripts("src/client")
    if mode == "Test":
        server.append(script(ROOT / "tests/SelfTest.server.luau"))
    if mode == "Bot":
        client.append(script(ROOT / "tests/Bot.client.luau"))

    services = [
        item("Workspace", "Workspace", [prop("bool", "StreamingEnabled", False)], [course_xml]),
        item("Players", "Players", [prop("bool", "CharacterAutoLoads", False)]),
        item("Lighting", "Lighting", [
            prop("token", "Technology", 3),  # ShadowMap
            prop("float", "Brightness", 2.5),
            prop("bool", "GlobalShadows", True),
            prop("string", "TimeOfDay", "14:30:00"),
            prop("Color3", "OutdoorAmbient", "<R>0.5</R><G>0.52</G><B>0.6</B>"),
        ], [
            item("Atmosphere", "Atmosphere", [prop("float", "Density", 0.25), prop("float", "Haze", 1)]),
            item("Sky", "Sky"),
        ]),
        item("ReplicatedStorage", "ReplicatedStorage", children=[
            item("Folder", "Shared", children=scripts("src/shared")),
            item("Folder", "Remotes", children=[
                item("RemoteEvent", name) for name in ("RestartRun", "RunFinished", "HitSpinner")]),
        ]),
        item("ServerScriptService", "ServerScriptService", children=[item("Folder", "Server", children=server)]),
        item("StarterPlayer", "StarterPlayer", [
            prop("bool", "CharacterUseJumpPower", False),
            prop("float", "CharacterJumpHeight", course.JUMP_HEIGHT),
            prop("float", "CharacterWalkSpeed", course.WALK_SPEED),
        ], [item("StarterPlayerScripts", "StarterPlayerScripts", children=client)]),
    ]

    (ROOT / "build").mkdir(exist_ok=True)
    out = ROOT / (f"build/Obby{mode}.rbxlx" if mode else "Obby.rbxlx")
    if out.exists() and not mode:
        shutil.copy2(out, ROOT / "build/Obby.previous.rbxlx")
    out.write_text('<roblox version="4">\n' + "".join(services) + "</roblox>\n", encoding="utf-8", newline="\n")
    print(f"Built {out} ({c.stage} stages, {len(c.parts)} parts, {len(c.path) - 1} steps checked)")


if __name__ == "__main__":
    build("Test" if "--test" in sys.argv else "Bot" if "--bot" in sys.argv else "")
