"""Paints the third level 'The Hollow Spire' into levels/level3.txt (same legend as gen_map.py,
plus C = thornbow pickup and p = pyre bloater)."""
import os
W, H = 55, 45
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

# --- Spire Stair: three chambers climbing to the lever (north-east) -------------
box(36, 1, 52, 7, 'T', '.')              # 3: lever gallery at the top
for x in (40, 44, 48):
    put(x, 4, 'B')
box(36, 7, 45, 13, 'M', '.')             # 2: middle stair
put(40, 10, 'B')
box(45, 7, 52, 14, 'M', '.')             # 1: lower stair
put(48, 10, 'B')
put(45, 10, 'D')                         # lower -> middle
put(40, 7, 'D')                          # middle -> lever gallery
# --- Beacon Hall (exit, north) ---------------------------------------------------
box(18, 3, 36, 20, 'T', '.')
for x in (22, 32):
    for y in (8, 12, 16):
        put(x, y, 'B')
put(27, 6, 'X')
# --- Cistern (east, flooded, narrow causeways) ----------------------------------
box(38, 14, 52, 32, 'M', '.')
rect(39, 15, 51, 31, '~')
rect(39, 15, 41, 27, '.')                # causeway north from the iron door
rect(41, 15, 49, 16, '.')                # gallery under the stair door
rect(45, 27, 51, 31, '.')                # island in the south
for x, y in [(44, 20), (48, 20), (44, 24), (48, 24), (42, 29)]:
    put(x, y, 'B')
put(48, 14, 'D')                         # cistern -> lower stair (after the cistern's wall)
# --- Barracks (west, wooden floor, rows of bunks) -------------------------------
box(2, 18, 16, 32, 'T', '_')
for y in (21, 24, 28):
    rect(4, y, 7, y, 'B')
    rect(10, y, 13, y, 'B')
# --- Garrison (centre, drawn last so its walls win) -----------------------------
box(16, 20, 38, 32, '#', '.')
for x in (21, 33):
    for y in (24, 28):
        put(x, y, 'B')
put(27, 32, 'D')                         # bridge -> garrison
put(16, 26, 'D')                         # garrison -> barracks
put(38, 26, 'L')                         # garrison -> cistern (iron key)
put(27, 20, 'G')                         # garrison -> beacon hall (lever)
# --- Chasm Bridge (outdoor, start) ----------------------------------------------
rect(14, 33, 40, 43, ',')
rect(14, 33, 21, 43, '~')                # flooded ravine either side of the bridge
rect(33, 33, 40, 43, '~')
for x, y in [(17, 36), (37, 36), (18, 41), (36, 40)]:
    put(x, y, 'M')                       # broken piers

# --- Secret areas ---------------------------------------------------------------
rect(8, 36, 12, 40, '.')                 # Watchman's Niche, behind the ravine's west rock
put(13, 38, 'Z')
rect(4, 14, 10, 17, '.')                 # Quartermaster's Cache, behind the barracks' north wall
put(7, 18, 'Z')
rect(12, 8, 17, 13, '.')                 # Ash Reliquary, behind the beacon hall's west wall
put(18, 10, 'Z')

ents = {
    (27, 42): 'P',
    # chasm bridge
    (27, 37): 'C', (24, 34): 'g', (30, 35): 'g', (23, 35): 's', (31, 34): 's', (26, 34): 's',
    (39, 42): 'g', (22, 33): 'a', (32, 33): 'a', (36, 34): 'w',
    (22, 42): 'h', (32, 42): 'm', (22, 36): 't', (32, 36): 't', (22, 40): 'b',
    # garrison
    (19, 22): 'r', (35, 30): 'r', (24, 26): 'g', (30, 26): 'g', (36, 22): 'g',
    (27, 22): 'a', (19, 26): 'a', (35, 26): 'a', (27, 29): 'p',
    (17, 21): 't', (37, 21): 't', (17, 31): 't', (37, 31): 't', (25, 22): 'f', (29, 22): 'f',
    (23, 30): 'h', (31, 30): 'm', (34, 23): 'b',
    # barracks
    (3, 19): 'k', (8, 22): 'g', (12, 26): 'g', (5, 30): 'g', (9, 19): 's', (14, 23): 's',
    (11, 30): 'a', (8, 26): 'r', (15, 19): 't', (15, 31): 't', (3, 31): 'h', (13, 19): 'm', (6, 26): 'b',
    # cistern
    (43, 22): 'p', (47, 18): 'p', (46, 28): 'p', (44, 15): 'w', (50, 30): 'w',
    (40, 18): 's', (48, 30): 'a', (39, 25): 't', (49, 15): 't', (51, 31): 'h', (46, 31): 'm',
    # spire stair
    (47, 12): 'g', (50, 9): 'g', (51, 13): 'p', (46, 8): 'h',
    (38, 8): 'r', (43, 12): 'a', (38, 12): 'a', (44, 8): 'm',
    (51, 2): 'l', (50, 2): 't', (37, 2): 't', (46, 2): 'w', (42, 6): 'w', (38, 5): 'p',
    (44, 6): 'g', (51, 6): 'h',
    # beacon hall
    (27, 9): 'o', (24, 14): 'p', (30, 14): 'p', (20, 5): 'a', (34, 5): 'a', (27, 17): 'r',
    (24, 4): 'f', (30, 4): 'f', (19, 19): 't', (35, 19): 't', (19, 4): 'h', (35, 4): 'h',
    (20, 12): 'm', (34, 12): 'm', (26, 11): 'b',
    # secrets
    (10, 38): '*', (9, 37): 'O', (8, 40): 'h', (11, 36): 's', (12, 40): 's', (8, 36): 'm',
    (7, 15): '*', (5, 15): 'O', (9, 14): 'm', (4, 17): 'g', (10, 17): 'p',
    (14, 10): '*', (13, 9): 'O', (17, 12): 'h', (12, 13): 'w', (16, 8): 'a', (12, 8): 'm',
}
for (x, y), c in ents.items():
    assert g[y][x] in ',._~', (x, y, g[y][x])
    put(x, y, c)

# --- Gating check: what can be reached with which doors open ----------------------
def reach(openable):
    start = next((x, y) for (x, y), c in ents.items() if c == 'P')
    seen, todo = {start}, [start]
    while todo:
        x, y = todo.pop()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            c = g[ny][nx]
            if (nx, ny) in seen or c in '#BMTR' or (c in 'DLGZ' and c not in openable):
                continue
            seen.add((nx, ny))
            todo.append((nx, ny))
    return {g[y][x] for x, y in seen}

assert {'C', 'k'} <= reach('D') and 'l' not in reach('D'), 'bow and key before the iron door, lever behind it'
assert 'l' in reach('DL') and 'X' not in reach('DL'), 'lever behind the iron door, portal behind the gate'
assert {'X', '*'} <= reach('DLGZ'), 'portal and secrets reachable once everything is open'
every = {c for r in g for c in r} - set('#BMTR')
assert every <= reach('DLGZ'), every - reach('DLGZ')

out = '\n'.join(''.join(r) for r in g)
open(os.path.join(os.path.dirname(__file__), '..', 'levels', 'level3.txt'), 'w').write(out + '\n')
print(out)
foes = {k: sum(1 for c in ents.values() if c == k) for k in 'gwrasop'}
print('foes', sum(foes.values()), foes)
