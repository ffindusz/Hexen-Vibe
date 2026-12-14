"""Paints the second level 'The Cinder Abbey' into levels/level2.txt (same legend as gen_map.py)."""
import os
W, H = 53, 42
g = [['R'] * W for _ in range(H)]

def rect(x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            g[y][x] = c

def box(x0, y0, x1, y1, wall, floor):
    rect(x0, y0, x1, y1, wall)
    rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1, floor)

def put(x, y, c):
    g[y][x] = c

# --- Bell Sanctum (exit, north) -----------------------------------------------
box(16, 2, 34, 12, 'T', '.')
for x, y in [(19, 5), (31, 5), (19, 9), (31, 9)]:
    put(x, y, 'B')
put(25, 4, 'X')
# --- Scriptorium (west, wooden floor, rows of book stacks) -------------------
box(2, 14, 14, 26, 'T', '_')
for y in (17, 20, 23):
    rect(4, y, 7, y, 'B')
    rect(9, y, 12, y, 'B')
# --- Flooded Undercroft (east) ------------------------------------------------
box(36, 8, 48, 30, 'M', '.')
rect(37, 9, 47, 29, '~')
rect(37, 19, 40, 21, '.')                # landing inside the iron door
rect(39, 10, 41, 21, '.')                # causeway north
rect(39, 10, 47, 12, '.')                # lever gallery
rect(42, 25, 47, 28, '.')                # half-drowned island in the south
for x, y in [(44, 15), (44, 21), (38, 15), (38, 25)]:
    put(x, y, 'B')
# --- Nave (centre, drawn last so its walls win) -------------------------------
box(14, 12, 36, 29, '#', '.')
for x in (19, 31):
    for y in (15, 18, 21, 24, 27):
        put(x, y, 'B')
rect(22, 14, 28, 16, '_')                # choir
put(25, 29, 'D')                         # cloister -> nave
put(14, 20, 'D')                         # nave -> scriptorium
put(36, 20, 'L')                         # nave -> undercroft (iron key)
put(25, 12, 'G')                         # nave -> bell sanctum (lever)
# --- Cloister Garth (outdoor, start) ------------------------------------------
rect(16, 30, 34, 40, ',')
for x in (19, 31):
    for y in (32, 35, 38):
        put(x, y, 'B')
put(25, 35, 'M')                         # dry well

# --- Secret areas --------------------------------------------------------------
rect(10, 32, 14, 37, '.')                # Herb Garden, behind the cloister's west rock
put(15, 35, 'Z')
rect(5, 10, 11, 13, '.')                 # Forbidden Archive, behind the scriptorium's north wall
put(8, 14, 'Z')
rect(49, 24, 51, 30, '.')                # Drowned Shrine, behind the undercroft's east wall
put(48, 27, 'Z')

ents = {
    (25, 39): 'P',
    # cloister
    (18, 31): 'g', (32, 31): 'g', (22, 33): 'g', (29, 37): 'g', (17, 39): 's', (33, 39): 's', (25, 31): 'a',
    (17, 34): 'h', (33, 34): 'm', (16, 30): 't', (34, 30): 't', (16, 40): 't', (34, 40): 't',
    (21, 38): 'b', (30, 32): 'b',
    # nave
    (17, 26): 'g', (33, 26): 'g', (17, 14): 'g', (33, 22): 'g', (22, 19): 'w', (28, 19): 'w',
    (25, 24): 'r', (34, 14): 'a', (16, 22): 'a', (23, 15): 'f', (27, 15): 'f',
    (15, 13): 't', (35, 13): 't', (15, 28): 't', (35, 28): 't', (35, 25): 'h', (15, 25): 'm', (29, 27): 'b',
    # scriptorium
    (3, 16): 'k', (8, 16): 'w', (12, 16): 'a', (4, 25): 'a', (6, 19): 'g', (10, 22): 'g',
    (8, 25): 's', (5, 22): 's', (13, 15): 't', (13, 25): 't', (3, 24): 'h', (11, 19): 'b',
    # undercroft
    (45, 11): 'r', (39, 10): 'a', (43, 17): 'w', (44, 26): 'w', (38, 12): 'g', (46, 18): 'g',
    (40, 27): 's', (42, 24): 's', (47, 11): 'l', (47, 12): 't', (37, 19): 't', (37, 21): 'm', (46, 28): 'h',
    # bell sanctum
    (25, 7): 'o', (20, 8): 'r', (30, 8): 'r', (18, 10): 'a', (32, 10): 'a', (23, 3): 'f', (27, 3): 'f',
    (17, 11): 'h', (33, 11): 'h', (17, 3): 'm', (33, 3): 'm', (21, 6): 'b',
    # secrets
    (12, 35): '*', (10, 33): 'O', (14, 37): 'h', (11, 36): 'g', (13, 33): 'g', (10, 37): 'b',
    (8, 12): '*', (6, 10): 'O', (10, 10): 'm', (5, 13): 's', (11, 13): 's', (8, 10): 'a',
    (50, 27): '*', (50, 25): 'O', (51, 29): 'h', (49, 29): 's', (49, 24): 's', (51, 30): 'm',
}
for (x, y), c in ents.items():
    assert g[y][x] in ',._~', (x, y, g[y][x])
    put(x, y, c)

out = '\n'.join(''.join(r) for r in g)
open(os.path.join(os.path.dirname(__file__), '..', 'levels', 'level2.txt'), 'w').write(out + '\n')
print(out)
