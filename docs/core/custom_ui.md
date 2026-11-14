# Custom UI Elements

Register a widget with `core.systems.ui`. Widgets can declare `children` instead
of writing a `build` function. Rendering, keyboard navigation, pointer hit
testing, focus, and callback dispatch are shared. Adding a widget does not
require editing either the UI system or the input system.

## An item action menu

Register this in your mod's system or prefab module:

```lua
local UI = require("core.systems.ui")

local function selected_item(context)
    local player = context.player
    return player.inventory.items[player.ui.selected_slot]
end

UI.register("item_actions", {
    order = 120,
    title = "Item Actions",
    width = 30,
    position = function(_, widget, widgets)
        return UI.left_of(widgets, "inventory", widget), UI.align_y_with(widgets, "inventory")
    end,
    modal = true,
    visible = function(context)
        return context.player.ui.item_actions_open and selected_item(context) ~= nil
    end,
    actions = {
        ui_cancel = function(context)
            context.player.ui.item_actions_open = false
        end,
    },
    children = {
        {
            type = "text", text = function(context)
                return selected_item(context).name
            end
        },
        {   
            type = "list", id = "actions",
            items = { "Rename", "Equip" },
            item = function(label)
                return {
                    id = label,
                    type = "button",
                    text = label,
                    on_activate = function(context)
                        local player = context.player
                        if label == "Rename" then
                            player.ui.rename_text = selected_item(context).name
                            player.ui.rename_open = true
                        else
                            context.events.emit("inventory_equip", {
                                entity = player,
                                index = player.ui.selected_slot,
                                item = selected_item(context),
                                map = context.map,
                            })
                        end
                        player.ui.item_actions_open = false
                    end,
                    on_hover = function(context)
                        context.player.ui.action_hint = label
                    end,
                }
            end
        },
    },
})

UI.register("rename_item", {
    order = 130,
    title = "Rename Item",
    position = function(_, widget, widgets)
        for _, built in ipairs(widgets) do
            if built.id == "item_actions" then
                return built.x, UI.below(widgets, "item_actions")
            end
        end
        -- item_actions closes when renaming starts; take over its slot
        return UI.left_of(widgets, "inventory", widget), UI.align_y_with(widgets, "inventory")
    end,
    modal = true,
    visible = function(context)
        return context.player.ui.rename_open and selected_item(context) ~= nil
    end,
    actions = {
        ui_close = function(context) context.player.ui.rename_open = false end,
    },
    children = {
        { type = "input", id = "name", label = "Name: ", max_length = 40,
            value = function(context) return context.player.ui.rename_text end,
            on_change = function(context, control, event)
                context.player.ui.rename_text = event.value
            end,
            on_submit = function(context, control)
                selected_item(context).name = control.current_value
                context.player.ui.rename_open = false
            end },
    },
})
```

Open the action menu from any gameplay callback by setting
`player.ui.item_actions_open = true`. Its visibility predicate owns when it
appears. Application actions (renaming, equipping, opening another menu) belong
in callbacks, not in the generic UI dispatcher.

## Controls

Children are vertically arranged inside the existing panel style in both text
and sprite rendering modes.

| Type | Configuration |
| --- | --- |
| `text` (default) | `text` or `label`, not focusable |
| `button` | `text` or `label`, selectable and activatable |
| `input` | `label`, optional `value`, optional `max_length` (UTF-8 bytes) |
| `list` | `items` and `item(item, index, context)` returning a child control |

`children`, `items`, `text`, `label`, `value`, `color`, `visible`, and `enabled`
can be functions evaluated with the current context. Lists can return buttons,
inputs, text, or nested lists. Give controls and list entries stable, unique
`id`s, especially if the items can change order. Otherwise their position is
used as their identity. Hidden controls are omitted, disabled controls render
gray and cannot receive focus or pointer events.

Text and button controls also support `segments`, an array of
`{ text = "...", color = Colors.blue }` spans for mixed-color content on one
line. The array and each span's text/color can be functions of the context.
Use `selected` to bind selection to gameplay state, `prefix` to customize the
selection marker, and `prefix_color` to style it independently.

A control's `children` appear immediately below it. For example, an
interaction button can include descriptive text children only while selected;
those text children do not participate in keyboard navigation.

Inputs without `value` store their text in the owning player's UI state.
For a controlled input, update your backing value in `on_change`.
Backspace removes a complete UTF-8 character. Input fields submit on
`ui_submit` (Enter), not `ui_accept` (E/Enter), so typing E remains possible.
Use `ui_close` (Escape), rather than `ui_cancel` (Q/Escape), for an editor's
close action so Q can also be typed.

### Callbacks

Callbacks receive `(context, control, event)`:

- `on_select`: selection by navigation, click, or initial focus.
- `on_focus`, `on_blur`: keyboard focus changes.
- `on_hover`, `on_leave`: pointer enters/leaves.
- `on_press`, `on_release`: primary mouse button or the acceptance action.
- `on_activate`: button accepted by keyboard, or pressed and released over
  the same control.
- `on_change`: input edited, `event.value` is the new text.
- `on_submit`: input accepted, `control.current_value` is the current text.

Keyboard activation occurs on press, preserving existing game interactions.
Pointer activation occurs on release, releasing outside the pressed control
does not activate it. Hidden/unregistered controls cannot receive a pending
activation. Losing window focus clears focus and pending presses.

The game supplies `player`, `world`, `map`, `logger`, and `events` in the input
context. The render context also includes `mods`. Callback failures propagate
normally rather than being swallowed.

## Widget behavior and navigation

- `visible(context)` controls visibility, `modal = true` blocks input to lower
  widgets and gameplay while visible. Higher `order` widgets are on top.
- `active(context)` controls keyboard routing, useful for multiple panes.
  Clicking an inactive pane's control can select it through `on_select`.
- Up/Down navigate enabled controls in the focused widget, Tab advances and
  wraps. Buttons accept `ui_accept` by default. `accept_action` overrides it.
- `actions = { action_name = callback }` handles widget-level actions. These
  receive `(context, built_widget, event)`. Return `false` to continue normal
  control handling, any other return consumes the action.
- `consume_actions = { "action_name" }` blocks selected actions even when a
  widget has no enabled controls.
- `UI.focus(context, widget_id, control_id)` chooses keyboard focus. Generated
  IDs include their parents: `item_actions/actions/Equip`, for example.
  If focus disappears, the next eligible widget/control is selected.
- `UI.unregister(id)` removes a widget. Registering an existing ID replaces it.

All navigation uses the rebindable actions in `core.input_map`, never raw keys.
Modal editors prevent letters bound to movement from reaching gameplay.

## Positioning UI Elements/Widgets

Every widget resolves to a screen position when it is built. There are two
ways to supply it:

- `x` and `y` fields: fixed top-left screen coordinates. Each can also be a function
  `(context, widget)` returning a number, evaluated when the widget is built.
  Both default to `0`.
- `position = function(context, widget, widgets)`: returns `x, y`. Use this to
  place a widget relative to the screen or to other widgets. Returning `nil`
  for either coordinate keeps the value from the `x`/`y` fields.

`position` takes precedence over `x`/`y`. Its `widget` argument is the built
widget (already measured), and `widgets` is the list of widgets positioned so
far this frame. Widgets are processed in ascending `order`, so a widget can
only anchor against widgets with a **lower** `order` than its own. Anchoring
against a widget that is not currently visible falls back to the helper's
default, so provide your own fallback when the anchor can disappear.

### Layout helpers

All helpers live on the `UI` table and respect `UI.layout`
(`margin`, `gutter`, `row_gap`, `right_column_width`):

| Helper | Returns |
| --- | --- |
| `UI.top_y(offset)` | A `y` at the top margin, plus optional `offset`. |
| `UI.bottom_y(offset)` | A `y` at the bottom margin, moved upward by optional `offset`. |
| `UI.left_column_start_x()` | The left margin, where the left column starts. |
| `UI.left_column_x(widget)` | An `x` that right-aligns `widget` against the reserved right column, one gutter apart. Used by the status/inventory column. |
| `UI.right_column_x(widget)` | An `x` that right-aligns `widget` against the screen edge. |
| `UI.right_column_start_x()` | The `x` where the reserved right column begins. |
| `UI.align_x_with(widgets, id, fallback)` | The `x` of widget `id`, or `fallback` (or `UI.left_column_start_x()`) when it is not visible. |
| `UI.align_y_with(widgets, id, fallback)` | The `y` of widget `id`, or `fallback` (or `UI.top_y()`) when it is not visible. |
| `UI.above(widgets, id, widget, spacing)` | A `y` that places `widget` above widget `id`, with `spacing` (default `UI.layout.row_gap`) between them; clamped to the top margin, or `UI.top_y()` when `id` is not visible. |
| `UI.below(widgets, id, spacing)` | A `y` just under widget `id` (`spacing` defaults to `UI.layout.row_gap`), or `UI.top_y()` when it is not visible. |
| `UI.left_of(widgets, id, widget, spacing)` | An `x` that places `widget` to the left of widget `id` (`spacing` defaults to `UI.layout.gutter`), clamped to the margin, or the margin when `id` is not visible. |
| `UI.right_of(widgets, id, widget, spacing)` | An `x` that places `widget` to the right of widget `id` (`spacing` defaults to `UI.layout.gutter`), clamped to the screen margins, or the left margin when `id` is not visible. |

Helpers taking a `widgets` argument expect the list passed to `position`;
`above`, `left_of`, and `right_of` measure the widget being placed;
`below`, `left_of`, and `right_of` also measure the target widget. These
measurements keep placements correct in both text and sprite rendering modes.
`above` leaves room for the placed widget's full height, and `below` starts
after the target's full height.

The built-in panels combine them like this:

```lua
-- Inventory: in the left column, under the status panel.
position = function(_, widget, widgets)
    return UI.left_column_x(widget), UI.below(widgets, "status")
end,

-- Chest loot: in the right column, level with the inventory.
position = function(_, widget, widgets)
    return UI.right_column_x(widget), UI.align_y_with(widgets, "inventory", UI.below(widgets, "status"))
end,
```

For example, set a widget a fixed distance above the bottom margin:

```lua
position = function()
    return UI.left_column_start_x(), UI.bottom_y(10)
end,
```

In most cases, prefer the built-in column and relative helpers over hard-coded
coordinates. The `widgets` list contains only earlier-positioned visible
widgets, so anchor widgets before the widget that uses them by giving them a
lower `order`.

The item action menu above anchors to the left of the inventory, and the
rename dialog stacks under the action menu, taking over its slot when the
menu has already closed.

## Existing builders

The core registers reusable widgets for status, inventory, item details, mods,
controls, level rewards, and interaction choices. Other modules register
context-specific widgets, such as chest contents and Wanderer dialogue. These
definitions are ordinary `UI.register` widgets: inspect or replace one by its
ID, or add another widget without changing the UI renderer. The core
definitions and shared builders are in `core/ui/widgets.lua`, gameplay actions
are in `core/ui/game_actions.lua`.

Use the shared inventory helpers when building an inventory-style panel:

- `UI.inventory_children(items, selected_slot, options)` returns child
  definitions for the item list and an empty-state label. `options.active`
  changes the selected-row marker, `options.empty_text` sets the empty label,
  and `options.control(index, item)` supplies a control definition for each
  item.
- `UI.inventory_panel(title, items, selected_slot, options)` builds and returns
  a boxed inventory panel. Its options include `active`, `width`,
  `min_height`, `empty_text`, and the same per-item `control` callback.
- `UI.status(player)` and `UI.inventory(player)` build the standard status and
  inventory panels for a player. For registered widgets, prefer returning
  children from `children(context)` so controls participate in the common
  navigation and input handling.

For a custom panel, `UI.box(title, width, height, content, options)` wraps
content rows in the standard frame. The width and height are minimums, except
that a height of `1` creates a collapsed title bar. Rows are arrays of text
segments. A segment has `text` and may have `color`. To make a row interactive,
attach a control definition as `row.control`. `UI.box` carries it to the
rendered row, where it can be collected and dispatched. A control needs a
stable string `id` and may specify `type`, `enabled`, `selected`,
`accept_action`, and callbacks.

Example custom builder:

```lua
UI.register("summary", {
    order = 40,
    build = function(context, UI)
        local content = { { { text = "Custom content" } } }
        return UI.box("Summary", 24, 3, content)
    end,
})
```