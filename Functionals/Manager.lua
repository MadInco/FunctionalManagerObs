-- =========Глобал переменные============================
local obs = obslua
local path = script_path():gsub("//", "/")
local Oop = dofile(path .. "Functionals/oop.lua")
local class = Oop.class
local defDescriptionPart = "There is Functional Manager. One script more functions by time callback\nMade by MadInco\n"

-- =========УТИЛИТЫ============================

local function checkOBS()
    if (obs == nil) then error("No available OBS API") end
end

local function init_random_seed()
    local seed = os.time() + os.clock() * 1000
    math.randomseed(seed)
end

local function createHotkey(settings, hotkeyId, name)
    if hotkeyId == obs.OBS_INVALID_HOTKEY_ID or hotkeyId == nil then
        return
    end
    if settings == nil then
        return
    end
    if name == nil or name == "" then
        return
    end
    local arr = obs.obs_data_get_array(settings, name)
    if arr ~= nil then
        obs.obs_hotkey_load(hotkeyId, arr)
        obs.obs_data_array_release(arr)
    end
end

local function releaseHotkey(settings, hotkeyId, name)
    if hotkeyId == obs.OBS_INVALID_HOTKEY_ID or hotkeyId == nil then
        return
    end
    if settings == nil then
        return
    end
    if name == nil or name == "" then
        return
    end
    local arr = obs.obs_hotkey_save(hotkeyId)

    if arr ~= nil then
        obs.obs_data_set_array(settings, name, arr)
        obs.obs_data_array_release(arr)
    end
end

-- ========= МЕНЕДЖЕР ФУНКЦИОНАЛА============================

local FunctionalManager = class()  -- исправлено имя
--надо сделать колбэк для менеджера из функционала сюды для отключения таймера или его включения
--если хб один таймер актуален, чтобы тики не забивать
function FunctionalManager:new()
    local obj = setmetatable({}, self)
    obj._functionals = {}    -- id -> functional
    obj._idsByName = {}      -- name -> id
    obj._freeId = 1
    obj._currentFunc = nil
    obj._activeCount = 0
    obj._timer_id = nil
    obj._timerCallback = nil
    obj._debugPrint = true
    obj._activated = true
    obj.callbackCounts = 0
	obj.hotkey_ids = {}
    
    obj.TextSourceMap = {
        ["text_gdiplus"] = true,
        ["text_ft2_source"] = true,
        ["text_gdiplus_v2"] = true,
        ["text_gdiplus_v3"] = true,
        ["text_ft2_source_v2"] = true
    }

    obj._updateCallback = function(p, prop, settings)
        return obj:checkUpdateUi(p, prop, settings)
    end
    return obj
end

function FunctionalManager:print(...)
    if self._debugPrint then print(...) end
end

function FunctionalManager:getFunctional()
    return self._functionals
end

function FunctionalManager:add(functional)
    if functional == nil then return end
    
    local name = functional:getName()

    if name == nil or name == "" then
        return false
    end
    if self._idsByName[name] ~= nil then
        return false
    end
    functional:setId(self._freeId)
    self._idsByName[name] = self._freeId
    self._functionals[self._freeId] = functional
    self._freeId = self._freeId + 1
end

function FunctionalManager:get(name)
    if name == nil or name == "" then return nil end
    local id = self._idsByName[name]
    if id == nil then return nil end
    return self._functionals[id]
end

function FunctionalManager:getById(id)
    error("deprecated getById")
    return self._functionals[id]
end

function FunctionalManager:count()
    return #self._functionals
end

function FunctionalManager:getCurrentId()
    if self._currentFunc == nil then return -1 end
    return self._currentFunc:getId()
end

function FunctionalManager:dump()
    print("--- Manager dump ---")
    for id, f in pairs(self._functionals) do
        print(string.format("[%d] %s",id,f:getMetaData()))
    end
    print("--- Manager dump end---")
end

function FunctionalManager:addFunctionalList(props)
    obs.obs_properties_add_bool(props, "debugPrint", "Debug print")
    
    local source_list = obs.obs_properties_add_list(
        props,
        "currentFunctional",
        "Выбранный функционал",
        obs.OBS_COMBO_TYPE_LIST,
        obs.OBS_COMBO_FORMAT_STRING
    )

    for _, f in pairs(self._functionals) do
        obs.obs_property_list_add_string(
            source_list,
            f:getTitle(),
            f:getName()
        )
    end

    obs.obs_property_set_modified_callback(source_list, self._updateCallback)
end

function FunctionalManager:callback()
    if not self._activated then self:print(":No active global") return end
    self.callbackCounts = self.callbackCounts + 1
    self:print(":Next callback " ..self.callbackCounts .. " UI func for " .. (self._currentFunc:getName() or "No") )
    for id, f in pairs(self._functionals) do
        if f.functionCallback ~= nil then
            self:print(":Callback " .. f:getName() .. " process " .. tostring(f._processing) .. " visible " .. tostring(f._visible) )
            f:functionCallback()
        end
    end  
end

function FunctionalManager:updateSourceSignals()
    self:print(":Update source data")
    for id, f in pairs(self._functionals) do
        if f.updateSource ~= nil then
            self:print(":Update source data for ".. f:getName())
            f:updateSource()
        end
    end  
end

function FunctionalManager:createTextSourceList()
    local scenes = obs.obs_frontend_get_scenes()
    local list = {}

    if scenes ~= nil then
        for _, scene_source in ipairs(scenes) do
            local sceneName = obs.obs_source_get_name(scene_source)
            local scene = obs.obs_scene_from_source(scene_source)
            local items = obs.obs_scene_enum_items(scene)
            if items ~= nil then
                for _, item in ipairs(items) do
                    local item_source = obs.obs_sceneitem_get_source(item)
                    local id = obs.obs_source_get_id(item_source) 
                    -- Проверяем, входит ли ID источника в вашу карту текстовых типов
                    if self.TextSourceMap[id] == true then
                        local o = {
                            name = "",
                            sceneName = "",
                        }
                        local name = obs.obs_source_get_name(item_source)
                        -- Сохраняем имя сцены для данного источника
                        o.name = name
                        o.sceneName = sceneName
                        --print(name .. " from " .. sceneName)
                        table.insert(list, o)
                    end
                end
                obs.sceneitem_list_release(items)
            end
        end
        obs.source_list_release(scenes)
    end 
    self:print(#list .. " Count of text sources list")
    return list
end

--[[

function FunctionalManager:createTextSourceList()
    local enumSources = obs.obs_enum_sources()
    -- 1. СНАЧАЛА строгая проверка на nil, чтобы избежать краша на следующей строке
    if enumSources == nil then
        self:print("0 Count of sources list (enumSources is nil)")
        return {}
    end
    self:print(#enumSources .. " Count of sources list")
    local list = {}
    for _, s in ipairs(enumSources) do
        local id = obs.obs_source_get_id(s)   
        -- Проверяем, входит ли ID источника в вашу карту текстовых типов
        if self.TextSourceMap[id] == true then
            local name = obs.obs_source_get_name(s)
            local sceneName = ""
            local context = obs.obs_scene_from_source(s)
            sceneName = obs.obs_source_get_name(context)  
            local o = {}
            o[name] = sceneName
            table.insert(list, o)
        end
    end
    -- Освобождаем память C-ресурса (тут всё сделано отлично!)
    obs.source_list_release(enumSources)
    
    self:print(#list .. " Count of text sources list")
    return list
end
]]

function FunctionalManager:createTextSceneList()
    local list = {}
    local scenes = obs.obs_frontend_get_scenes()
    if scenes ~= nil then
        for _, scene in ipairs(scenes) do
            local name = obs.obs_source_get_name(scene)
            table.insert(list, name)
        end
        obs.source_list_release(scenes)
    end
    self:print(#list .. " Count of scene list")
    return list
end

function FunctionalManager:updateVisibleProperties(props)
    for id, f in pairs(self._functionals) do
        local group_name = "group_" .. f:getName()
        local prop = obs.obs_properties_get(props, group_name)
        if prop then
            local visible = (self._currentFunc and self._currentFunc:getName() == f:getName())
            obs.obs_property_set_visible(prop, visible)
            self:print("Group " .. group_name .. " visible: " .. tostring(visible))
        end
    end
end

function FunctionalManager:checkUpdateUi(props, prop, settings)
    self:print(":checkUpdateUi triggered")
    checkOBS()

    local currentName = obs.obs_data_get_string(settings, "currentFunctional") or ""
    local func = self:get(currentName)

    if func == nil and #self._functionals > 0 then
        local _, f = next(self._functionals)
        func = f
    end   

    if self._currentFunc == func then
        self:print(":checkUpdateUi no change. Return for ".. self._currentFunc:getName())
        return false 
    end
    self._currentFunc = func
    self:print(":checkUpdateUi CHANGED to " .. (self._currentFunc and self._currentFunc:getName() or "None"))
    
    -- СКРЫВАЕМ/ПОКАЗЫВАЕМ ГРУППЫ БЕЗ ПЕРЕСОЗДАНИЯ UI
    self:updateVisibleProperties(props)
    
    self:startTimer()
    return true -- Все равно возвращаем true на всякий случай
end

function FunctionalManager:startTimer()
    if self._timerCallback ~= nil then
        return
    end
    self:print("Start timer")
    self._timerCallback = function() 
        self:callback()
    end
    self._activated = true
    self._timer_id = obs.timer_add(self._timerCallback, 1000)
end

function FunctionalManager:stopTimer()
    self._activated = false
    if self._timerCallback ~= nil then
        self:print("Stop timer")
        obs.timer_remove(self._timerCallback)
        self._timerCallback = nil
    end
end

function FunctionalManager:saveHotkeys(settings)
    releaseHotkey(settings, self.hotkey_ids.reset, "reset_hotkey")
    releaseHotkey(settings, self.hotkey_ids.stop, "stop_hotkey")
end

function FunctionalManager:createHotkeys(settings)
    self.hotkey_ids.reset = obs.obs_hotkey_register_frontend(
        "reset_timer_thingy",
        "Reset Timer",
        function(pressed) 
            self:reset(pressed) 
        end
    )
    createHotkey(settings, self.hotkey_ids.reset, "reset_hotkey")

    self.hotkey_ids.stop = obs.obs_hotkey_register_frontend(
        "stop_timer_thingy",
        "Stop Timer",
        function(pressed) 
            if self._activated then
                self:stopTimer()
            else
                self:startTimer()
            end
        end
    )
    createHotkey(settings, self.hotkey_ids.stop, "stop_hotkey")
end

function FunctionalManager:script_description()
    self:print("script_description")
    local f = self._currentFunc
    if f == nil then 
        return defDescriptionPart .. "No active functional"
    end
    self:print("script_description finished")
    return defDescriptionPart .. f:getDescription()
end

-- вроде функция конечная
function FunctionalManager:script_properties() 
    self:print("script_properties")
    checkOBS()

    local props = obs.obs_properties_create()

    self:addFunctionalList(props)

    obs.obs_properties_add_button(props, "reset_button", "Reset Timer", function(pressed) self:reset(pressed) end)
    obs.obs_properties_add_button(
        props, 
        "active_button",
        "Stop Timer",
        function(pressed)           
            if self._activated then
                self:stopTimer()
            else
                self:startTimer()
            end
        end
    )

    if self._currentFunc == nil then
        local _, f = next(self._functionals)
        self._currentFunc = f
    end

    -- СОЗДАЕМ ГРУППЫ ДЛЯ ВСЕХ ФУНКЦИОНАЛОВ СРАЗУ
    local enumSourcetable = self:createTextSourceList()
    --print(#enumSourcetable .. " Text source total")
    local enumScenetable = self:createTextSceneList()
    
    for id, f in pairs(self._functionals) do
        self:print("Creating UI for " .. f:getName())
        local group_props = obs.obs_properties_create()
       
        local success, result_props = pcall(f.createUi, f, group_props, enumSourcetable, enumScenetable)
       
        if not success then
            self:print("Error creating UI for " .. f:getName() .. ": " .. tostring(result_props))
        else
            obs.obs_properties_add_group(
                props,
                "group_" .. f:getName(),
                f:getName() .. " Parameters",
                obs.OBS_GROUP_NORMAL,
                result_props
            )
        end
    end
    self:updateVisibleProperties(props)

    self:print("script_properties finished")
    return props
end

function FunctionalManager:script_update(settings)
    self:print("script_update")
    self._debugPrint = obs.obs_data_get_bool(settings, "debugPrint")
    for id, f in pairs(self._functionals) do
        f:applySettings(settings)
    end
    self:print("script_update finished")
end

function FunctionalManager:script_defaults(settings)
    self:print("script_defaults")
    checkOBS()
    if #self._functionals <= 0 then 
        obs.obs_data_set_string(settings, "currentFunctional", "")
        self:print("script_defaults finished")
        return
    end
    
    local _, f =  next(self._functionals)
    self._currentFunc = f
    local name = self._currentFunc:getName()
    obs.obs_data_set_string(settings, "currentFunctional", self._currentFunc:getName())
    self._currentFunc:resetDefaultState(settings)
    self:print("script_defaults finished")
end

-- вроде функция конечная
function FunctionalManager:script_unload()
    self:print("script_unload")
    self:stopTimer()
    local fs = self:getFunctional()
    if #fs == 0 then
        return
    end
    -- Отключаем сигналы источников, чтобы избежать крашей
    for _, f in pairs(fs) do
        f:disconnectSource()
    end
    self:print("script_unload finished")
end
-- вроде функция конечная
function FunctionalManager:script_load(settings) 
    self:print("script_load")
    checkOBS()
    init_random_seed()
    self:createHotkeys(settings)
    for _, f in pairs(self._functionals) do
        f:loadConfig(settings)
    end

    if #self._functionals > 0 then 
        local _, f =  next(self._functionals)
        self._currentFunc = f
        self:print("Set func name ".. self._currentFunc:getName())
    end
    self:updateSourceSignals()
    self:startTimer()
    self:print("script_load finished")
end

function FunctionalManager:script_save(settings)
    self:print("script_save")
    checkOBS()
    self:saveHotkeys(settings)
    for _, f in pairs(self._functionals) do
        f:saveConfig(settings)
    end
    self:print("script_save finished")
end

-- вроде функция конечная
function FunctionalManager:reset(pressed)
    if not pressed then
        return
    end
    checkOBS()

    for id, f in pairs(self._functionals) do
        if f.resetTimer ~= nil then
            f:resetTimer(pressed)
            f:updateText()
        end
    end
end


return FunctionalManager