"""Paints the original level 'The Ashgate' into levels/level1.txt."""
import os
W, H = 47, 37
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

# --- Courtyard (outdoor) -------------------------------------------------------
rect(1, 18, 20, 35, ',')
for x, y in [(6, 28), (14, 28), (6, 23), (15, 22), (10, 25)]:
    put(x, y, 'M')                       # ruined pillars
rect(1, 18, 3, 19, ',')
# --- Sanctum of the Gate (exit shrine, indoor) -------------------------------
box(4, 7, 16, 17, 'T', '.')
put(10, 17, 'G')                         # portcullis to courtyard
for x in (6, 14):
    for y in (10, 14):
        put(x, y, 'B')
put(10, 9, 'X')
# --- Great Hall (indoor) ------------------------------------------------------
box(21, 19, 38, 34, '#', '.')
put(21, 27, 'D')                         # gatehouse door from courtyard
for x in (25, 29, 33):
    for y in (23, 30):
        put(x, y, 'B')
rect(27, 25, 31, 28, '_')                # wooden dais in the middle of the hall
# --- Flooded Crypt (indoor) -------------------------------------------------
box(22, 2, 38, 18, 'M', '.')
rect(24, 5, 36, 15, '~')
rect(29, 4, 31, 17, '.')                 # causeway
rect(27, 3, 33, 5, '.')                  # key dais
put(30, 18, '.')
put(30, 19, 'D')                         # door hall -> crypt
for x, y in [(25, 8), (35, 8), (25, 12), (35, 12)]:
    put(x, y, 'B')
# --- Chapel of Embers (locked) -----------------------------------------------
box(38, 22, 46, 32, 'T', '_')
put(38, 27, 'L')                         # iron door (needs key)
put(45, 27, 'l')                         # lever
for y in (24, 30):
    put(41, y, 'B')
    put(43, y, 'B')

# --- Secret areas (Z = sliding secret wall, * = 'secret found' trigger) ---------
rect(1, 12, 3, 16, '.')                  # Hidden Reliquary, behind the courtyard's north-west rock
put(2, 17, 'Z')
rect(39, 33, 45, 35, '.')                # Spider Nest, behind the Great Hall's south-east wall
put(38, 33, 'Z')
rect(14, 2, 21, 5, '.')                  # Forgotten Ossuary, behind the crypt's west wall
put(22, 4, 'Z')

ents = {
    # player
    (10, 33): 'P',
    # courtyard
    (5, 21): 'g', (16, 25): 'g', (17, 20): 'a', (9, 27): 'g', (3, 19): 'S', (18, 19): 'm', (2, 34): 'h',
    (2, 22): 't', (19, 22): 't', (2, 31): 't', (19, 31): 't', (8, 18): 't', (12, 18): 't',
    (4, 26): 'b', (17, 33): 'b',
    # great hall
    (34, 26): 'w', (24, 21): 'g', (35, 32): 'g', (36, 21): 'h', (23, 33): 'm',
    (29, 26): 'f', (22, 20): 't', (37, 20): 't', (22, 33): 't', (37, 31): 't',
    (36, 24): 'a', (23, 29): 'a',
    # crypt
    (26, 6): 'g', (34, 6): 'g', (27, 14): 'g', (33, 14): 'g', (30, 10): 'w',
    (30, 3): 'k', (24, 16): 's', (36, 16): 's', (26, 10): 's', (27, 3): 't', (33, 3): 't', (23, 17): 'm', (37, 17): 'b',
    # chapel
    (42, 27): 'r', (40, 23): 'w', (40, 31): 'w', (44, 23): 'f', (44, 31): 'f', (39, 31): 'h',
    # exit shrine
    (7, 12): 'r', (13, 12): 'a', (10, 13): 'o', (5, 16): 'h', (15, 16): 'm', (8, 9): 'f', (12, 9): 'f',
    # secrets
    (2, 14): '*', (2, 12): 'O', (1, 16): 'm', (3, 16): 'h', (1, 12): 's', (3, 12): 's',
    (40, 34): '*', (42, 34): 's', (44, 33): 's', (44, 35): 's', (45, 34): 'O', (43, 35): 'm', (41, 33): 'b',
    (20, 4): '*', (15, 3): 'a', (17, 5): 's', (18, 2): 's', (14, 2): 'm', (14, 5): 'h', (16, 4): 'O', (19, 5): 'b',
}
for (x, y), c in ents.items():
    assert g[y][x] in ',._~', (x, y, g[y][x])
    put(x, y, c)

out = '\n'.join(''.join(r) for r in g)
open(os.path.join(os.path.dirname(__file__), '..', 'levels', 'level1.txt'), 'w').write(out + '\n')
print(out)
