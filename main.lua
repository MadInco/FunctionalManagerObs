-- =========Глобал переменные============================
-- 1. Получаем чистый абсолютный путь к папке со скриптами
local root_dir = script_path():gsub("//", "/")
-- 2. Загружаем init.lua напрямую по пути и сразу передаем ему root_dir
local Functional = dofile(root_dir .. "Functionals/init.lua")(root_dir)
local FunctionalManager = Functional.FunctionalManager
local Countdown = Functional.Countdown
local Shutdown = Functional.Shutdown
local RandomText = Functional.RandomText

-- ========= Запуск МЕНЕДЖЕРА============================

local function startManager()
    local manager = FunctionalManager:new()
    local cdRes, cd = pcall(Countdown.new, Countdown)
    local sdRes, sd = pcall(Shutdown.new, Shutdown)
    local rtRes, rt = pcall(RandomText.new, RandomText)
    print(cdRes, cd)
    print(sdRes, sd)
    print(rtRes, rt)
    if cdRes then
        manager:add(cd)
    end
    if sdRes then
        manager:add(sd)
    end
    if rtRes then
        manager:add(rt)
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
