local obs = obslua
local Oop = require("Functionals.oop")   -- ← точка вместо слэша!
local defDescriptionPart = "There is Functional Manager. One script more functions by time callback\nMade by MadInco\n"

local function checkOBS()
    if (obs == nil) then error("No available OBS API") end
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

--МЕНЕДЖЕР ФУНКЦИОНАЛА
--TO DO 
--добавить возможность переиспользовать функционалы для различных источников на разных сценах
--Проверить рестарты и обновление текста в этот момент
--чтото с перезапуском сприптов при сбросе сприпта или переключении сцен и расчета видимости
--проверить рестарт после окончания таймеров
local FunctionalManager = Oop.class()
function FunctionalManager:new()
    local obj = setmetatable({}, self)
    obj._functionals = {}    -- id -> functional
    obj._idsByName = {}      -- name -> id
    obj._activeCount = 0
    obj._freeId = 1
    obj._timerId = nil
    obj._debugPrint = true
    obj._activated = true
    obj.callbackCounts = 0
	obj.hotkeyIds = {}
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
    obj._timerCallback = function()
        obj:callback()
    end
    return obj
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

function FunctionalManager:count()
    local count = 0
    for _ in pairs(self._functionals) do
        count = count + 1
    end
    return count
end

function FunctionalManager:dump()
    print("--- Manager dump ---")
    for id, f in pairs(self._functionals) do
        print(string.format("[%d] %s",f:getId(),f:getMetaData()))
    end
    print("--- Manager dump end---")
end

function FunctionalManager:toggleTimer(pressed)
    if self._debugPrint then print("toggleTimer _activated is "..tostring(self._activated)) end
    if self._activated then
        self:stopTimer()
        return
    end
    self:startTimer()
end

function FunctionalManager:callback()
    if not self._activated then if self._debugPrint then print(":No active global") end return end
    self.callbackCounts = self.callbackCounts + 1
    if self._debugPrint then print(":Next callback "..self.callbackCounts) end
    local activedCount = 0
    for id, f in pairs(self._functionals) do
        if f.functionCallback ~= nil then
            local n = f:getName()
            local p = f._processing
            local v = f._visible

            activedCount = activedCount + ((p and 1 or 0) * (v and 1 or 0))
            if self._debugPrint then print(":Callback "..n.." process "..tostring(p).." visible "..tostring(v)) end            
            local success, res = pcall(f.functionCallback, f)
            if not success then print("Fatal error in functionCallback "..n) end
        end
    end
    if activedCount == 0 then
        if self._debugPrint then print(":No active functionals, stopping timer") end
        self:stopTimer()
    end
end

function FunctionalManager:updateSourceSignals()
    if self._debugPrint then print(":Update source data") end
    for id, f in pairs(self._functionals) do
        if f.updateSource ~= nil then
            if self._debugPrint then print(":Update source data for ".. f:getName()) end
            f:updateSource()
        end
    end
end

function FunctionalManager:createTextSourceList()
    local scenes = obs.obs_frontend_get_scenes()
    if scenes == nil then
        return {}
    end
    local list = {}
    for _, scene_source in ipairs(scenes) do
        local sceneName = obs.obs_source_get_name(scene_source)
        local scene = obs.obs_scene_from_source(scene_source)
        local items = obs.obs_scene_enum_items(scene)
        if items ~= nil then
            for _, item in ipairs(items) do
                local item_source = obs.obs_sceneitem_get_source(item)
                local id = obs.obs_source_get_id(item_source)
                if self.TextSourceMap[id] == true then
                    local o = {
                        name = "",
                        sceneName = "",
                    }
                    local name = obs.obs_source_get_name(item_source)
                    o.name = name
                    o.sceneName = sceneName
                    table.insert(list, o)
                end
            end
            obs.sceneitem_list_release(items)
        end
    end
    obs.source_list_release(scenes)
    return list
end

function FunctionalManager:createTextSceneList()
    local scenes = obs.obs_frontend_get_scenes()
    if scenes == nil then
        return {}
    end
    local list = {}
    for _, scene in ipairs(scenes) do
        local name = obs.obs_source_get_name(scene)
        table.insert(list, name)
    end
    obs.source_list_release(scenes)
    return list
end

function FunctionalManager:updateVisibleProperties(props)
    for id, f in pairs(self._functionals) do
        local group_name = "group_" .. f:getName()
        local prop = obs.obs_properties_get(props, group_name)
        if prop then
            local visible = true
            obs.obs_property_set_visible(prop, visible)
            if self._debugPrint then print("Group " .. group_name .. " visible: " .. tostring(visible)) end
        end
    end
end

function FunctionalManager:checkUpdateUi(props, prop, settings)
    if self._debugPrint then print(":checkUpdateUi triggered") end
    checkOBS()

    self:updateVisibleProperties(props)
    self:startTimer()
    return true -- Все равно возвращаем true на всякий случай
end

function FunctionalManager:startTimer()
    if self._timerCallback == nil or self._timerId ~= nil then
        return
    end
    if self._debugPrint then print("Start timer") end
    self._activated = true
    self._timerId = obs.timer_add(self._timerCallback, 1000)
end

function FunctionalManager:stopTimer()
    self._activated = false
    if self._timerCallback ~= nil then
        if self._debugPrint then print("Stop timer") end
        obs.timer_remove(self._timerCallback)
        self._timerId = nil
    end
end

function FunctionalManager:saveHotkeys(settings)
    releaseHotkey(settings, self.hotkeyIds.reset, "reset_hotkey")
    releaseHotkey(settings, self.hotkeyIds.stop, "stop_hotkey")
end

function FunctionalManager:createHotkeys(settings)
    self.hotkeyIds.reset = obs.obs_hotkey_register_frontend(
        "reset_timer_thingy",
        "Reset Timer",
        function(pressed) self:reset(pressed) end
    )
    createHotkey(settings, self.hotkeyIds.reset, "reset_hotkey")

    self.hotkeyIds.stop = obs.obs_hotkey_register_frontend(
        "stop_timer_thingy",
        "Stop Timer",
        function(pressed) self:toggleTimer(pressed) end
    )
    createHotkey(settings, self.hotkeyIds.stop, "stop_hotkey")
end

function FunctionalManager:script_description()
    if self._debugPrint then print("script_description") end
    local f = self._currentFunc
    if f == nil then 
        return defDescriptionPart .. "No active functional"
    end
    if self._debugPrint then print("script_description finished") end
    return defDescriptionPart .. f:getDescription()
end

function FunctionalManager:script_properties()
    if self._debugPrint then print("script_properties") end
    checkOBS()

    local props = obs.obs_properties_create()

    --self:addFunctionalList(props)
    obs.obs_properties_add_bool(props, "debugPrint", "Debug print")
    obs.obs_properties_add_button(
        props, 
        "reset_button", 
        "Reset Timer", 
        function(pressed) self:reset(pressed) return true end
    )
    obs.obs_properties_add_button(
        props,
        "active_button",
        "Stop Timer",
        function(pressed) self:toggleTimer(pressed) return true end
    )

    local enumSourcetable = self:createTextSourceList()
    local enumScenetable = self:createTextSceneList()

    for id, f in pairs(self._functionals) do
        if self._debugPrint then print("Creating UI for " .. f:getName()) end
        local group_props = obs.obs_properties_create()
        local success, result_props = pcall(f.createUi, f, group_props, enumSourcetable, enumScenetable)

        if not success then
            if self._debugPrint then print("Error creating UI for " .. f:getName() .. ": " .. tostring(result_props)) end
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

    if self._debugPrint then print("script_properties finished") end
    return props
end

function FunctionalManager:script_update(settings)
    if self._debugPrint then print("script_update") end
    self._debugPrint = obs.obs_data_get_bool(settings, "debugPrint")
    for id, f in pairs(self._functionals) do
        local success, res = pcall(f.loadConfig, f, settings)
        if not success then print("Fatal error in loadConfig "..f:getName()) end
    end
    if self._debugPrint then print("script_update finished") end
end

function FunctionalManager:script_defaults(settings)
    if self._debugPrint then print("script_defaults") end
    checkOBS()
    if self:count() <= 0 then
        if self._debugPrint then print("script_defaults finished") end
        return
    end
    for id, f in pairs(self._functionals) do
        local success, res = pcall(f.resetDefaultState, f, settings)
        if not success then print("Fatal error in resetDefaultState "..f:getName()) end
    end
    if self._debugPrint then print("script_defaults finished") end
end

function FunctionalManager:script_unload()
    if self._debugPrint then print("script_unload") end
    self:stopTimer()
    if self:count() == 0 then
        return
    end
    local fs = self:getFunctional()
    for _, f in pairs(fs) do
        f:disconnectSource()
    end
    if self._debugPrint then print("script_unload finished") end
end

function FunctionalManager:script_load(settings)
    if self._debugPrint then print("script_load") end
    checkOBS()
    local seed = os.time() + os.clock() * 1000
    math.randomseed(seed)

    ----необязательно. на позже можно оставить--self:createHotkeys(settings)
    for _, f in pairs(self._functionals) do
        local success, res = pcall(f.loadConfig, f, settings)
        if not success then print("Fatal error in loadConfig "..f:getName()) end
    end
    self:updateSourceSignals()
    self:startTimer()
    if self._debugPrint then print("script_load finished") end
end

function FunctionalManager:script_save(settings)
    if self._debugPrint then print("script_save") end
    checkOBS()
    ----необязательно. на позже можно оставить--self:saveHotkeys(settings)
    for _, f in pairs(self._functionals) do
        local success, res = pcall(f.saveConfig, f, settings)
        if not success then print("Fatal error in saveConfig "..f:getName()) end
    end
    if self._debugPrint then print("script_save finished") end
end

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