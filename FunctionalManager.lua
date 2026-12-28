local Manager = require("Functionals.Manager")
local Countdown      = require("Functionals.Countdown")
local Shutdown       = require("Functionals.Shutdown")
local RandomText     = require("Functionals.RandomText")

local function startManager()
    local manager = Manager:new()
    local list = {
        Countdown,
        Shutdown,
        RandomText
    }
    for ind, _ in ipairs(list) do
        local res, func = pcall(_.new, _)
        if res then
            manager:add(func)
        else
            print("No added func "..tostring(_))
        end
    end
    manager:dump()
    print("Functional Manager created")
    return manager
end

local manager = startManager()

-- =========Связка с АПИ ОБС============================

function script_description()
    if manager then
        return manager:script_description()
    end
    return "Manager is unavailable"
end

function script_properties()
    if manager then
	    return manager:script_properties()
    end
    return nil
end

function script_update(settings)
    if manager then
	    manager:script_update(settings)
    end
end

function script_defaults(settings)
    if manager then
        manager:script_defaults(settings)
    end
end

function script_load(settings)
    if manager then
        manager:script_load(settings)
    end
end

function script_unload()
    if manager then
        manager:script_unload()
    end
end

function script_save(settings)
    if manager then
        manager:script_save(settings)
    end
end