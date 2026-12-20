# Factorio 2.1 Custom GUI Patterns and Quirks

Reusable UI patterns, lifecycle conventions, and engine quirks established in the former Warp Drive's `gui.lua` and `stargate/scripts/gui.lua`.

## Window Lifecycle and Layout Versioning

- **Layout version tag:** Store `layout_version = LAYOUT_VERSION` in the top-level frame's `tags`. Bump `LAYOUT_VERSION` whenever widgets are added, removed, or renamed so open windows in existing saves redraw automatically instead of crashing on missing children (the former Warp Drive's `gui.lua`).
- **Required-elements lookup:** Resolve child references through a single helper (`view_from_frame`) that checks `frame.tags.layout_version == LAYOUT_VERSION` and verifies every name in `REQUIRED_ELEMENTS` exists. If any check fails, destroy and rebuild the frame cleanly.
- **Close on surface switch and cutscene entry:** Register `defines.events.on_player_changed_surface` to destroy an entity's custom window when the player leaves the entity's surface (the former Warp Drive's `gui.lua`, `stargate/scripts/gui.lua`). Keep the handler scoped to players who actually changed surfaces so headless tests opening GUIs by script are unaffected. Switching a player into `defines.controllers.cutscene` clears `player.opened` to `nil` without raising `on_gui_closed`, leaving any custom `player.gui.screen` frame stuck over the cutscene and ignoring `E`/`Escape`; also listen to `defines.events.on_player_controller_changed` and destroy the custom window when entering a cutscene (the former Warp Drive's `gui.lua`, `stargate/scripts/gui.lua`; established via `graphics` probes).

## Opening Custom Windows

- **Replacing a native entity GUI:** Listen to `defines.events.on_gui_opened`. Before intercepting, check `player.cursor_stack` (and wire or planner tools) so circuit wiring, copy-paste, and blueprint tools keep working. Destroy any stale custom window, build the replacement frame on `player.gui.screen`, and assign `player.opened = frame` so `Escape` and `E` close it natively.
- **Attaching a relative GUI:** When an entity should keep a vanilla window, open the vanilla entity and attach a frame to `player.gui.relative` with an `anchor` (for a train stop: `gui = defines.relative_gui_type.train_stop_gui`, `position = defines.relative_gui_position.right`, `name = <stop prototype>`). Look up the window across both `player.gui.screen` and `player.gui.relative` when refreshing or closing. Stargate station mode used this pattern until 0.1.0. It now opens only its own window, because trains never stop at the hidden station (`stargate/scripts/gui.lua`).

## Layout, Controls, and Styling

- **Live building preview:** `entity-preview` draws only the entity's own prototype sprites and omits `LuaRendering` overlays. Use a `camera` element aimed at the entity's visual center when the building relies on script-drawn overlays or animations (the former Warp Drive's `gui.lua`, `stargate/scripts/gui.lua`).
- **Operating mode controls:** For a real two-state entity mode switch, place a Factorio `switch` inside a `subheader_frame` bar in the header (the former Warp Drive's `gui.lua`). When a window only needs a per-player view toggle, a top-level `radiobutton` pair remembered in `storage` avoids `tabbed-pane` sizing issues.
- **Bordered scrollable panels:** Wrap a `naked_scroll_pane` inside an `inside_shallow_frame` to get matching recessed borders without double frames (the former Warp Drive's `gui.lua`).
- **Responsive sizing:** Place variable-height content inside a `scroll-pane` with bounded `maximal_height`, reserve width for the vertical scrollbar so content does not overflow horizontally, and recompute heights on `on_player_display_resolution_changed` and `on_player_display_scale_changed`.

## Style and Engine Quirks

- **Style assignment resets properties:** Assigning `element.style = "name"` resets every custom style property already set on that element, such as `width` and `single_line`. Always set custom style properties after changing `element.style` (seen in game, Warp Drive).
- **Signal picker `SignalID` normalization:** `choose-elem-button` with `elem_type = "signal"` omits `type` (`nil`) for item signals and includes `quality` when a non-normal quality is selected. Normalize `signal.type or "item"` and `signal.quality or "normal"` when comparing signals or writing `LuaLogisticSection.set_slot` filters (the former Warp Drive's `drive.lua`, the former Warp Drive's `gui.lua`; established via headless probe).
- **Buttons can hold child elements, but do not grow to fit them:** a `list_box_item` button with a horizontal `flow` child (a sprite and two labels, all `ignored_by_interaction = true`) draws the children inside the button and still takes the click. The button kept its own size: with `horizontally_stretchable` alone, the children ran past its right edge and were cut off (five of seven glyphs showed). Give the button an explicit `width`, and the flow `width` minus about 16 px, and put a stretchable `empty-widget` before a label to set it flush right. Found building Stargate Network's DHD address book (December 2026), seen in `graphics` screenshots.
- **Frames reject `horizontal_spacing`:** A `frame` element rejects `horizontal_spacing`. Put an inner horizontal `flow` inside the frame instead (seen in game, Warp Drive).
- **Testing GUIs in `graphics` mode:** On a fresh save, the opening crash-site cutscene blocks `player.opened`. Call `player.exit_cutscene()` before opening a GUI from a screenshot probe.

## Opening an entity window from a script in remote view

Setting `player.opened = entity` works while the player is in the remote controller, at any distance. For a crafting machine with no recipe set, it opens the "Select a recipe" picker. This was established while filming the Space Lab demo (the former Space Lab's `control.lua`): a crusher placed out of view was opened during a shot, and the picker showed every crusher recipe, vanilla first. The window is centred on the whole game window. Its size follows the interface scale (`custom-ui-scale` in `config.ini`), which scripts cannot change.
