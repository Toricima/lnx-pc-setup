# Niri keybinds on a Colemak-DH Moonlander

Findings from reading the current Moonlander layout (Oryx layout `Xxzn6`
revision `nlvaBb` / "Test", read via Keymapp + the Oryx print PDF), mapped
against `~/.config/niri/cfg/keybinds.kdl`.

## What the keyboard actually sends

Base layer is a Colemak-DH variant. The important physical positions
(physical = QWERTY hand position, keysym = what niri sees):

| Physical (QWERTY) | h | j | k | l | ; |
|-------------------|---|---|---|---|---|
| Keysym (this layout) | m | n | e | i | o |

The `h j k l` letters themselves are scattered: `h` and `k` live on the
bottom row, `j` on the top row. The classic vim cluster is occupied by
`m n e i o`.

Other base-layer facts:

- Super exists on the base layer only (thumb key).
- Brackets live on the Moonlander's center column: `(` `)` top, `[` `]`
  home, `{` `}` shifted top.
- Layers: 0 Default, 1 Symbols, 2 Media, 3 Nav (PgUp/PgDn/Home/End/SysRq),
  4 Numbers, 5 Function, 6 Keyboard, 7 Gaming, 8 vim-nav.

## The problem

1. Niri's movement binds are written for arrows and for `h j k l` keysyms.
   The arrow variants are unusable: arrows only exist on a layer, and the
   Super key doesn't exist on that layer, so `Mod+Arrow` chords can't be
   made at all (this is the "arrows but not the mod key" issue).
2. The `h j k l` keysym duplicates are physically useless on this layout:
   those four letters sit scattered across bottom/top rows, not under the
   right-hand home cluster.

## Recommendation A (primary): add a Super key to the Nav layer in Oryx

One-key fix in Oryx (configure.zsa.io, layout `Xxzn6`) that makes every
existing arrow bind in `keybinds.kdl` work, including all modifier
combos already present (`Mod+Arrow`, `Mod+Ctrl+Arrow`, `Mod+Shift+Arrow`,
`Mod+Shift+Ctrl+Arrow` — they are all bound, just unreachable today):

- Open layer 3 "Nav", place a plain `Super` (Mod4) on a key reachable
  while the layer-hold key is down, i.e. not the hold key itself:
  the center column next to `Right Ctrl`, or a free right thumb key.
- Re-flash with Keymapp.

After this, movement is: hold the Nav-layer key (left thumb) + Super +
arrows (right-hand cluster). No niri config changes needed. This also
restores Super+arrows for terminals, browsers, etc.

## Recommendation B (QoL): rebind niri's letter duplicates to the real vim cluster

Applied on 2026-11-10 to `~/.config/niri/cfg/keybinds.kdl` (niri validated,
hot-reload picks it up immediately):

- Focus: `Mod+M` focus-column-left, `Mod+I` focus-column-right,
  `Mod+E` focus-window-up, `Mod+N` focus-window-down.
- Move (with `Mod+Ctrl+`): same keysyms, `move-column-left/-right` and
  `move-window-up/-down`.
- Arrow binds kept as-is (usable once recommendation A is flashed).

| Direction  | Physical | Old keysym bind | New keysym bind |
|------------|----------|-----------------|-----------------|
| left/down/up/right (vim) | h j k l | `H J K L` | `M N E I` |

Concrete diff for `~/.config/niri/cfg/keybinds.kdl` (not yet applied):

```kdl
// focus
Mod+M           { focus-column-left; }      // was Mod+H
Mod+I           { focus-column-right; }     // was Mod+L
Mod+E           { focus-window-up; }       // was Mod+K
Mod+N           { focus-window-down; }      // was Mod+J

// move (holding Mod+Ctrl)
Mod+CTRL+M      { move-column-left; }       // was Mod+CTRL+H
Mod+CTRL+I      { move-column-right; }      // was Mod+CTRL+L
Mod+CTRL+E      { move-window-up; }         // was Mod+CTRL+K
Mod+CTRL+N      { move-window-down; }       // was Mod+CTRL+J
```

Conflicts resolved when applying:

- `Mod+E` was the Nautilus (file manager) bind — moved to `Mod+Shift+E`
  (slot was only a commented-out Zed hint).
- `Mod+M` was bound to `maximize-window-to-edges` (not spotted in the
  original analysis) — moved to `Mod+Shift+M`.

Both A and B can coexist: arrows via the Nav layer + Super (A), letters
straight from the base layer (B). Do A first; it needs no niri changes.

## Resulting three-window layout recipe (with B applied)

1. Two adjacent columns; win1 left of win3.
2. Focus win3, `Mod+[` → win1 swallowed into win3's column (vertical split).
3. If flipped: focus win1, `Mod+Ctrl+E` (move-window-up).
4. `Mod+R` on the split column to 1/2, same for win2; order with
   `Mod+Ctrl+I` / `Mod+Ctrl+M`.
5. Focus win1, `Mod+R` for a 50/50 vertical split; `Mod+Minus`/`Mod+Equal`
   fine-tuning.

(Mnemonic in this scheme: M = left, N = down, E = up, I = right — same
fingers as vim hjkl on QWERTY.)

## Notes / assumptions

- Assume Super is a tap role on a thumb key; if it shares the key with the
  Nav-layer hold, A can't work as written — then Super must move to a
  different thumb key first.
- Rebinds above remove the `h j k l` duplicates; the arrow binds are kept
  and become usable once A is flashed.
- Both-center keys `Mod+[` / `Mod+]` (consume-or-expel) are well-placed
  for this board: the `[` `]` keys are the physical center-column keys.
