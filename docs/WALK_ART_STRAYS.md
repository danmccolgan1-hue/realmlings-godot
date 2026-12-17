# Walk art: stray weapon pieces removed (0.40.0)

Daniel's list item 5 (2026-12-16). Found by checking every weapon sheet in `assets/art/walk/` frame by frame
(pieces that jump in or out between frames, pieces touching a frame's edge, two copies of a weapon in one frame), then
looked at by eye. The originals are in git history (commit before 0.40.0). Frames are numbered 1-8.

| Unit | Sheet | Row | Frame | Pixels | What it was |
|---|---|---|---|---|---|
| swamp_soldier | w_battleaxe_off_back | walking away | 5 | 1228 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_battleaxe_off_back | walking away | 6 | 1126 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_battleaxe_off_back | walking away | 7 | 1103 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_battleaxe_off_back | walking away | 8 | 1001 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_beardedaxe_off_back | walking away | 7 | 860 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_beardedaxe_off_back | walking away | 8 | 855 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_handaxe_off_back | walking away | 7 | 546 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_handaxe_off_back | walking away | 8 | 548 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_mace_off_back | walking away | 7 | 861 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_mace_off_back | walking away | 8 | 660 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_waraxe_off_back | walking away | 1 | 2082 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_waraxe_off_back | walking away | 2 | 2089 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_waraxe_off_back | walking away | 3 | 2086 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_waraxe_off_back | walking away | 4 | 2086 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_waraxe_off_back | walking away | 5 | 2090 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_waraxe_off_back | walking away | 6 | 2085 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_warhammer_off_back | walking away | 7 | 1338 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_warhammer_off_back | walking away | 8 | 1271 | the off-hand weapon behind the body on the main-hand side while walking away |
| swamp_soldier | w_battleaxe_off | walking toward | 1 | 390 | a piece of axe blade in the top-left corner of the frame |
| realm_soldier | w_sword | walking toward | 7 | 68 | a stray clump of pixels on the helmet |
| swamp_soldier | w_waraxe_back | walking away | 7 | 1159 | a second war axe behind the body while the one in the hand swings out |
| swamp_soldier | w_waraxe_back | walking away | 8 | 1159 | a second war axe behind the body while the one in the hand swings out |

Left as drawn, for Daniel to look at: the Swampling soldiers walking away swap the weapon from behind the
shoulder to the side of the hand between frames 6 and 7 of every one-handed weapon (a jump rather than a swing), and
the Ogre does the same between frames 5 and 6.
