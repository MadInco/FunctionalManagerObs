local obs = obslua
local path = script_path():gsub("//", "/")
local Oop = dofile(path .. "Functionals/oop.lua")
local class = Oop.class
local BaseFunctional = dofile(path .. "Functionals/BaseFunctional.lua")
local Shutdown = class(BaseFunctional)

-- Форматирование времени в ЧЧ:ММ:СС
local function format_time(seconds)
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local secs = seconds % 60
    
    if hours > 0 then
        return string.format("%02d:%02d:%02d", hours, minutes, secs)
    end
    return string.format("%02d:%02d", minutes, secs)
end

function Shutdown:new()
    local obj = BaseFunctional.new(self, "Shutdown", "Stream Shutdown")
    obj.properties = {
        totalSeconds = 0,
        shutdownTime = 0,
        warningTime = 0,
        cur_seconds = 0,
        stop_stream = false,
        last_text = "",  -- Кэш последнего текста
        warningText = "",
        finalTxt = "",
    }
    local currentParams = {
		"duration",
		"shutdown",
		"stop_stream",
		"warning_text",
		"final_text",
		"source",
		"text_source"
    }
    obj:mappingNames(currentParams)
    obj:setDescription("Automatically stops streaming when timer ends and source/scene is active.\nDisplays remaining time in a text source and shows warning before ending.\n\nTimer starts when the selected source/scene becomes active.")
    return obj
end


function Shutdown:createUi(props, currentTextSources, currentScenes)
    obs.obs_properties_add_int(props, self.mappedParams["duration"], "Duration (seconds)", 1, 1800, 1)
    obs.obs_properties_add_int(props, self.mappedParams["shutdown"], "Shutdown (seconds)", 1, 360, 1)
    obs.obs_properties_add_bool(props, self.mappedParams["stop_stream"], "Stop streaming when timers ends")
    obs.obs_properties_add_text(props, self.mappedParams["warning_text"], "Warning Text", obs.OBS_TEXT_DEFAULT)
    obs.obs_properties_add_text(props, self.mappedParams["final_text"], "Final Text", obs.OBS_TEXT_DEFAULT)

    local sourcesScenesMonitorList = obs.obs_properties_add_list(props, self.mappedParams["source"], "Source/Scene to monitor", 
        obs.OBS_COMBO_TYPE_LIST,
        obs.OBS_COMBO_FORMAT_STRING)
    
    local textSourcesDisplay = obs.obs_properties_add_list(props, self.mappedParams["text_source"], "Text source for timer display", 
        obs.OBS_COMBO_TYPE_LIST,
        obs.OBS_COMBO_FORMAT_STRING)
    
    for index, name in ipairs(currentTextSources) do
        obs.obs_property_list_add_string(textSourcesDisplay, name, name)
    end
        
    for index, name in ipairs(currentScenes) do
        obs.obs_property_list_add_string(sourcesScenesMonitorList, name, name)
    end

    return props
end

function Shutdown:updateText()
-- Формируем текст
    local time_text
    if self.properties.cur_seconds > self.properties.shutdownTime then
        local t = self.properties.cur_seconds - self.properties.shutdownTime
        time_text = self.properties.warningText .. " " .. format_time(t) .. " "
    else 
		print(self.properties.cur_seconds)
		time_text = self.properties.finalTxt
    end
        -- Не обновляем если текст не изменился
    if time_text == self.properties.last_text then
        return
    end
    
    self.properties.last_text = time_text
    
    local source = obs.obs_get_source_by_name(self.properties.text_source_name)
    if source == nil then
        return
    end
    
    self:updateSourceText(time_text)
end

function Shutdown:functionCallback()
    if self._visible == false  or self._processing == false then return end
    self.properties.cur_seconds = self.properties.cur_seconds - 1
    
    self:updateText()
    
    -- Проверяем окончание таймера
    if self.properties.cur_seconds > 0 then
        return
    end
	self.properties.cur_seconds = 0
	self._processing = false
	
	-- Останавливаем стрим если нужно
	if not self.properties.stop_stream then
        return
	end
	local is_active = obs.obs_source_active(self._source)
	
	if is_active then
		print("Shutdown stream")
		obs.obs_frontend_streaming_stop()
	end
end

function Shutdown:resetDefaultState(settings)
	local isOn = obs.obs_frontend_streaming_active()
	if not isOn then
		print("Stream is already off")
	end
    
    self.properties.cur_seconds = self.properties.totalSeconds
    self.properties.last_text = ""  -- Сбрасываем кэш
    
    self:updateText()
end

return Shutdown