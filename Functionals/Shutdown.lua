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
        time_text = self.properties.warningText .. " " .. format_time(t)
    else 
        time_text = self.properties.finalTxt
    end
    
    -- Не обновляем, если текст не изменился
    if time_text == self.properties.last_text then
        return
    end
    self.properties.last_text = time_text
    
    -- Если текстовый источник не выбран — выходим
    if not self.properties.text_source_name or self.properties.text_source_name == "" then
        return
    end
        
    -- Ищем ТЕКСТОВЫЙ источник и пишем прямо в него
    local text_source = obs.obs_get_source_by_name(self.properties.text_source_name)
    if text_source == nil then
        return
    end
    local settings = obs.obs_data_create()
    obs.obs_data_set_string(settings, "text", time_text)
    obs.obs_source_update(text_source, settings)
    obs.obs_data_release(settings)
    obs.obs_source_release(text_source)
end

function Shutdown:functionCallback()
    if self._visible == false or self._processing == false then return end
    
    self.properties.cur_seconds = self.properties.cur_seconds - 1
    self:updateText()
    
    -- Проверяем окончание таймера
    if self.properties.cur_seconds > 0 then
        return
    end
    
    -- Таймер истек
    self.properties.cur_seconds = 0
    self._processing = false

    -- Останавливаем стрим, если нужно и если источник активен
    if not self.properties.stop_stream then
        return
    end

    local isOn = obs.obs_frontend_streaming_active()
    if not isOn then
        print("Stream is already off")
        return
    end
    -- Проверяем, что self._source существует, прежде чем спрашивать его статус

    if self._source and obs.obs_source_active(self._source) then
        print("Shutdown: Stopping stream")
        obs.obs_frontend_streaming_stop()
    end
end

function Shutdown:resetDefaultState(settings)
    
	local isOn = obs.obs_frontend_streaming_active()
	if not isOn then
		print("Stream is already off")
	end
    -- Устанавливаем дефолтные значения в UI OBS
    obs.obs_data_set_default_int(settings, self.mappedParams["duration"], 300) -- 5 минут
    obs.obs_data_set_default_int(settings, self.mappedParams["shutdown"], 60)  -- 1 минута
    obs.obs_data_set_default_bool(settings, self.mappedParams["stop_stream"], true)
    obs.obs_data_set_default_string(settings, self.mappedParams["warning_text"], "Stream ending in:")
    obs.obs_data_set_default_string(settings, self.mappedParams["final_text"], "Stream ended")
    
    -- Применяем их к объекту
    self:applySettings(settings)
end

function Shutdown:applySettings(settings)
    print("Shutdown: Applying settings...")
    
    -- 1. Получаем значения из настроек OBS
    local duration = obs.obs_data_get_int(settings, self.mappedParams["duration"]) or 300
    local shutdown = obs.obs_data_get_int(settings, self.mappedParams["shutdown"]) or 60
    
    -- 2. Сохраняем текстовые параметры
    self.properties.warningText = obs.obs_data_get_string(settings, self.mappedParams["warning_text"]) or "Stream ending in:"
    self.properties.finalTxt = obs.obs_data_get_string(settings, self.mappedParams["final_text"]) or "Stream ended"
    self.properties.stop_stream = obs.obs_data_get_bool(settings, self.mappedParams["stop_stream"])
    
    -- 3. Настраиваем ИСТОЧНИК для отслеживания активности (это использует механизм BaseFunctional)
    local monitorSourceName = obs.obs_data_get_string(settings, self.mappedParams["source"])
    self:setSourceName(monitorSourceName) 
    
    -- 4. Сохраняем имя ТЕКСТОВОГО источника отдельно (без сигналов)
    self.properties.text_source_name = obs.obs_data_get_string(settings, self.mappedParams["text_source"])
    print("Shutdown: Text source set to: '" .. (self.properties.text_source_name or "NONE") .. "'")
    
    -- 5. Инициализируем время
    self.properties.totalSeconds = duration
    self.properties.shutdownTime = shutdown
    self.properties.cur_seconds = self.properties.totalSeconds
    
    -- 6. Сбрасываем кэш
    self.properties.last_text = ""
    
    -- 7. ВАЖНО: Включаем обработку таймера!
    self._processing = true 
    
    -- 8. Обновляем текст сразу
    self:updateText()
    print("Shutdown: Settings applied, processing started.")
end

Shutdown.loadConfig = Shutdown.applySettings


return Shutdown