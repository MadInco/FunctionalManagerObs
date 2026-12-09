local obs = obslua
local path = script_path():gsub("//", "/")
local Oop = dofile(path .. "Functionals/oop.lua")
local class = Oop.class
local BaseFunctional = dofile(path .. "Functionals/BaseFunctional.lua")
local Countdown = class(BaseFunctional)

local function safe_format(default, template, ...)
    local success, result = pcall(string.format, template, ...)
    if success then
        return result
    end
    return default  -- fallback при ошибке в шаблоне
end

function Countdown:new()
    local obj = BaseFunctional.new(self, "Countdown", "Countdown")
    obj.properties = {
        total_seconds = 5 * 60,
        cur_seconds = 5 * 60,
        txtSeconds = 0,
        txtMinutes = 5,
        txtHours = 0,
        all_zero = false,
        stop_text = "Soon",
        template_text = "%02d:%02d:%02d",
        repeat_times = 1
    }
    local currentParams = {
		"durationMin",
		"durationSec",
		"sourceName",
		"template_text",
		"repeat_times",
		"stop_text"
    }
    obj:mappingNames(currentParams)
    obj:setDescription("Sets a text source to act as a countdown timer when the source is active.\n\nMade by Lain, modified by MadInco")
    return obj
end

function Countdown:createUi(props, currentTextSources, currentScenes)
    obs.obs_properties_add_int(props, self.mappedParams["durationMin"], "Duration (minutes)", 0, 100000, 1)
    obs.obs_properties_add_int(props, self.mappedParams["durationSec"], "Duration (second)", 0, 59, 1)

    local p = obs.obs_properties_add_list(
        props, 
        self.mappedParams["sourceName"], 
        "Text Source", 
        obs.OBS_COMBO_TYPE_LIST,
        obs.OBS_COMBO_FORMAT_STRING)
    for index, textSource in ipairs(currentTextSources) do
        --obs.obs_property_list_add_string(p, textSource.name, textSource.name)
        obs.obs_property_list_add_string(p, textSource.name .. " in " ..textSource.sceneName , textSource.name)
    end
    obs.obs_properties_add_text(props, self.mappedParams["template_text"], "Template text", obs.OBS_TEXT_DEFAULT)
    obs.obs_properties_add_int(props, self.mappedParams["repeat_times"], "Repeat text", 1, 10, 1)
    obs.obs_properties_add_text(props, self.mappedParams["stop_text"], "Final Text", obs.OBS_TEXT_DEFAULT)
    return props
end

function Countdown:updateText()
    local text = ""
    if self.properties.all_zero then
        text = string.rep(self.properties.stop_text, self.properties.repeat_times)
    else
        local formatted = safe_format("--:--:--", self.properties.template_text, self.properties.txtHours, self.properties.txtMinutes, self.properties.txtSeconds)
        text = string.rep(formatted, self.properties.repeat_times)
    end

    self:updateSourceText(text)
end

function Countdown:functionCallback()
    if self._visible == false or self._processing == false then return end
    
    -- 1. Сначала уменьшаем время
    self.properties.cur_seconds = self.properties.cur_seconds - 1
    
    -- 2. Проверяем, не закончилось ли время
    if self.properties.cur_seconds <= 0 then
        self.properties.all_zero = true
        self.properties.cur_seconds = 0
        self._processing = false -- Останавливаем дальнейшие вызовы
    else
        self._processing = true
    end
    
    -- 3. Пересчитываем часы, минуты, секунды для отображения
    local remainMinutes = math.floor(self.properties.cur_seconds / 60)
    self.properties.txtSeconds = self.properties.cur_seconds % 60 -- math.floor не нужен для целых чисел
    self.properties.txtMinutes = remainMinutes % 60
    self.properties.txtHours = math.floor(remainMinutes / 60)

    -- 4. И ТОЛЬКО ТЕПЕРЬ обновляем текст в источнике OBS
    self:updateText()
end

function Countdown:resetTimer()
    self.properties.cur_seconds = self.properties.total_seconds
    self.properties.all_zero = self.properties.cur_seconds <= 0
    self._processing = self.properties.cur_seconds > 0
    self:updateText()
end

function Countdown:resetDefaultState(settings)
    obs.obs_data_set_default_int(settings, self.mappedParams["durationMin"], 5)
    obs.obs_data_set_default_int(settings, self.mappedParams["durationSec"], 0)
    obs.obs_data_set_default_int(settings, self.mappedParams["repeat_times"], 1)
    obs.obs_data_set_default_string(settings, self.mappedParams["stop_text"], "Starting soon")
    obs.obs_data_set_default_string(settings, self.mappedParams["template_text"], "%02d:%02d:%02d remaining")
    self:applySettings(settings)
    --self:updateText()
end

function Countdown:applySettings(settings)
    self._processing = false
    local total_seconds = obs.obs_data_get_int(settings, self.mappedParams["durationMin"]) * 60 
                        + obs.obs_data_get_int(settings, self.mappedParams["durationSec"])

    self:setSourceName(obs.obs_data_get_string(settings, self.mappedParams["sourceName"]))

    self.properties.total_seconds = total_seconds
    self.properties.cur_seconds = self.properties.total_seconds
    self.properties.all_zero = self.properties.cur_seconds <= 0
    self.properties.repeat_times = obs.obs_data_get_int(settings, self.mappedParams["repeat_times"])
    self.properties.stop_text = obs.obs_data_get_string(settings, self.mappedParams["stop_text"]) .. " "
    self.properties.template_text = obs.obs_data_get_string(settings, self.mappedParams["template_text"]) .. " "
    self._processing = total_seconds >= 0
end

Countdown.loadConfig = Countdown.applySettings

return Countdown