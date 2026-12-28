#!/usr/bin/env python3
"""Draws every sprite in art/pixel/. No dependencies.

    python3 tools/make_pixel_art.py [output_dir]

Running it overwrites the PNGs: if you retouch one by hand (LibreSprite...),
remove its save() line here.
"""
import os
import struct
import sys
import zlib

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "art", "pixel")
INK = "#2b2137"


def rgba(color):
    color = color.lstrip("#")
    return tuple(int(color[i:i + 2], 16) for i in range(0, len(color), 2)) + ((255,) if len(color) == 6 else ())


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = [[(0, 0, 0, 0)] * w for _ in range(h)]

    def dot(self, x, y, color):
        if not (0 <= x < self.w and 0 <= y < self.h):
            return
        r, g, b, a = rgba(color) if isinstance(color, str) else color
        if a == 0:
            return
        R, G, B, A = self.px[y][x]
        if a == 255 or A == 0:
            self.px[y][x] = (r, g, b, a)
        else:
            t = a / 255
            self.px[y][x] = (round(r * t + R * (1 - t)), round(g * t + G * (1 - t)), round(b * t + B * (1 - t)), max(a, A))

    def rect(self, x, y, w, h, color):
        for j in range(y, y + h):
            for i in range(x, x + w):
                self.dot(i, j, color)

    def box(self, x, y, w, h, fill, light=None, dark=None, ink=INK, round_=True):
        """Outlined block, lit from the top left."""
        self.rect(x, y, w, h, ink)
        self.rect(x + 1, y + 1, w - 2, h - 2, fill)
        if dark:
            self.rect(x + 1, y + h - 2, w - 2, 1, dark)
            self.rect(x + w - 2, y + 1, 1, h - 2, dark)
        if light:
            self.rect(x + 1, y + 1, w - 2, 1, light)
            self.rect(x + 1, y + 1, 1, h - 3, light)
        if round_:
            for cx, cy in ((x, y), (x + w - 1, y), (x, y + h - 1), (x + w - 1, y + h - 1)):
                if 0 <= cx < self.w and 0 <= cy < self.h:
                    self.px[cy][cx] = (0, 0, 0, 0)

    def art(self, x, y, rows, palette):
        for j, row in enumerate(rows):
            for i, key in enumerate(row):
                if key != ".":
                    self.dot(x + i, y + j, palette[key])

    def paste(self, other, x, y, flip=False):
        for j in range(other.h):
            for i in range(other.w):
                self.dot(x + (other.w - 1 - i if flip else i), y + j, other.px[j][i])

    def save(self, name, scale=1):
        raw = b"".join(
            (b"\0" + b"".join(bytes(p) * scale for p in row)) * scale for row in self.px)
        def chunk(tag, data):
            return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
        os.makedirs(OUT, exist_ok=True)
        with open(os.path.join(OUT, name + ".png"), "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", self.w * scale, self.h * scale, 8, 6, 0, 0, 0))
                    + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


# --- Characters: 16x24 cells; columns idle / step / step, rows down / up / left ---

HEAD_DOWN = """
....oooooooo....
..oohhhHHhhhoo..
.ohhhHHHHhhhhho.
.ohhHHhhhhhhhho.
ohhhhhhhhhhhhhho
ohhhhhshhshhhhho
ohhshsssssshshho
.ohsssssssssSho.
.ossewssssweSso.
.ossewssssweSso.
.oSssssssssssSo.
..oSsssmmsssSo..
...ooSSSSSSoo...
""".split()
HEAD_UP = """
....oooooooo....
..oohhhHHhhhoo..
.ohhhHHHHhhhhho.
.ohhHHhhhhhhhho.
ohhhhhhhhhhhhhho
ohhhhhhhhhhhhhho
ohhhhhhhhhhhhhho
.ohhhhhhhhhhhho.
.ohhhhhhhhhhhho.
.osDhhhhhhhhDso.
.oSDDhhhhhhDDSo.
..ooDDhDDhDDoo..
...ooSSSSSSoo...
""".split()
HEAD_LEFT = """
....ooooooo.....
..oohhHHHhhoo...
.ohhhHHhhhhhho..
.ohhHhhhhhhhhho.
ohhhhhhhhhhhhho.
ohhhhhhhhhhhhho.
.ohshhshhhhhhho.
.osssssshhhhhho.
.oswessssSshhho.
.oswesssSSshho..
.osssssssssDho..
..omsssssSDDo...
...ooSSSSSoo....
""".split()
CAP_DOWN = """
....oooooooo....
..ookkkKKkkkoo..
.okkkKKKKkkkkko.
.okkKKkkkkkkkko.
okkkkkkkkkkkkkko
oqqqqqqqqqqqqqqo
.oooooooooooooo.
""".split()
CAP_UP = """
....oooooooo....
..ookkkKKkkkoo..
.okkkKKKKkkkkko.
.okkKKkkkkkkkko.
okkkkkkkkkkkkkko
oqqkkkkkkkkkkqqo
ohhqqqooooqqqhho
""".split()
CAP_LEFT = """
....ooooooo.....
..ookkKKKkkoo...
.okkkKKkkkkkko..
.okkKkkkkkkkkko.
okkkkkkkkkkkkko.
qqqqqqqqkkkkkko.
oooooooohhhhhho.
""".split()
BODY_DOWN = """
..oocttttttcoo..
.occcttttttccco.
.ocCcttttttcCco.
.ocCcyyyyyycCco.
.osoCttttttCoso.
""".split()
BODY_UP = """
..ooccccccccoo..
.occcccccccccco.
.ocCccccccccCco.
.ocCccccccccCco.
.osoCccccccCoso.
""".split()
BODY_LEFT = """
....otcccco.....
...otccccccco...
...otcoCccoco...
...oycoCccoco...
...otcossoCco...
""".split()
LEGS = """
..ooppppppppoo..
...opppPPpppo...
...oppPooPppo...
...obbo..obbo...
...oooo..oooo...
""".split()
LEGS_STEP = """
..ooppppppppoo..
...oppPPppppo...
...oppPoobbbo...
...obbo..ooo....
...oooo.........
""".split()
LEGS_LEFT = """
....oppppppo....
....opppPppo....
....oppPppo.....
...obbbbbbo.....
...oooooooo.....
""".split()
LEGS_LEFT_A = """
....oppppppo....
...opppPpppoo...
..obppooPppbo...
..obbo..obbbo...
...oo....ooo....
""".split()
LEGS_LEFT_B = """
....oppppppo....
....oppPPppo....
....oPpppo......
....obbbo.......
....ooooo.......
""".split()


def overlay(head, cap):
    return cap + head[len(cap):] if cap else head


def character(name, palette, cap=False):
    sheet = Canvas(48, 72)
    mirrored = [row[::-1] for row in LEGS_STEP]
    views = [
        (overlay(HEAD_DOWN, cap and CAP_DOWN), BODY_DOWN, (LEGS, LEGS_STEP, mirrored)),
        (overlay(HEAD_UP, cap and CAP_UP), BODY_UP, (LEGS, LEGS_STEP, mirrored)),
        (overlay(HEAD_LEFT, cap and CAP_LEFT), BODY_LEFT, (LEGS_LEFT, LEGS_LEFT_A, LEGS_LEFT_B)),
    ]
    for row, (head, body, legs) in enumerate(views):
        for column in range(3):
            rows = head + body + legs[column]
            assert all(len(r) == 16 for r in rows), [r for r in rows if len(r) != 16]
            x, y = column * 16, row * 24
            sheet.rect(x + 3, y + 21, 10, 3, "#1b142850")
            sheet.rect(x + 2, y + 22, 12, 1, "#1b142850")
            if column: # the body dips while stepping
                rows = rows[:18] + rows[19:]
            sheet.art(x, y + 24 - len(rows) - 1 + (0 if column else 0), rows, palette)
    sheet.save(name)


SKIN = {"o": INK, "w": "#ffffff", "e": "#2b2137", "b": "#5a3a3a"}
character("ramon", SKIN | {
    "h": "#3a2a33", "H": "#67505a", "D": "#2f2029", "s": "#d9976a", "S": "#b87450", "m": "#96503f",
    "c": "#3d68c4", "C": "#2c4a98", "t": "#ffd23f", "y": "#e0453c", "p": "#4d5470", "P": "#383d55"})
character("roomie", SKIN | {
    "h": "#c9803a", "H": "#e8a857", "D": "#a5632b", "s": "#f7c9a0", "S": "#dd9f78", "m": "#b9665a",
    "k": "#5a4a9c", "K": "#8878cc", "q": "#40336f",
    "c": "#43a06b", "C": "#2f7a52", "t": "#5dbd82", "y": "#eef4dc", "p": "#8a7355", "P": "#6d5941"}, cap=True)

# --- Room shell, 288x162 ---

WALL = 42
room = Canvas(288, 162)
for x in range(288):
    room.rect(x, 0, 1, WALL, "#f3e3c0" if x // 8 % 2 else "#ecd8b0")
for x in range(4, 288, 16):
    for y in range(9, 30, 12):
        room.art(x - 1, y + (6 if x // 16 % 2 else 0), [".a.", "aaa", ".a."], {"a": "#e0c594"})
room.rect(0, 0, 288, 3, "#8a5a44")
room.rect(0, 3, 288, 1, "#b98062")
room.rect(0, 4, 288, 2, "#d9c193")
room.rect(0, WALL - 8, 288, 1, "#a06a4c")
room.rect(0, WALL - 7, 288, 6, "#c98f66")
room.rect(0, WALL - 6, 288, 1, "#dfab80")
room.rect(0, WALL - 1, 288, 1, "#6d4436")
PLANK = ["#d8a066", "#d29a60", "#dca66d", "#cf955b"]
for row, y in enumerate(range(WALL, 162, 8)):
    offset = (row * 29) % 48
    for x in range(288):
        plank = (x + offset) // 48
        room.rect(x, y, 1, 8, PLANK[(plank * 7 + row * 3) % 4])
        if (x + offset) % 48 == 0:
            room.rect(x, y, 1, 7, "#b57c49")
            room.dot(x + 2, y + 2, "#b57c49")
            room.dot(x - 2, y + 2, "#b57c49")
        if (x * 5 + row * 17) % 41 < 7:
            room.dot(x, y + 3 + (x // 23) % 3, "#c68c54")
    room.rect(0, y + 7, 288, 1, "#b57c49")
room.rect(0, WALL, 288, 3, "#6d443650")
room.rect(0, WALL, 288, 1, "#6d443650")
# window, with the light it throws on the floor
room.box(98, 8, 40, 25, "#f7f1e3", "#ffffff", "#cbb994")
room.rect(102, 11, 32, 18, INK)
for y in range(12, 28):
    room.rect(103, y, 30, 1, "#7cc8f2" if y < 18 else "#a5dcf7" if y < 23 else "#c9ecfa")
room.art(106, 14, ["..www...", ".wwwwww.", "wwwwwwww"], {"w": "#ffffff"})
room.art(121, 18, ["..www..", "wwwwwww"], {"w": "#f0fbff"})
room.rect(103, 25, 30, 3, "#7cc46b")
for x in range(103, 133, 5):
    room.rect(x, 23, 3, 2, "#5fae5b")
room.rect(117, 12, 2, 16, "#f7f1e3")
room.rect(96, 32, 44, 3, INK)
room.rect(97, 32, 42, 2, "#ffffff")
for side in (0, 1):
    for i, width in enumerate([8, 8, 8, 7, 7, 6, 6, 5, 5, 4, 4, 5, 5, 6, 6, 6, 6, 6, 6, 6]):
        x = 99 if side == 0 else 137 - width
        room.rect(x, 9 + i, width, 1, "#e06a5a")
        for fold in range(2, width, 3):
            room.dot(x + fold, 9 + i, "#b9474a")
room.rect(96, 7, 44, 2, "#8a5a44")
for y in range(66, 100):
    shift = (y - 66) // 2
    room.rect(100 + shift, y, 14, 1, "#fff3b43c")
    room.rect(117 + shift, y, 14, 1, "#fff3b43c")
# door and mat
room.box(255, 5, 26, 38, "#7a4a35", "#96604a", "#5d3629", round_=False)
room.box(258, 8, 20, 35, "#c27f4b", "#dda065", "#9a5f38", round_=False)
for y, h in ((11, 12), (26, 14)):
    room.rect(261, y, 14, h, "#9a5f38")
    room.rect(262, y + 1, 13, h - 1, "#dda065")
    room.rect(262, y + 1, 12, h - 2, "#c98a54")
room.rect(274, 24, 2, 3, "#ffd76a")
room.box(255, 45, 26, 10, "#5f8f73", "#7bb08e", "#477058")
room.rect(258, 48, 20, 1, "#a8d3a5")
room.rect(258, 51, 20, 1, "#a8d3a5")
# "pi" poster: he wants to be a mathematician
room.box(144, 9, 17, 21, "#31496e", "#46638f", "#233552")
room.art(147, 13, ["aaaaaaaaaaa", "aaaaaaaaaaa", "..aa...aa..", "..aa...aa..", "..aa...aa..", "..aa...aa..", ".aa....aaaa", ".aa.....aa."], {"a": "#fff3c4"})
room.rect(148, 24, 9, 1, "#8fb3dd")
room.rect(150, 26, 5, 1, "#8fb3dd")
room.save("room")

# --- Furniture: each sprite stands on its bottom edge ---

NOTE = ["yyyyy", "yiiiy", "yyyyy", "yiiyy", "yyyYY"]
NOTE_COLORS = {"y": "#ffe45e", "Y": "#e0b83a", "i": "#8a6d2f"}
WOOD, WOOD_L, WOOD_D = "#b0703f", "#d1935a", "#84502e"

bed = Canvas(34, 50)
bed.box(0, 0, 34, 14, WOOD, WOOD_L, WOOD_D)
bed.rect(4, 4, 26, 1, WOOD_D)
bed.box(1, 10, 32, 38, "#f4f0ea", "#ffffff", "#c9c3d0")
bed.box(6, 12, 22, 10, "#ffffff", "#ffffff", "#cfd4e6", ink="#8f93b0")
bed.rect(2, 24, 30, 23, "#4a72cf")
bed.rect(2, 24, 30, 4, "#8fb0f2")
bed.rect(2, 27, 30, 1, "#6c92e2")
for y in range(31, 46, 6):
    bed.rect(2, y, 30, 2, "#ffd23f")
bed.rect(29, 28, 3, 19, "#36559f60")
bed.box(0, 45, 34, 5, WOOD, WOOD_L, WOOD_D)
bed.art(15, 38, NOTE, NOTE_COLORS)
bed.save("bed")

lamp = Canvas(16, 27)
lamp.box(0, 13, 16, 14, WOOD, WOOD_L, WOOD_D)
lamp.rect(2, 19, 12, 1, WOOD_D)
lamp.rect(7, 21, 2, 1, "#ffd76a")
lamp.rect(7, 9, 2, 6, INK)
lamp.box(3, 1, 10, 9, "#ffd97a", "#fff2b8", "#e5a94a")
lamp.rect(5, 14, 6, 2, INK)
lamp.save("nightstand")

desk = Canvas(44, 28)
desk.rect(2, 16, 4, 12, INK); desk.rect(3, 16, 2, 11, WOOD_D)
desk.box(28, 14, 15, 14, WOOD, WOOD_L, WOOD_D)
desk.rect(31, 20, 9, 1, WOOD_D); desk.rect(34, 23, 3, 1, "#ffd76a")
desk.box(0, 6, 44, 11, WOOD_L, "#e8b47c", WOOD)
desk.rect(1, 14, 42, 2, WOOD)
desk.box(3, 0, 12, 5, "#d8443f", "#f27a68", "#a92f38")
desk.box(2, 4, 14, 5, "#43a06b", "#7bd09a", "#2f7a52")
desk.rect(4, 6, 8, 1, "#eef4dc")
desk.rect(19, 7, 12, 7, "#ffffff"); desk.rect(19, 13, 12, 1, "#c9c3d0")
for y, w in ((8, 9), (10, 6), (12, 8)):
    desk.rect(20, y, w, 1, "#6b7fb5")
desk.art(33, 2, ["g..g.", ".gg.r", "oooor", "obbbo", "obbbo", "obbbo", ".ooo."], {"g": "#ffd23f", "r": "#e0453c", "o": INK, "b": "#6c92e2"})
desk.save("desk")

shelf = Canvas(32, 44)
shelf.box(0, 0, 32, 44, WOOD, WOOD_L, WOOD_D)
BOOKS = ["#d8443f", "#4a72cf", "#43a06b", "#ffd23f", "#9a5fc0", "#f0894a", "#eef4dc", "#3aa6a6"]
for level in range(3):
    top = 3 + level * 13
    shelf.rect(3, top, 26, 11, "#4b2d25")
    x, i = 4, level * 3
    while x < 25:
        width, height = 2 + (i * 5) % 3 // 2 + 1, 7 + (i * 7) % 3
        if (i + level) % 6 != 5:
            color = BOOKS[i % 8]
            shelf.rect(x, top + 11 - height, width, height, color)
            shelf.rect(x, top + 11 - height, 1, height, "#ffffff50")
            shelf.rect(x, top + 13 - height, width, 1, "#2b213750")
        x += width
        i += 1
    shelf.rect(2, top + 11, 28, 1, WOOD_L)
shelf.art(13, 38, NOTE, NOTE_COLORS)
shelf.save("bookshelf")

fridge = Canvas(20, 42)
fridge.box(0, 0, 20, 42, "#dfe9f0", "#ffffff", "#a9bccb")
fridge.rect(1, 15, 18, 1, "#8fa3b5"); fridge.rect(1, 16, 18, 1, "#ffffff")
fridge.rect(3, 7, 2, 6, "#8fa3b5"); fridge.rect(3, 19, 2, 9, "#8fa3b5")
fridge.rect(13, 4, 3, 3, "#d8443f"); fridge.rect(9, 7, 3, 2, "#4a72cf")
fridge.rect(2, 39, 16, 1, "#8fa3b5")
fridge.art(10, 21, NOTE, NOTE_COLORS)
fridge.save("fridge")

counter = Canvas(32, 28)
counter.box(0, 5, 32, 23, "#7fa8a4", "#a4c8c2", "#5c8380")
counter.box(0, 4, 32, 9, "#f1ece0", "#ffffff", "#c9bfa9")
counter.box(5, 5, 15, 6, "#9fb4c2", "#7d93a3", "#c4d4de")
counter.art(10, 0, [".ooo.", "oaaao", "oao.o", "oao.."], {"o": INK, "a": "#dfe9f0"})
counter.rect(15, 14, 1, 12, "#5c8380"); counter.rect(12, 17, 2, 3, "#ffd76a"); counter.rect(18, 17, 2, 3, "#ffd76a")
counter.box(23, 1, 6, 8, "#bfe6f7", "#ffffff", "#7fb8d6")
counter.save("counter")

rug = Canvas(84, 50)
rug.box(0, 0, 84, 50, "#c8504c", ink="#7d2f3a")
for i, color in ((3, "#f4d58a"), (4, "#f4d58a"), (7, "#8f3440")):
    rug.rect(i, i, 84 - 2 * i, 1, color); rug.rect(i, 49 - i, 84 - 2 * i, 1, color)
    rug.rect(i, i, 1, 50 - 2 * i, color); rug.rect(83 - i, i, 1, 50 - 2 * i, color)
for x in range(12, 76, 12):
    for y in (12, 37):
        rug.art(x - 1, y - 1, [".a.", "aba", ".a."], {"a": "#f4d58a", "b": "#4a72cf"})
rug.save("rug")

table = Canvas(48, 34)
table.rect(3, 29, 42, 4, "#1b142850")
for x in (4, 39):
    table.rect(x, 20, 5, 13, INK); table.rect(x + 1, 20, 3, 12, WOOD_D)
table.box(0, 5, 48, 20, WOOD_L, "#eebc84", WOOD)
table.rect(1, 20, 46, 1, WOOD); table.rect(1, 21, 46, 3, WOOD)
for x, y, w in ((5, 9, 12), (24, 8, 9), (10, 16, 9), (30, 17, 12)):
    table.rect(x, y, w, 1, "#c4854f")
table.art(8, 11, NOTE, NOTE_COLORS)
table.art(27, 3, ["..ooooooo..", ".owwwwwwwo.", ".oaaaaaaaoo", ".owaaaaawowo", ".owwwwwwwoo", ".orrrrrrro.", ".owwwwwwvo.", "..ovvvvvo..", "...ooooo..."],
          {"o": INK, "w": "#ffffff", "a": "#6cc3f0", "r": "#e0453c", "v": "#c9cfe0"})
table.save("table")

chair = Canvas(16, 20)
chair.box(1, 0, 14, 12, WOOD, WOOD_L, WOOD_D)
chair.rect(4, 4, 8, 4, WOOD_D)
chair.box(0, 9, 16, 7, "#4a72cf", "#8fb0f2", "#36559f")
for x in (1, 12):
    chair.rect(x, 15, 3, 5, INK); chair.rect(x + 1, 15, 1, 4, WOOD_D)
chair.save("chair")

plant = Canvas(20, 32)
plant.art(0, 0, """
........oo..........
..ooo..oGGo..ooo....
.oGGGo.oGgo.oGGGo...
.oGggGooGgooGggGo...
..oGggGoGgoGggGo.oo.
...oGggGggGggGooGGo.
.ooo.oGggdggGooGggGo
oGGGooogdddgoGgggoo.
oGgggGGogddoGggoo...
.ooggggGoddoGgo.....
...oogggodgGgo......
.....ooggdggo.......
.......ogdgo........
.......ooddoo.......
""".split(), {"o": "#1f4a3a", "G": "#7fd07a", "g": "#4cab5c", "d": "#2f7a52"})
plant.box(3, 14, 14, 5, "#e2855a", "#f6ae85", "#b85f40")
plant.box(4, 18, 12, 13, "#d0704a", "#eb9a72", "#a5523a")
plant.save("plant")

suitcase = Canvas(24, 20)
suitcase.box(8, 0, 8, 6, "#8a5a44")
suitcase.rect(10, 2, 4, 4, "#00000000")
suitcase.box(0, 4, 24, 15, "#a8613c", "#cf8a5c", "#7a4329")
for x in (5, 17):
    suitcase.rect(x, 5, 2, 13, "#e8c07a")
suitcase.rect(9, 9, 6, 2, "#ffd23f"); suitcase.rect(9, 11, 6, 1, "#3d68c4"); suitcase.rect(9, 12, 6, 1, "#e0453c")
suitcase.save("suitcase")

# --- UI frames, drawn small and saved 4x so their pixels match the world ---

def frame(name, border, fill, light, size=12):
    c = Canvas(size, size)
    c.box(0, 0, size, size, border)
    c.box(1, 1, size - 2, size - 2, fill, ink=border)
    c.rect(2, 1, size - 4, 1, light); c.rect(1, 2, 1, size - 4, light)
    c.rect(2, 2, size - 4, size - 4, fill)
    c.rect(1, 1, 1, 1, border); c.rect(size - 2, 1, 1, 1, border)
    c.rect(1, size - 2, 1, 1, border); c.rect(size - 2, size - 2, 1, 1, border)
    c.save(name, 4)

frame("ui_panel", INK, "#252a4a", "#f4d58a")
for name, fill, light in (("ui_button", "#3a4478", "#6b7cc0"), ("ui_button_hover", "#4e5ca0", "#ffd23f"),
                          ("ui_button_disabled", "#2d3152", "#3c4168")):
    frame(name, INK, fill, light, 8)
