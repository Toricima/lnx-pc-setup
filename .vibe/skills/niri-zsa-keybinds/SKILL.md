---
name: niri-zsa-keybinds
description: Load when adjusting niri (Wayland compositor) key bindings on a machine with a ZSA keyboard (Moonlander/Voyager/ErgoDox) running a custom firmware layout such as Colemak-DH — translating physical key positions to keysyms, fixing unreachable modifier+arrow chords, resolving keysym conflicts in cfg/keybinds.kdl, or reading/verifying the keyboard's layout via Oryx or Keymapp.
---

# Niri keybinds for ZSA keyboards

The user types on a ZSA Moonlander with a Colemak-DH derivative layout
flashed via Oryx. Niri binds actions to XKB keysyms, but what matters for
comfort is the *physical* key position — the printed label lies about
both. This skill covers reading the keyboard's layout and adjusting
`~/.config/niri/cfg/keybinds.kdl` accordingly.

Worked example and rationale: `niri-keybinds.md` in the repo root.
Apply the same conclusions, don't re-derive them unless the layout changed.

## Step 1: Read the niri config structure

`~/.config/niri/config.kdl` only includes fragments from `cfg/`:

- `cfg/keybinds.kdl` — all binds (single `binds { }` block)
- `cfg/input.kdl` — `mod-key` (currently Super), xkb layout settings
- `cfg/layout.kdl` — `preset-column-widths` affecting `Mod+R` sizing binds

Movement binds exist in two families: focus/move for columns
(`focus-column-left/-right`, `move-column-left/-right`) and windows inside
a stacked column (`focus-window-up/-down`, `move-window-up/-down`), each
bound at `Mod`, `Mod+Ctrl` and arrow/letter duplicates.

## Step 2: Determine the keyboard layout

In order of reliability:

1. **Oryx print PDF** (best): ask the user to download it from
   `configure.zsa.io/<keyboard>/print/<layout-hash>/<revision>` — or find
   a recent copy in `~/Downloads`. Read with
   `pdftotext -layout <file.pdf> -`. It lists every named layer.
2. **Asking the user** about specific facts (where Super lives, where
   arrows live) while Keymapp shows the live layout.
3. Not viable without the user: Keymapp is GUI-only (`--help` hangs, it
   just launches the app), configure.zsa.io blocks automated fetching,
   and a downloaded `.bin` is an ARM firmware image — the custom layout
   lives on the keyboard's external flash and is *not* in the .bin.
   Don't burn time parsing it.

Key facts to extract from the layout:

- Physical home-right cluster → keysyms (the vim hjkl physical positions).
  For the current layout: `m n e i` at physical h j k l
  (m=left, n=down, e=up, i=right). The letters h j k l themselves are
  scattered and must NOT be used for movement binds.
- Where the Super key lives (base layer thumb key) and whether it exists
  on the arrow layer. If not, `Mod+Arrow` chords are impossible — that is
  a firmware-side gap (see Step 4).
- Moonlander center-column pairs: `( )` top row, `[ ]` home — these make
  `Mod+BracketLeft/BracketRight` (consume-or-expel) naturally placed.

Note: `pdftotext` scrambles the spatial arrangement of the center-column
pairs; treat exact positions in the text dump as approximate.

## Step 3: Design binds by physical position

- Movement binds go on the keysyms physically under the home-right
  fingers, not on mnemonic letters: `Mod+M/I/E/N` and
  `Mod+Ctrl+M/I/E/N` for left/down/up/right respectively.
- Scan `cfg/keybinds.kdl` for every candidate keysym at every modifier
  level *before* adding binds. In this config `Mod+E` (file manager)
  and `Mod+M` (maximize-window-to-edges) were occupied — displaced
  actions move to their `Mod+Shift+` variants rather than being dropped.
- Keep existing arrow binds where they are; they become usable after the
  Oryx fix below and cost nothing.

## Step 4: Firmware-side gaps — document, don't hack niri

If arrows exist only on a layer but Super doesn't exist on that layer,
no niri config change can produce working `Mod+Arrow` chords. The fix is
one key in Oryx: add a plain Super to the arrow layer at a key reachable
while the layer-hold key is down (not the hold key itself), re-flash
with Keymapp. Record this in `niri-keybinds.md` instead of compensating
in niri.

## Step 5: Apply and validate

- Edit `~/.config/niri/cfg/keybinds.kdl` in place; niri hot-reloads on
  save.
- Always run `niri validate` after editing and confirm it reports
  "config is valid".
- Update `niri-keybinds.md` in the repo root to reflect applied binds
  and any newly found conflicts, and note the uncommitted state to the
  user — they commit the kit themselves.
