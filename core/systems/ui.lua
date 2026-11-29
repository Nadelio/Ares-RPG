local Registry = require("core.registry")
local UI = require("core.ui.widgets")
local Controls = require("core.ui.controls")

function UI.handle_input(context, event, settings)
    return Controls.dispatch(UI, context, event, settings)
end

function UI.focus(context, widget_id, control_id)
    Controls.focus(context, widget_id, control_id)
end

Registry.register("systems", "ui", UI)

return UI
