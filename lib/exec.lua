local exec_api = require "lib.api.exec"
local kill_api = require "lib.api.kill"

local R_monitor = require "lib.cc.monitor"
local R_terminal = require "lib.cc.terminal"

local handler = require "lib.handler"
local trace = require "lib.trace"

--- @param seconds number
--- @param watcher EventWatcher
local function sleep_with_polling(seconds, watcher)
    local timer = os.startTimer(seconds)

    while true do
        local e = { os.pullEvent() }
        local event = e[1]

        if event == "timer" and e[2] == timer then break end

        watcher:check_pulled_event(e)
    end
end

--- @type EventWatcher
local catch_watcher = nil

--- @param wait_interval (fun() : integer)|integer
--- @param init fun()?
--- @param body fun() : boolean?
--- @param sleep_watcher EventWatcher?
--- @param quit fun()?
local function loop_forever(wait_interval, init, body, sleep_watcher, quit)
    if type(wait_interval) == "number" and wait_interval < 1 then wait_interval = 1 end

    local running = true
    local killed = false
    local has_init = false

    if not sleep_watcher then
        sleep_watcher = exec_api.class.EventWatcher:new()
    end

    sleep_watcher:listen(
        kill_api.consts.EVENT_FORCE_QUIT,
        function()
            killed = true
            running = false
        end
    )

    while running do
        handler.try {
            -- try
            function()
                if not has_init then
                    if init then init() end
                    has_init = true
                end

                if body() == false then
                    -- Reinitialize
                    has_init = false
                end

                local ticks
                if type(wait_interval) == "function" then
                    ticks = wait_interval()
                    if ticks < 1 then ticks = 1 end
                else
                    ticks = wait_interval
                end

                sleep_with_polling(ticks / 20, sleep_watcher)
            end,
            -- catch
            function(error)
                R_monitor.bsod_external_monitors()

                error = trace.trim_error_message(error, not pocket and 13 or 6, not pocket and 32 or 16)

                local valid = false

                while not valid do
                    R_terminal.reset_terminal()

                    print("Detected error:")
                    print(error)
                    print()
                    print("r -> restart")
                    print("q -> quit")

                    if not catch_watcher then
                        catch_watcher = exec_api.class.EventWatcher:new()
                            :listen(
                                "key",
                                --- @param key number
                                function (key)
                                    if key == keys.q then
                                        valid = true
                                        running = false
                                    elseif key == keys.r then
                                        valid = true
                                        has_init = false
                                    end
                                end
                            )
                            :listen(
                                kill_api.consts.EVENT_FORCE_QUIT,
                                function()
                                   killed = true
                                end
                            )
                    end

                    while not valid and not killed do
                        sleep_with_polling(1 / 20.0, catch_watcher)
                    end

                    if valid then
                        -- Flush the event queue so that the entered key is consumed
                        os.queueEvent("key", keys.space)
                        os.queueEvent("FAKE_EVENT")
                        os.pullEvent("FAKE_EVENT")
                        R_terminal.reset_terminal()
                    end

                    if killed then
                        running = false
                        return true
                    end

                    if not running then
                        -- The error needs to be re-raised to allow the trace handler to catch the stackrace
                        return false
                    end

                    return true
                end
            end
        }
    end

    if killed then
        -- Tabs not viewed force the shell to wait for user input before they're allowed to close, for whatever reason
        --os.queueEvent("key", keys.space)
        --os.queueEvent("char", " ")
        return
    end

    if quit then quit() end
end

local module_table = {
    --- The classes defined by this module
    class = {
        EventWatcher = exec_api.class.EventWatcher  -- Backwards compatibility
    }
}

--- Sleeps for the given number of seconds, but also pulls events while waiting for the sleep timer to expire.
--- @param seconds number  The number of seconds to sleep for
--- @param watcher EventWatcher  The table of events to watch while sleeping
function module_table.sleep_with_polling(seconds, watcher) return trace.scall(sleep_with_polling, seconds, watcher) end

--- A utility function to loop forever, with optional logic to run when quitting or restarting the program.
--- @param wait_interval (fun() : integer)|integer  The amount of ticks to wait between iterations.  Forced to be at least 1.
--- @param init fun()?  An optional function to run once before the loop starts or when the program is restarted after an error
--- @param body fun() : boolean?  The function to run every loop iteration.  Return <code>false</code> to re-run the <code>init</code> function before the next iteration.
--- @param sleep_watcher EventWatcher?  An optional EventWatcher to pull events from while sleeping between loop iterations
--- @param quit fun()?  An optional function to run when the program is quitting after an error
function module_table.loop_forever(wait_interval, init, body, sleep_watcher, quit) return loop_forever(wait_interval, init, body, sleep_watcher, quit) end

return module_table