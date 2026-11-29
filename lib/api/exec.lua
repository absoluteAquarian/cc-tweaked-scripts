local class = require "lib.class"

--- @class EventWatcherDefinition : ClassDefinition
--- @field base nil
--- @field class EventWatcherDefinition
local EventWatcher = class.class("EventWatcher")

--- @class EventContext  A table representing an entry in an EventWatcher
--- @field event string  The name of the event being watched
--- @field predicate fun(...)  The function to invoke when the event is pulled, with the event parameters passed as arguments

--- @class PulledEvent  An event pulled via os.pullEvent() or os.pullEventRaw()
--- @field [1] string  The name of the pulled event
--- @field [integer] any  For indices > 1, the parameters of the pulled event

--- [override] Creates a new EventWatcher instance
--- @return EventWatcher
function EventWatcher:new()
    --- @class EventWatcher : ClassInstance
    --- @field base nil
    --- @field class EventWatcherDefinition
    --- @field this EventWatcher
    local instance = self:create_instance()

    --- @private
    --- @type table<string, (fun(...))[]>  The map of event names to predicates to invoke when that event is pulled
    instance.map = {}

    --- @private
    --- @type integer  How many events have been registered to this EventWatcher
    instance._count = 0

    --- @private
    --- Registers a new predicate for the given event name
    --- @param name string
    --- @param predicate fun(...)
    function instance:register(name, predicate)
        local list = self.map[name]
        if not list then
            list = {}
            self.map[name] = list
        end
        table.insert(list, predicate)
        self._count = self._count + 1
    end

    --- Adds the events to the list of events to watch
    --- @param contexts EventContext[]  The contexts for each event
    --- @return EventWatcher
    function instance:add(contexts)
        if (not contexts) or #contexts == 0 then return self end
        for _, context in ipairs(contexts) do
            self:register(context.event, context.predicate)
        end
        return self
    end

    --- Returns whether this EventWatcher is watching any events
    --- @return boolean
    function instance:any()
        return self._count > 0
    end

    --- Returns how many events have been registered to this EventWatcher
    --- @return integer
    function instance:count()
        return self._count
    end

    --- Adds the given predicate to the list of predicates for the given event name(s)
    --- @param name_or_names string|(string[])  The name(s) of the event(s) to watch
    --- @param predicate fun(...)  The function to invoke when the event is pulled
    --- @return EventWatcher
    function instance:listen(name_or_names, predicate)
        if not name_or_names then
            error("No events were specified to listen for", 2)
        end
        if not predicate then
            error("No predicate was specified", 2)
        end

        if type(name_or_names) == "string" then
            -- The predicate is registered for a single event
            self:register(name_or_names, predicate)
        else
            -- The predicate is registered for multiple events
            for _, name in ipairs(name_or_names) do
                self:register(name, predicate)
            end
        end
        return self
    end

    --- Checks the given event against the registered predicates, invoking any matching predicates with the event parameters
    --- @param event PulledEvent  The event to check
    function instance:check_pulled_event(event)
        local name = event[1]
        if name == nil then return end

        local predicates = self.map[name]
        if predicates then
            for _, predicate in ipairs(predicates) do
                predicate(table.unpack(event, 2))
            end
        end
    end

    --- Checks whether the given event name has a predicate registered for it
    --- @param name string  The name of the event
    function instance:is_registered(name)
        return self.map[name] ~= nil
    end

    return instance
end

local module_table = {
    --- The classes defined by this module
    class = {
        EventWatcher = EventWatcher
    }
}

return module_table