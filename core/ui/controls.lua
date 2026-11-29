local Colors = require("core.render.colors")
local Geometry = require("core.render.ui_geometry")
local Controls = {}

local function value(setting, context, control)
    if type(setting) == "function" then
        return setting(context, control)
    end
    return setting
end

local function state(context)
    local owner = context.player and context.player.ui or context
    owner.controls = owner.controls or { values = {} }
    return owner.controls
end

local function invoke(control, name, context, event)
    if control and control[name] then
        return control[name](context, control, event)
    end
end

function Controls.focus(context, widget_id, control_id)
    local current = state(context)
    current.widget = widget_id
    current.control = control_id
end

function Controls.build(children, context, widget_id)
    local rows = {}
    local current = state(context)
    local function append(definitions, prefix)
        for index, definition in ipairs(value(definitions, context) or {}) do
            assert(type(definition) == "table", "UI children must be control tables")
            local id = prefix .. "/" .. tostring(definition.id or index)
            if value(definition.visible, context, definition) ~= false then
                local kind = definition.type or "text"
                if kind == "list" then
                    local items = value(definition.items, context, definition) or {}
                    for item_index, item in ipairs(items) do
                        assert(type(definition.item) == "function", "UI lists require item(item, index, context)")
                        local child = definition.item(item, item_index, context)
                        local entry = {}
                        for key, setting in pairs(child) do entry[key] = setting end
                        entry.id = entry.id or item_index
                        append({ entry }, id)
                    end
                else
                    assert(kind == "text" or kind == "button" or kind == "input",
                        "Unknown UI control type: " .. tostring(kind))
                    local control = {}
                    for key, setting in pairs(definition) do control[key] = setting end
                    control.id = id
                    control.type = kind
                    control.enabled = value(definition.enabled, context, control) ~= false
                    local text
                    if kind == "input" then
                        text = value(definition.value, context, control)
                        if text == nil then text = current.values[id] or "" end
                        control.current_value = tostring(text)
                        text = tostring(value(definition.label, context, control) or "") .. control.current_value
                    else
                        text = value(definition.text or definition.label, context, control) or ""
                    end
                    local selected = value(definition.selected, context, control)
                    if selected == nil then selected = current.widget == widget_id and current.control == id end
                    local color = value(definition.color, context, control)
                        or (not control.enabled and Colors.gray or (selected and Colors.yellow or Colors.reset))
                    local prefix = value(definition.prefix, context, control)
                    if prefix == nil then prefix = kind == "text" and "" or (selected and "> " or "  ") end
                    local row = {}
                    if prefix ~= "" then
                        row[#row + 1] = {
                            text = tostring(prefix),
                            color = value(definition.prefix_color, context, control) or color,
                        }
                    end
                    local segments = value(definition.segments, context, control)
                    if segments then
                        for _, segment in ipairs(segments) do
                            row[#row + 1] = {
                                text = tostring(value(segment.text, context, control) or ""),
                                color = not control.enabled and Colors.gray
                                    or value(segment.color, context, control) or color,
                                sprite = segment.sprite,
                            }
                        end
                    else
                        row[#row + 1] = { text = tostring(text), color = color }
                    end
                    if kind ~= "text" then row.control = control end
                    table.insert(rows, row)
                    if definition.children then append(definition.children, id) end
                end
            end
        end
    end
    append(children, widget_id)
    return rows
end

function Controls.collect(lines)
    local result = {}
    local seen = {}
    for row, line in ipairs(lines or {}) do
        local control = line.control
        if control then
            assert(type(control.id) == "string", "UI controls require stable string ids")
            assert(not seen[control.id], "Duplicate UI control id: " .. control.id)
            seen[control.id] = true
            control.row = row
            result[#result + 1] = control
        end
    end
    return result
end

local function enabled_controls(widget)
    local result = {}
    for _, control in ipairs(widget.controls or {}) do
        if control.enabled ~= false then result[#result + 1] = control end
    end
    return result
end

local function select_control(current, widget, control, context, event, previous)
    local changed = current.focused_widget ~= widget.id
        or not current.focused_control or current.focused_control.id ~= control.id
    current.widget, current.control = widget.id, control.id
    invoke(control, "on_select", context, event)
    if changed then
        invoke(previous or current.focused_control, "on_blur", context, event)
        invoke(control, "on_focus", context, event)
    end
    current.focused_widget, current.focused_control = widget.id, control
end

local function action(event, name)
    return event.actions and event.actions[name] == true
end

local function activate(control, context, event)
    invoke(control, control.type == "input" and "on_submit" or "on_activate", context, event)
end

local function accept_action(control)
    return control.accept_action or (control.type == "input" and "ui_submit" or "ui_accept")
end

function Controls.dispatch(UI, context, event, settings)
    local widgets = UI.build(context, settings)
    settings = settings or UI._layout_settings
    local current = state(context)
    local modal_index
    for index, widget in ipairs(widgets) do
        if value(widget.definition.modal, context, widget) then modal_index = index end
    end
    local function available(index, widget, pointer)
        return (not modal_index or index >= modal_index)
            and (pointer or value(widget.definition.active, context, widget) ~= false)
    end
    local function locate(widget_id, control_id)
        for index, widget in ipairs(widgets) do
            if available(index, widget) and widget.id == widget_id then
                for _, control in ipairs(enabled_controls(widget)) do
                    if control.id == control_id then return widget, control end
                end
            end
        end
    end

    if event.type == "focuslost" then
        invoke(current.focused_control, "on_blur", context, event)
        invoke(current.hovered_control, "on_leave", context, event)
        current.widget, current.control, current.hover_widget, current.hover = nil, nil, nil, nil
        current.focused_widget, current.focused_control, current.hovered_control = nil, nil, nil
        current.pressed_widget, current.pressed, current.key_widget, current.key_control = nil, nil, nil, nil
        current.pressed_definition, current.pressed_identity, current.key_action = nil, nil, nil
        return true
    end

    if event.type == "keyreleased" then
        local pressed_widget, pressed = locate(current.key_widget, current.key_control)
        if current.key_action and action(event, current.key_action) then
            current.key_widget, current.key_control = nil, nil
            current.key_action = nil
            invoke(pressed, "on_release", context, event)
        end
        return pressed_widget ~= nil or modal_index ~= nil
    end

    if event.type == "mousemoved" or event.type == "mousepressed" or event.type == "mousereleased" then
        local hit_widget, hit
        local font = love.graphics.getFont()
        for index = #widgets, modal_index or 1, -1 do
            local widget = widgets[index]
            if available(index, widget, true) then
                local bounds = Geometry.measure(widget, font, settings)
                if event.x >= widget.x and event.x < widget.x + bounds.width
                    and event.y >= widget.y and event.y < widget.y + bounds.height then
                    for _, control in ipairs(enabled_controls(widget)) do
                        local rect = Geometry.control_bounds(widget, control, font, settings)
                        if event.x >= rect.x and event.x < rect.x + rect.width
                            and event.y >= rect.y and event.y < rect.y + rect.height then
                            hit_widget, hit = widget, control
                            break
                        end
                    end
                    break
                end
            end
        end
        if event.type == "mousemoved" then
            if not hit or current.hover_widget ~= hit_widget.id or current.hover ~= hit.id then
                invoke(current.hovered_control, "on_leave", context, event)
                invoke(hit, "on_hover", context, event)
            end
            current.hover_widget, current.hover = hit_widget and hit_widget.id, hit and hit.id
            current.hovered_control = hit
            return hit ~= nil or modal_index ~= nil
        elseif event.button ~= 1 then
            return modal_index ~= nil
        elseif event.type == "mousepressed" then
            if hit then
                local _, previous = locate(current.widget, current.control)
                select_control(current, hit_widget, hit, context, event, previous)
                current.pressed_widget, current.pressed = hit_widget.id, hit.id
                current.pressed_definition = hit_widget.definition
                current.pressed_identity = hit.identity
                invoke(hit, "on_press", context, event)
            end
            return hit ~= nil or modal_index ~= nil
        else
            local pressed_widget, pressed = locate(current.pressed_widget, current.pressed)
            if pressed_widget and (pressed_widget.definition ~= current.pressed_definition
                or pressed.identity ~= current.pressed_identity) then
                pressed_widget, pressed = nil, nil
            end
            current.pressed_widget, current.pressed = nil, nil
            current.pressed_definition, current.pressed_identity = nil, nil
            invoke(pressed, "on_release", context, event)
            if hit and pressed_widget and hit_widget.id == pressed_widget.id and hit.id == pressed.id then
                activate(hit, context, event)
            end
            return pressed ~= nil or hit ~= nil or modal_index ~= nil
        end
    end

    local widget, control = locate(current.widget, current.control)
    if control and (current.focused_widget ~= widget.id
        or not current.focused_control or current.focused_control.id ~= control.id) then
        select_control(current, widget, control, context, event)
    end
    if control and control.selected ~= nil and not value(control.selected, context, control) then
        for _, entry in ipairs(enabled_controls(widget)) do
            if value(entry.selected, context, entry) then
                select_control(current, widget, entry, context, event, control)
                control = entry
                break
            end
        end
    end
    if not widget then
        for index = #widgets, modal_index or 1, -1 do
            local candidate = widgets[index]
            if available(index, candidate) then
                local controls = enabled_controls(candidate)
                if #controls > 0 then
                    widget = candidate
                    for _, entry in ipairs(controls) do
                        if value(entry.selected, context, entry) then control = entry; break end
                    end
                    control = control or controls[1]
                    select_control(current, widget, control, context, event)
                    break
                end
            end
        end
    end

    if not widget and current.focused_control then
        invoke(current.focused_control, "on_blur", context, event)
        current.widget, current.control, current.focused_widget, current.focused_control = nil, nil, nil, nil
    end

    for index = #widgets, modal_index or 1, -1 do
        local candidate = widgets[index]
        if available(index, candidate) then
            for name, callback in pairs(candidate.definition.actions or {}) do
                if action(event, name) then
                    if callback(context, candidate, event) ~= false then return true end
                end
            end
        end
    end

    if control then
        if control.type == "input" and (event.type == "textinput" or action(event, "ui_backspace")) then
            local text = control.current_value or ""
            if event.type == "textinput" then
                text = text .. event.text
            else
                local start = text:match("()" .. Geometry.UTF8_CHAR .. "$")
                text = start and text:sub(1, start - 1) or ""
            end
            if not control.max_length or #text <= control.max_length then
                current.values[control.id] = text
                event.value = text
                invoke(control, "on_change", context, event)
            end
            return true
        elseif action(event, "ui_up") or action(event, "ui_down") or action(event, "ui_next") then
            local controls = enabled_controls(widget)
            local index = 1
            for i, entry in ipairs(controls) do if entry.id == control.id then index = i end end
            local direction = action(event, "ui_up") and -1 or 1
            local target = action(event, "ui_next") and ((index % #controls) + 1)
                or math.max(1, math.min(#controls, index + direction))
            select_control(current, widget, controls[target], context, event, control)
            return true
        elseif action(event, accept_action(control)) then
            current.key_widget, current.key_control = widget.id, control.id
            current.key_action = accept_action(control)
            invoke(control, "on_press", context, event)
            activate(control, context, event)
            return true
        end
        if control.type == "input" and event.type == "keypressed" then return true end
    end
    for index, candidate in ipairs(widgets) do
        if available(index, candidate) then
            for _, name in ipairs(candidate.definition.consume_actions or {}) do
                if action(event, name) then return true end
            end
        end
    end
    return modal_index ~= nil
end

return Controls
