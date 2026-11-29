local exec_api = require "lib.api.exec"

local trace = require "lib.trace"

local module_table = {}

module_table.consts = {
    EVENT_FORCE_QUIT = "api_force_kill"
}

--- @type fun()
local __event_callback_kill = nil

--- Assigns a function to be called when the program is forced to exit by the launcher
--- @param func fun()  The function to call when the program is forced to exit by the launcher
function module_table.register_kill_callback(func)
    __event_callback_kill = func
end

--- Returns an array of <code>EventContext</code> for use with <code>lib.exec.EventWatcher:add()</code>
--- @return EventContext[]
function module_table.get_event_contexts()
    --- @type EventContext[]
    return
    {
        {
            event = module_table.consts.EVENT_FORCE_QUIT,
            predicate = function()
                if __event_callback_kill then trace.scall(__event_callback_kill) end
            end
        }
    }
end

return module_table