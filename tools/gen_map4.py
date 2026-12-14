"""Paints the fourth and final level 'The Ember Throne' into levels/level4.txt (same legend as
gen_map.py, plus C thornbow, p bloater, K = the Cinder King and Y = where the exit opens once he dies)."""
import os
W, H = 53, 47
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

# --- Throne Hall (boss arena, north): wide open floor, a ring of pillars for cover -------
box(6, 2, 44, 24, 'T', '.')
for x, y in [(14, 8), (36, 8), (14, 18), (36, 18), (20, 13), (30, 13), (10, 13), (40, 13)]:
    put(x, y, 'B')
rect(21, 3, 29, 5, '_')                  # the throne dais
# --- Ossuary (west, bone niches) ------------------------------------------------------
box(2, 24, 16, 36, 'M', '.')
for y in (27, 30, 33):
    rect(4, y, 6, y, 'B')
    rect(10, y, 12, y, 'B')
# --- Forge (east, ringed with braziers) ------------------------------------------------
box(34, 24, 48, 36, 'B', '.')
for x, y in [(38, 28), (44, 28), (38, 32), (44, 32)]:
    put(x, y, 'M')                       # anvils / furnace stacks
# --- Antechamber (centre, drawn last so its walls win) ----------------------------------
box(16, 24, 34, 36, '#', '.')
for x in (20, 30):
    for y in (28, 32):
        put(x, y, 'B')
put(25, 36, 'D')                         # causeway -> antechamber
put(16, 30, 'D')                         # antechamber -> ossuary
put(34, 30, 'L')                         # antechamber -> forge (iron key)
put(25, 24, 'G')                         # antechamber -> throne hall (lever)
# --- Scorched Causeway (outdoor, start) ---------------------------------------------------
rect(12, 37, 38, 45, ',')
for x, y in [(16, 40), (34, 40), (20, 43), (30, 43)]:
    put(x, y, 'M')

# --- Secret areas --------------------------------------------------------------------------
rect(40, 39, 44, 43, '.')                # Ember Shrine, behind the causeway's east rock
put(39, 41, 'Z')
rect(4, 38, 10, 42, '.')                 # Charnel Pit, behind the ossuary's south wall
put(7, 37, '.')
put(7, 36, 'Z')
rect(49, 27, 51, 33, '.')                # Smith's Hoard, behind the forge's east wall
put(48, 30, 'Z')

ents = {
    (25, 44): 'P',
    # scorched causeway
    (18, 38): 'g', (32, 38): 'g', (22, 39): 's', (28, 39): 's', (25, 38): 'a', (14, 42): 'w', (36, 44): 'p',
    (13, 37): 't', (37, 37): 't', (13, 45): 'h', (37, 45): 'm',
    # antechamber
    (18, 26): 'r', (32, 34): 'r', (22, 30): 'g', (28, 30): 'g', (25, 26): 'a', (17, 34): 'p', (33, 26): 'w',
    (17, 25): 'f', (33, 25): 'f', (17, 35): 't', (33, 35): 't', (25, 34): 'h', (22, 34): 'b',
    # ossuary
    (3, 25): 'k', (8, 28): 'g', (8, 32): 'g', (13, 26): 's', (13, 35): 's', (5, 35): 's', (8, 25): 'a',
    (3, 31): 'w', (14, 31): 'p', (15, 25): 't', (3, 35): 'h', (11, 35): 'm', (6, 29): 'b',
    # forge
    (47, 25): 'l', (41, 26): 'r', (41, 34): 'g', (46, 30): 'g', (36, 26): 'a', (46, 35): 'a', (41, 30): 'p',
    (37, 34): 'p', (35, 25): 'f', (47, 26): 'f', (35, 35): 'f', (47, 35): 'f', (36, 30): 'h', (44, 34): 'm',
    # throne hall: the king alone, with supplies round the walls
    (25, 9): 'K', (25, 4): 'Y',
    (7, 3): 'h', (43, 3): 'h', (7, 23): 'h', (43, 23): 'h',
    (7, 8): 'm', (43, 8): 'm', (7, 18): 'm', (43, 18): 'm', (16, 23): 'm', (34, 23): 'm',
    (19, 4): 'f', (31, 4): 'f', (10, 3): 'f', (40, 3): 'f', (10, 23): 'f', (40, 23): 'f',
    (7, 13): 't', (43, 13): 't', (16, 3): 'b', (34, 22): 'b',
    # secrets
    (42, 41): '*', (43, 40): 'O', (41, 43): 'm', (44, 43): 's', (40, 39): 's',
    (7, 40): '*', (5, 39): 'O', (9, 42): 'h', (4, 42): 'g', (10, 38): 'g',
    (50, 30): '*', (50, 28): 'O', (51, 33): 'm', (49, 33): 'p',
}
for (x, y), c in ents.items():
    assert g[y][x] in ',._~', (x, y, g[y][x])
    put(x, y, c)

# --- Gating check: what can be reached with which doors open ----------------------------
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

assert 'k' in reach('D') and 'l' not in reach('D'), 'key before the iron door, lever behind it'
assert 'l' in reach('DL') and 'K' not in reach('DL'), 'lever behind the iron door, king behind the gate'
assert {'K', 'Y', '*'} <= reach('DLGZ'), 'king, exit and secrets reachable once everything is open'

out = '\n'.join(''.join(r) for r in g)
open(os.path.join(os.path.dirname(__file__), '..', 'levels', 'level4.txt'), 'w').write(out + '\n')
print(out)
foes = {k: sum(1 for c in ents.values() if c == k) for k in 'gwrasopK'}
print('foes', sum(foes.values()), foes)
