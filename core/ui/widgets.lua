local Registry = require("core.registry")
local RarityColors = require("core.render.raritycolors")
local Colors = require("core.render.colors")
local Geometry = require("core.render.ui_geometry")
local Controls = require("core.ui.controls")
local Actions = require("core.ui.game_actions")


local UI = {}

UI.widgets = {}
UI.widget_order = {}
UI._next_widget_order = 0
UI.layout = {
    margin = 5,
    gutter = 5,
    row_gap = 5,
    right_column_width = 32,
}

local function normalize_context(context)
    if context and context.player then
        return context
    end

    return {
        player = context
    }
end

local function resolve_value(value, context, widget)
    if type(value) == "function" then
        return value(context, widget)
    end

    return value
end

local function is_list(value)
    return type(value) == "table" and value[1] ~= nil
end

local function title_case(text)
    local words = {}

    for part in tostring(text):gmatch("[^_]+") do
        table.insert(words, part:sub(1, 1):upper() .. part:sub(2):lower())
    end

    return table.concat(words, " ")
end

local function get_stat_definition(stat)
    local Stats = Registry.resolve("components", "stats")
    return Stats.get_definition(stat) or {
        key = stat,
        label = title_case(stat)
    }
end

local function format_bonus(amount)
    if amount >= 0 then
        return "+" .. tostring(amount)
    end

    return tostring(amount)
end

local function get_ratio_color(current, maximum, mode)
    if maximum <= 0 then
        return Colors.reset
    end

    local ratio = current / maximum

    if mode == "usage" then
        if ratio >= 0.85 then
            return Colors.red
        elseif ratio >= 0.6 then
            return Colors.yellow
        end

        return Colors.green
    end

    if ratio < 0.3 then
        return Colors.red
    elseif ratio < 0.6 then
        return Colors.yellow
    end

    return Colors.green
end

local function wrap_text(text, width)
    local lines = {}
    local normalized = tostring(text or "")

    if normalized == "" then
        return { "" }
    end

    for paragraph in normalized:gmatch("[^\n]+") do
        local current = ""

        for word in paragraph:gmatch("%S+") do
            local candidate = current == "" and word or (current .. " " .. word)

            if #candidate <= width then
                current = candidate
            else
                if current ~= "" then
                    table.insert(lines, current)
                end

                if #word <= width then
                    current = word
                else
                    local start_index = 1

                    while start_index <= #word do
                        table.insert(lines, word:sub(start_index, start_index + width - 1))
                        start_index = start_index + width
                    end

                    current = ""
                end
            end
        end

        if current ~= "" then
            table.insert(lines, current)
        end
    end

    if #lines == 0 then
        table.insert(lines, "")
    end

    return lines
end

local function get_font()
    if love and love.graphics and love.graphics.getFont then
        return love.graphics.getFont()
    end

    return nil
end

local function get_screen_size()
    if love and love.graphics and love.graphics.getDimensions then
        return love.graphics.getDimensions()
    end

    return 800, 600
end

local function get_line_height()
    local font = get_font()

    if font then
        return font:getHeight() + 3
    end

    return 19
end

local function measure_text_width(text)
    local normalized = tostring(text or "")
    local font = get_font()

    if font then
        return font:getWidth(normalized)
    end

    return #normalized * 8
end

local function measure_widget(widget)
    local settings = UI._layout_settings or G_settings
    local font = get_font()
    if font and settings and settings.sprite_rendering then
        return Geometry.measure(widget, font, settings)
    end

    local width = 0
    local line_count = widget.lines and #widget.lines or 0

    for _, row in ipairs(widget.lines or {}) do
        local row_width = 0

        for _, segment in ipairs(row) do
            row_width = row_width + measure_text_width(segment.text)
        end

        width = math.max(width, row_width)
    end

    return {
        width = width,
        height = line_count * get_line_height(),
    }
end

local function find_widget(widgets, id)
    for _, widget in ipairs(widgets or {}) do
        if widget.id == id then
            return widget
        end
    end

    return nil
end

local function measure_box_width(width)
    local settings = UI._layout_settings or G_settings
    local font = get_font()
    if font and settings and settings.sprite_rendering then
        local box = UI.box(nil, width, 3, {})
        return Geometry.measure({ lines = box }, font, settings).width
    end

    return measure_text_width(string.rep(" ", math.max(0, width or 0)))
end

local function measure_row_text_width(row)
    local width = 0

    for _, segment in ipairs(row or {}) do
        width = width + #tostring(segment.text or "")
    end

    return width
end

local function measure_content_text_width(content)
    local width = 0

    for _, row in ipairs(content or {}) do
        width = math.max(width, measure_row_text_width(row))
    end

    return width
end

function UI.top_y(offset)
    return UI.layout.margin + (offset or 0)
end

function UI.bottom_y(offset)
    local _, screen_height = get_screen_size()
    return screen_height - UI.layout.margin - (offset or 0)
end

function UI.left_column_x(widget)
    local screen_width = get_screen_size()
    local widget_width = measure_widget(widget).width
    local reserved_width = UI._right_column_width or measure_box_width(UI.layout.right_column_width)

    return math.max(
        UI.layout.margin,
        screen_width - UI.layout.margin - reserved_width - UI.layout.gutter - widget_width
    )
end

function UI.right_column_x(widget)
    local screen_width = get_screen_size()
    local widget_width = measure_widget(widget).width

    return math.max(UI.layout.margin, screen_width - UI.layout.margin - widget_width)
end

function UI.left_column_start_x()
    return UI.layout.margin
end

function UI.right_column_start_x()
    local screen_width = get_screen_size()
    local reserved_width = UI._right_column_width or measure_box_width(UI.layout.right_column_width)

    return math.max(UI.layout.margin, screen_width - UI.layout.margin - reserved_width)
end

function UI.align_y_with(widgets, id, fallback)
    local target = find_widget(widgets, id)

    if target and target.y then
        return target.y
    end

    return fallback or UI.top_y()
end

function UI.align_x_with(widgets, id, fallback)
    local target = find_widget(widgets, id)

    if target and target.x then
        return target.x
    end

    return fallback or UI.left_column_start_x()
end

function UI.above(widgets, id, widget, spacing)
    local target = find_widget(widgets, id)

    if not target then
        return UI.top_y()
    end

    return math.max(
        UI.layout.margin,
        (target.y or UI.top_y()) - measure_widget(widget).height - (spacing or UI.layout.row_gap)
    )
end

function UI.below(widgets, id, spacing)
    local target = find_widget(widgets, id)

    if not target then
        return UI.top_y()
    end

    return (target.y or UI.top_y()) + measure_widget(target).height + (spacing or UI.layout.row_gap)
end

function UI.left_of(widgets, id, widget, spacing)
    local target = find_widget(widgets, id)

    if not target then
        return UI.layout.margin
    end

    return math.max(
        UI.layout.margin,
        (target.x or UI.layout.margin) - (spacing or UI.layout.gutter) - measure_widget(widget).width
    )
end

function UI.right_of(widgets, id, widget, spacing)
    local target = find_widget(widgets, id)

    if not target then
        return UI.left_column_start_x()
    end

    local screen_width = get_screen_size()
    local widget_width = measure_widget(widget).width
    local target_right = (target.x or UI.layout.margin) + measure_widget(target).width

    return math.max(
        UI.layout.margin,
        math.min(
            screen_width - UI.layout.margin - widget_width,
            target_right + (spacing or UI.layout.gutter)
        )
    )
end

local function get_ordered_bonus_keys(bonuses)
    local Stats = Registry.resolve("components", "stats")
    local ordered = {}
    local seen = {}

    for _, definition in ipairs(Stats.definitions) do
        if bonuses[definition.key] ~= nil then
            table.insert(ordered, definition.key)
            seen[definition.key] = true
        end
    end

    local extras = {}

    for stat in pairs(bonuses) do
        if not seen[stat] then
            table.insert(extras, stat)
        end
    end

    table.sort(extras)

    for _, stat in ipairs(extras) do
        table.insert(ordered, stat)
    end

    return ordered
end

local function selected_inventory_item(player)
    if not player or not player.ui then
        return nil, nil
    end

    if player.ui.chest_open and player.ui.chest_target and player.ui.inventory_focus == "chest" then
        local chest = player.ui.chest_target
        local chest_items = chest.loot_table
            and chest.loot_table.inventory
            and chest.loot_table.inventory.items
            or {}

        return chest_items[player.ui.chest_selected_slot], chest.name or "Chest Item"
    end

    if player.ui.inventory_open and player.inventory and player.inventory.items then
        return player.inventory.items[player.ui.selected_slot], "Item Details"
    end

    return nil, nil
end

local function text(content, color)
    return { type = "text", text = content, color = color or Colors.reset }
end

local function segments(...)
    return { type = "text", segments = { ... } }
end

local function status_children(player)
    local StatSystem = Registry.resolve("systems", "stats")
    local Stats = Registry.resolve("components", "stats")
    local children = {}
    local compact_entries = {}
    table.insert(children, segments(
        { text = string.format(" %-8s", "CLASS"), color = Colors.reset },
        { text = string.format(" %-8s", player.stats.class), color = Colors.blue }
    ))
    table.insert(children, segments(
        { text = string.format(" %-8s", "XP"), color = Colors.reset },
        { text = string.format("%4.2f/%4.2f", player.experience or 0, player.experience_to_next_level or (5 + (player.level or 1))), color = Colors.blue }
    ))
    for _, definition in ipairs(Stats.definitions) do
        local total = StatSystem.get(player.stats, definition.key)

        if definition.current then
            local current = player.stats.current[definition.key] or 0
            local color = get_ratio_color(current, total, definition.current_mode)

            table.insert(children, segments(
                { text = string.format(" %-8s", definition.label), color = Colors.reset },
                { text = string.format("%2d/%2d", current, total), color = color }
            ))
        else
            table.insert(compact_entries, {
                label = definition.label,
                value = tostring(total),
                color = total > 0 and Colors.blue or Colors.reset
            })
        end
    end

    for i = 1, #compact_entries, 2 do
        local left = compact_entries[i]
        local right = compact_entries[i + 1]
        local fields = {
            { text = string.format(" %-4s", left.label), color = Colors.reset },
            { text = string.format("%3s", left.value), color = left.color }
        }

        if right then
            table.insert(fields, { text = "  ", color = Colors.reset })
            table.insert(fields, { text = string.format("%-4s", right.label), color = Colors.reset })
            table.insert(fields, { text = string.format("%3s", right.value), color = right.color })
        end

        table.insert(children, { type = "text", segments = fields })
    end

    return children
end

local function interaction_children(player)
    local options = player.ui.interaction_options or {}
    local selected_index = player.ui.interaction_selected_index or 1
    return {
        {
            type = "list",
            id = "options",
            items = options,
            item = function(option, index)
                local selected = index == selected_index
                local details = {}
                if selected and option.description then
                    for _, line in ipairs(wrap_text(option.description, 34)) do
                        table.insert(details, text("    " .. line, Colors.gray))
                    end
                end
                return {
                    id = tostring(index),
                    identity = option,
                    type = "button",
                    text = option.label,
                    selected = selected,
                    prefix_color = Colors.reset,
                    color = selected and Colors.yellow or Colors.reset,
                    on_select = function(context) context.player.ui.interaction_selected_index = index end,
                    on_activate = function(context) Actions.close_interaction(context, option) end,
                    children = details,
                }
            end,
        },
        text(" UP/DOWN select  E/ENTER choose", Colors.gray),
        text(" ESC close", Colors.gray),
    }
end

local function item_detail_children(item)
    if not item then
        return { text(" Select an item to inspect", Colors.gray) }
    end

    local content = {}
    local rarity_color = RarityColors[item.rarity] or Colors.reset
    local rarity = title_case(item.rarity or "unknown")
    local description = item.description

    if description == "" then
        description = "No description"
    end

    table.insert(content, text(item.name or "Unknown Item", rarity_color))
    table.insert(content, segments(
        { text = " RARITY ", color = Colors.reset },
        { text = rarity, color = rarity_color }
    ))
    table.insert(content, segments(
        { text = " SIZE    ", color = Colors.reset },
        { text = tostring(item.size or 0), color = Colors.blue }
    ))

    if item.item_type or #((item.equipment_slots or {})) > 0 then
        local Stats = Registry.resolve("components", "stats")
        local slots = Stats.resolve_equipment_slots(item)
        local slot_names = {}
        local slot_counts = {}

        for _, slot in ipairs(slots) do
            local family = tostring(slot):gsub("_%d+$", "")
            slot_counts[family] = (slot_counts[family] or 0) + 1
        end

        for family, count in pairs(slot_counts) do
            local label = Stats.equipment_slot_names[family] or title_case(family)
            table.insert(slot_names, count > 1 and (label .. " (" .. count .. ")") or label)
        end

        local slot_text = #slot_names > 0
            and table.concat(slot_names, ", ")
            or "None"

        table.insert(content, segments(
            { text = " SLOT    ", color = Colors.reset },
            { text = slot_text, color = Colors.blue }
        ))
    end

    if item.equipped then
        table.insert(content, text(" Equipped", Colors.green))
    end

    if item.item_type == "weapon" then
        local range = item.range or { 1, 1 }
        table.insert(content, text((" RANGE   %d-%d"):format(range[1], range[2]), Colors.blue))
        table.insert(content, text((" ACC     %d%%"):format(item.accuracy or 100), Colors.blue))
        table.insert(content, text((" COOLDOWN %d turns"):format(item.atk_speed or 0), Colors.blue))
    end

    table.insert(content, text(" DESC"))

    for _, line in ipairs(wrap_text(description, 30)) do
        table.insert(content, text(" " .. line, Colors.gray))
    end

    table.insert(content, text(" BONUSES"))

    local bonus_keys = get_ordered_bonus_keys(item.bonuses or {})

    if #bonus_keys == 0 then
        table.insert(content, text(" none", Colors.gray))
    else
        for _, stat in ipairs(bonus_keys) do
            local definition = get_stat_definition(stat)

            table.insert(content, segments(
                { text = string.format(" %-8s", definition.label), color = Colors.reset },
                { text = format_bonus(item.bonuses[stat]), color = Colors.blue }
            ))
        end
    end

    return content
end

local function find_level_up_tab(player, tabs)
    for _, tab in ipairs(tabs or {}) do
        if tab.id == player.ui.level_up_tab then
            return tab
        end
    end

    return tabs and tabs[1] or nil
end

local function append_level_up_details(children, entry, player)
    local StatSystem = Registry.resolve("systems", "stats")
    if not entry then
        return
    end

    table.insert(children, text(" DETAILS"))

    if entry.kind == "stat" then
        local current = StatSystem.get(player.stats, entry.id)

        table.insert(children, text(string.format(" %s %d -> %d", entry.label, current, current + 1), Colors.blue))
    else
        table.insert(children, text(string.format(" %s [%s]", entry.label or entry.name or "Unknown", string.upper(entry.kind or "skill")), Colors.blue))

        for _, line in ipairs(wrap_text(entry.description or "No description", 42)) do
            table.insert(children, text(" " .. line, Colors.gray))
        end

        if entry.cost and next(entry.cost) ~= nil then
            table.insert(children, text(" COST"))

            for _, stat in ipairs(get_ordered_bonus_keys(entry.cost)) do
                local definition = get_stat_definition(stat)

                table.insert(children, segments(
                    { text = string.format(" %-8s", definition.label), color = Colors.reset },
                    { text = format_bonus(entry.cost[stat]), color = Colors.red }
                ))
            end
        end

        if entry.bonuses and next(entry.bonuses) ~= nil then
            table.insert(children, text(" BONUSES"))

            for _, stat in ipairs(get_ordered_bonus_keys(entry.bonuses)) do
                local definition = get_stat_definition(stat)

                table.insert(children, segments(
                    { text = string.format(" %-8s", definition.label), color = Colors.reset },
                    { text = format_bonus(entry.bonuses[stat]), color = Colors.green }
                ))
            end
        end
    end

    table.insert(children, segments(
        { text = " E/ENTER choose  Q close", color = Colors.gray },
        { text = " LEFT/RIGHT switch tabs", color = Colors.gray }
    ))
end

local function level_up_children(player)
    local ClassSystem = Registry.resolve("systems", "class")
    local children = {}
    local tabs = ClassSystem.get_level_up_choices(player) or {}
    local active_tab = find_level_up_tab(player, tabs)

    table.insert(children, text(string.format(" Level %d reached", player.level or 1), Colors.green))

    if #tabs == 0 then
        table.insert(children, text(" No rewards available right now", Colors.gray))
        table.insert(children, segments(
            { text = " Q close", color = Colors.gray },
            { text = " LEFT/RIGHT switch tabs", color = Colors.gray }
        ))
        return children
    end

    for _, tab in ipairs(tabs) do
        local label = string.format(" %s [%d] ", tab.label, tab.pending)
        local color = tab.id == player.ui.level_up_tab and Colors.cursor or Colors.reset

        table.insert(children, text(label, color))
    end

    table.insert(children, text(" OPTIONS"))

    if active_tab and #active_tab.entries > 0 then
        table.insert(children, {
            type = "list",
            id = active_tab.id,
            items = active_tab.entries,
            item = function(entry, index)
                local selected = index == player.ui.level_up_selected_index
                return {
                    id = tostring(index),
                    identity = entry.kind .. "/" .. entry.id,
                    type = "button",
                    selected = selected,
                    color = selected and Colors.cursor or Colors.reset,
                    segments = {
                        { text = entry.label or entry.name or entry.id or "Unknown" },
                        { text = entry.kind == "stat" and " +1" or (" [" .. string.upper(entry.kind or "skill") .. "]"),
                            color = Colors.gray },
                    },
                    on_select = function(context) context.player.ui.level_up_selected_index = index end,
                    on_activate = function(context) Actions.choose_level(context, entry) end,
                }
            end,
        })
    else
        table.insert(children, text(" No choices in this tab yet", Colors.gray))
    end

    if active_tab then
        append_level_up_details(children, active_tab.entries[player.ui.level_up_selected_index], player)
    end

    return children
end

local function mod_children(mods)
    local content = {}
    local title_width = 30

    if not mods or #mods == 0 then
        table.insert(content, text(" No mods loaded", Colors.gray))

        return content
    end

    for _, manifest in ipairs(mods) do
        local version_text = " v" .. (manifest.version or "0.0.0")
        local name = manifest.name or manifest.id or "Unknown Mod"
        local wrapped_name = wrap_text(name, math.max(1, title_width - #version_text))

        table.insert(content, segments(
            { text = wrapped_name[1], color = Colors.blue },
            { text = version_text, color = Colors.gray }
        ))

        for i = 2, #wrapped_name do
            table.insert(content, text(wrapped_name[i], Colors.blue))
        end

        for _, line in ipairs(wrap_text(manifest.description or "No description", 28)) do
            table.insert(content, text(" " .. line, Colors.gray))
        end
    end

    return content
end

function UI.register(id, widget)
    assert(type(id) == "string" and id ~= "", "UI widget id must be a non-empty string")
    assert(type(widget) == "table", ("UI widget '%s' must be a table"):format(id))
    assert(type(widget.build) == "function" or widget.children ~= nil,
        ("UI widget '%s' must define build(context, UI) or children"):format(id))

    local existing = UI.widgets[id]

    if existing and existing._slot then
        widget._slot = existing._slot
    else
        UI._next_widget_order = UI._next_widget_order + 1
        widget._slot = UI._next_widget_order
        table.insert(UI.widget_order, id)
    end

    widget.id = id
    widget.order = widget.order or 0

    UI.widgets[id] = widget

    return widget
end

function UI.unregister(id)
    if not UI.widgets[id] then
        return
    end

    UI.widgets[id] = nil

    for i, widget_id in ipairs(UI.widget_order) do
        if widget_id == id then
            table.remove(UI.widget_order, i)
            break
        end
    end
end

function UI.clear_widgets()
    UI.widgets = {}
    UI.widget_order = {}
    UI._next_widget_order = 0
end

function UI.build_widget(id, context)
    context = normalize_context(context)

    local definition = UI.widgets[id]
    if not definition then
        return nil
    end

    local visible = definition.visible

    if visible ~= nil then
        visible = resolve_value(visible, context)

        if not visible then
            return nil
        end
    end

    local built
    if definition.build then
        built = definition.build(context, UI)
    else
        local rows = Controls.build(definition.children, context, id)
        built = UI.box(resolve_value(definition.title, context), resolve_value(definition.width, context) or 24,
            resolve_value(definition.height, context, rows) or (#rows + 2), rows, { background = definition.background })
    end
    if not built then
        return nil
    end

    local widget

    if built.lines then
        widget = built
    elseif is_list(built) then
        widget = {
            lines = built
        }
    else
        return nil
    end

    widget.id = widget.id or id
    widget.order = widget.order or definition.order or 0
    widget.x = widget.x or resolve_value(definition.x, context, widget) or 0
    widget.y = widget.y or resolve_value(definition.y, context, widget) or 0
    widget.definition = definition
    widget.controls = Controls.collect(widget.lines)

    return widget
end

function UI.build(context, settings)
    context = normalize_context(context)
    UI._layout_settings = settings or context.settings or G_settings
    UI._right_column_width = nil

    local built_widgets = {}
    local ids = {}

    for _, id in ipairs(UI.widget_order) do
        if UI.widgets[id] then
            table.insert(ids, id)
        end
    end

    table.sort(ids, function(left_id, right_id)
        local left = UI.widgets[left_id]
        local right = UI.widgets[right_id]

        if left.order ~= right.order then
            return left.order < right.order
        end

        return left._slot < right._slot
    end)

    local pending_widgets = {}
    UI._right_column_width = measure_box_width(UI.layout.right_column_width)
    for _, id in ipairs(ids) do
        local widget = UI.build_widget(id, context)
        if widget and widget.lines then
            table.insert(pending_widgets, { widget = widget, definition = UI.widgets[id] })
            if UI._layout_settings and UI._layout_settings.sprite_rendering and UI.widgets[id].column == "right" then
                UI._right_column_width = math.max(UI._right_column_width, measure_widget(widget).width)
            end
        end
    end

    for _, entry in ipairs(pending_widgets) do
        local widget = entry.widget
        local definition = entry.definition
        if definition.position then
            local x, y = definition.position(context, widget, built_widgets)

            if x ~= nil then
                widget.x = x
            end

            if y ~= nil then
                widget.y = y
            end
        end

        table.insert(built_widgets, widget)
    end

    return built_widgets
end

function UI.box(title, width, height, content, options)
    content = content or {}
    options = options or {}

    local min_width = math.max(1, width or 1)
    local min_height = math.max(1, height or 1)
    local title_width = 0

    if title then
        title_width = #(" " .. title .. " ") + 3
    end

    width = math.max(min_width, measure_content_text_width(content) + 2, title_width)

    if min_height == 1 then
        height = 1
        width = math.max(width, title and (#(" " .. title .. " ") + 4) or 4)
    else
        height = math.max(min_height, #content + 2)
    end

    if height == 1 then
        local titleText = title and (" " .. title .. " ") or ""
        local remaining = math.max(0, width - #titleText - 4)

        local lines = {
            {
                {
                    text = "╶─" ..
                        titleText ..
                        string.rep("─", remaining) ..
                        "╴",
                    color = Colors.reset
                }
            }
        }

        if options.background then
            return {
                lines = lines,
                background = options.background,
            }
        end

        return lines
    end

    local innerWidth = math.max(0, width - 2)
    local innerHeight = math.max(0, height - 2)

    local lines = {}

    if title then
        local titleText = " " .. title .. " "
        local remaining = math.max(
            0,
            innerWidth - #titleText - 1
        )

        table.insert(lines, {
            {
                text = "╭─" ..
                    titleText ..
                    string.rep("─", remaining) ..
                    "╮",
                color = Colors.reset
            }
        })
    else
        table.insert(lines, {
            {
                text = "╭" ..
                    string.rep("─", innerWidth) ..
                    "╮",
                color = Colors.reset
            }
        })
    end

    local renderedRows = 0

    for i = 1, math.min(#content, innerHeight) do
        local row = content[i]

        local line = {
            { text = "│", color = Colors.reset }
        }
        line.control = row.control

        local contentWidth = 0

        for _, segment in ipairs(row) do
            table.insert(line, segment)
            contentWidth = contentWidth + #segment.text
        end

        table.insert(line, {
            text = string.rep(
                " ",
                math.max(0, innerWidth - contentWidth)
            ),
            color = Colors.reset
        })

        table.insert(line, {
            text = "│",
            color = Colors.reset
        })

        table.insert(lines, line)

        renderedRows = renderedRows + 1
    end

    for _ = 1, innerHeight - renderedRows do
        table.insert(lines, {
            {
                text = "│" ..
                    string.rep(" ", innerWidth) ..
                    "│",
                color = Colors.reset
            }
        })
    end

    table.insert(lines, {
        {
            text = "╰" ..
                string.rep("─", innerWidth) ..
                "╯",
            color = Colors.reset
        }
    })

    if options.background then
        return {
            lines = lines,
            background = options.background,
        }
    end

    return lines
end

function UI.inventory_panel(title, items, selected_slot, options)
    options = options or {}

    local content = {}
    local active = options.active or false
    local min_height = options.min_height or 7
    local width = options.width or 24
    local empty_text = options.empty_text or "(empty)"
    local display_title = active and (title .. " *") or title

    items = items or {}

    for i, item in ipairs(items) do
        local prefix = "  "

        if i == selected_slot then
            prefix = active and "> " or ": "
        end

        local color = RarityColors[item.rarity] or Colors.reset
        local name = item.name

        if item.equipped then
            name = "[" .. item.name .. "]"
        end

        local row = {
            { text = prefix, color = Colors.reset },
            { text = name, color = color }
        }
        if options.control then
            row.control = options.control(i, item)
        end
        table.insert(content, row)
    end

    if #items == 0 then
        table.insert(content, {
            { text = empty_text, color = Colors.gray }
        })
    end

    return UI.box(
        display_title,
        width,
        math.max(#content, min_height),
        content
    )
end

function UI.inventory_children(items, selected_slot, options)
    items = items or {}
    options = options or {}
    return {
        {
            type = "list",
            id = "items",
            items = items,
            item = function(item, index)
                local child = options.control and options.control(index, item) or { type = "text" }
                child.id = child.id or tostring(index)
                child.text = item.equipped and ("[" .. item.name .. "]") or item.name
                child.color = RarityColors[item.rarity] or Colors.reset
                child.selected = index == selected_slot
                child.prefix = index == selected_slot and (options.active and "> " or ": ") or "  "
                child.prefix_color = Colors.reset
                return child
            end,
        },
        {
            type = "text",
            id = "empty",
            text = options.empty_text or "(empty)",
            color = Colors.gray,
            visible = #items == 0,
        },
    }
end

function UI.status(player)
    local rows = Controls.build(status_children(player), { player = player }, "status")

    return UI.box("Status", 24, #rows + 2, rows)
end

function UI.inventory(player)
    local active = not player.ui.chest_open or player.ui.inventory_focus == "player"
    local children = UI.inventory_children(player.inventory.items, player.ui.selected_slot, {
        active = active,
        control = function(index, item) return Actions.inventory_control(index, item, "player") end,
    })
    local rows = Controls.build(children, { player = player }, "inventory")
    return UI.box(active and "Inventory *" or "Inventory", 24, 7, rows)
end

UI.register("status", {
    order = 10,
    title = "Status",
    width = 24,
    position = function(_, widget)
        return UI.left_column_x(widget), UI.top_y()
    end,
    visible = function(context)
        return context.player and context.player.stats
    end,
    children = function(context)
        return status_children(context.player)
    end,
})

UI.register("inventory", {
    order = 20,
    title = function(context)
        local ui = context.player.ui
        return ui.inventory_open and (not ui.chest_open or ui.inventory_focus == "player")
            and "Inventory *" or "Inventory"
    end,
    width = 24,
    height = function(context) return context.player.ui.inventory_open and 7 or 1 end,
    consume_actions = { "ui_up", "ui_down", "interact" },
    active = function(context)
        local ui = context.player and context.player.ui
        return ui and ui.inventory_open and (not ui.chest_open or ui.inventory_focus == "player")
    end,
    actions = {
        inventory_toggle = function(context)
            if context.player.ui.chest_open then Actions.close_chest(context, false)
            else context.player.ui.inventory_open = false end
        end,
        inventory_drop = function(context)
            if context.player.ui.chest_open then Actions.close_chest(context) else Actions.drop(context) end
        end,
        ui_cancel = function(context, _, event)
            if context.player.ui.chest_open then Actions.close_chest(context)
            elseif event.actions.inventory_drop then Actions.drop(context) end
        end,
        ui_right = function(context)
            if context.player.ui.chest_open then Actions.focus_inventory(context, "chest")
            else context.player.ui.selected_tile.x = math.min(3, context.player.ui.selected_tile.x + 1) end
        end,
        ui_left = function(context)
            if context.player.ui.chest_open then Actions.focus_inventory(context, "player")
            else context.player.ui.selected_tile.x = math.max(1, context.player.ui.selected_tile.x - 1) end
        end,
    },
    position = function(_, widget, widgets)
        return UI.left_column_x(widget), UI.below(widgets, "status")
    end,
    visible = function(context)
        return context.player and context.player.ui
    end,
    children = function(context)
        local player = context.player

        if not player.ui.inventory_open then return {} end
        return UI.inventory_children(player.inventory.items, player.ui.selected_slot, {
            active = not player.ui.chest_open or player.ui.inventory_focus == "player",
            control = function(index, item) return Actions.inventory_control(index, item, "player") end,
        })
    end,
})

UI.register("item_details", {
    order = 26,
    title = "Item Details",
    width = 32,
    height = 9,
    column = "right",
    position = function(context, widget, widgets)
        local player = context.player

        if player and player.ui and player.ui.chest_open then
            return UI.right_column_x(widget), UI.below(widgets, "chest_inventory")
        end

        return UI.right_column_x(widget), UI.align_y_with(widgets, "inventory", UI.below(widgets, "status"))
    end,
    visible = function(context)
        local player = context.player

        return player
            and player.ui
            and (player.ui.inventory_open or player.ui.chest_open)
    end,
    children = function(context)
        return item_detail_children(selected_inventory_item(context.player))
    end,
})

UI.register("mods", {
    order = 23,
    title = "Mods",
    width = 32,
    height = 7,
    column = "right",
    position = function(_, widget, widgets)
        return UI.right_column_x(widget), UI.align_y_with(widgets, "inventory", UI.below(widgets, "status"))
    end,
    visible = function(context)
        local player = context.player

        return context.mods
            and #context.mods > 0
            and player
            and player.ui
            and not player.ui.inventory_open
            and not player.ui.chest_open
    end,
    children = function(context)
        return mod_children(context.mods)
    end,
})

UI.register("level_up", {
    order = 100,
    title = "Level Up",
    width = 48,
    height = 16,
    background = { 0, 0, 0, 0.9 },
    modal = true,
    actions = {
        ui_left = function(context) Actions.cycle_level(context, -1) end,
        ui_right = function(context) Actions.cycle_level(context, 1) end,
        ui_cancel = Actions.close_level,
        level_up_toggle = Actions.close_level,
    },
    position = function(_, widget)
        local screen_width, screen_height = get_screen_size()
        local size = measure_widget(widget)

        return math.floor((screen_width - size.width) / 2), math.floor((screen_height - size.height) / 2)
    end,
    visible = function(context)
        local player = context.player

        return player
            and player.ui
            and player.ui.level_up_open
    end,
    children = function(context)
        return level_up_children(context.player)
    end,
})

UI.register("interaction", {
    order = 110,
    title = function(context)
        local target = context.player.ui.interaction_target
        return target and target.name or "Interact"
    end,
    width = 40,
    height = 8,
    background = { 0, 0, 0, 0.9 },
    modal = true,
    actions = {
        ui_cancel = function(context) Actions.close_interaction(context) end,
        ui_accept = function(context)
            if #context.player.ui.interaction_options == 0 then Actions.close_interaction(context)
            else return false end
        end,
    },
    position = function(_, widget)
        local screen_width, screen_height = get_screen_size()
        local size = measure_widget(widget)

        return math.floor((screen_width - size.width) / 2), math.floor((screen_height - size.height) / 2)
    end,
    visible = function(context)
        local player = context.player

        return player
            and player.ui
            and player.ui.interaction_open
    end,
    children = function(context)
        return interaction_children(context.player)
    end,
})

UI.register("controls", {
    order = 30,
    title = "Controls",
    width = 24,
    height = 7,
    position = function(_, widget, widgets)
        return UI.left_column_x(widget), UI.below(widgets, "inventory")
    end,
    visible = function(context)
        return context.player ~= nil
    end,
    children = function(context)
        local player = context.player
        local content

        if player and player.ui and player.ui.interaction_open then
            content = { " UP/DOWN   select", " E/ENTER   choose", " ESC       close" }
        elseif player and player.ui and player.ui.level_up_open then
            content = { " LEFT/RIGHT tab", " UP/DOWN   select", " E/ENTER   choose", " Q         close" }
        elseif player and player.ui and player.ui.chest_open then
            content = { " LEFT/RIGHT focus", " UP/DOWN   select", " E         transfer", " Q         close" }
        else
            content = { " E equip/interact", " I inventory", " L level rewards" }
        end

        return {
            {
                type = "list",
                id = "hints",
                items = content,
                item = function(hint) return text(hint) end,
            },
        }
    end,
})

return UI
