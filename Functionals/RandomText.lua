local obs = obslua
local path = script_path():gsub("\\", "/"):gsub("//", "/") -- Универсальный путь
local Oop = dofile(path .. "Functionals/oop.lua")
local BaseFunctional = dofile(path .. "Functionals/BaseFunctional.lua")
local RandomText = Oop.class(BaseFunctional)

-- Безопасное разбиение строки на таблицу по разделителю
local function split_string(inputstr, sep)
    if not inputstr or inputstr == "" then return {} end
    if not sep or sep == "" then sep = ";" end
    
    -- Экранируем спецсимволы (точка, скобки и т.д.)
    local escaped_sep = sep:gsub("[%(%)%.%%%+%-%*%?%[%]%^%$]", "%%%1")
    
    local t = {}
    local template = "([^" .. escaped_sep .. "]+)"
    for str in string.gmatch(inputstr, template) do
        str = str:gsub("^%s+", ""):gsub("%s+$", ""):gsub("\r", "")
        if str ~= "" then
            table.insert(t, str)
        end
    end
    return t
end

function RandomText:new()
    local obj = BaseFunctional.new(self, "RandomText", "Random text")
    obj.properties = {
        delimiter = ";",
        defaultText = "Ожидание начала...",
        totalText = {}, -- Изначально пустая, заполнится из applySettings
        totalTextStr = "Фраза 1; Фраза 2; Фраза 3", -- Сырая строка из настроек OBS
        
        timeBeforeChange = 5,
        currentTimer = 0,
        isDefaultPhase = true, -- Новый флаг: показываем ли мы сейчас стартовый текст

        charsPerSecond = 10.0,
        minShowTime = 3.0,
        maxShowTime = 12.0,
    }
    
    local currentParams = {
        "sourceName",
        "timeBeforeChange",
        "delimiter",
        "defaultText",
        "charsPerSecond",
        "minShowTime",
        "maxShowTime",
        "totalTextStr"
    }
    obj:mappingNames(currentParams)
    
    local text = "Мониторит один текстовый источник.\n" ..
           "Пока активен: сначала стандартный текст, потом случайные из списка.\n\n" ..
           "Время показа каждой фразы рассчитывается по её длине:\n" ..
           "  время = длина / скорость_чтения\n" ..
           "Но не меньше мин. и не больше макс. времени показа."
    obj:setDescription(text)
    return obj
end

function RandomText:createUi(props, currentTextSources, currentScenes)
    local textSourcesDisplay = obs.obs_properties_add_list(
        props, self:getParam("sourceName"), "Текстовый источник",
        obs.OBS_COMBO_TYPE_LIST, obs.OBS_COMBO_FORMAT_STRING
    )

    for _, textSource in ipairs(currentTextSources) do
        obs.obs_property_list_add_string(textSourcesDisplay, textSource.name .. " in " ..textSource.sceneName , textSource.name)
    end

    obs.obs_properties_add_int(props, self:getParam("timeBeforeChange"), "Время показа стандартного текста (сек)", 0, 300, 1)
    obs.obs_properties_add_text(props, self:getParam("delimiter"), "Разделитель (по умолчанию ';')", obs.OBS_TEXT_DEFAULT)
    obs.obs_properties_add_text(props, self:getParam("defaultText"), "Стандартный текст", obs.OBS_TEXT_DEFAULT)
    obs.obs_properties_add_float(props, self:getParam("charsPerSecond"), "Скорость чтения (символов/сек)", 1.0, 100.0, 0.5)
    obs.obs_properties_add_float(props, self:getParam("minShowTime"), "Мин. время показа фразы (сек)", 0.5, 30.0, 0.5)
    obs.obs_properties_add_float(props, self:getParam("maxShowTime"), "Макс. время показа фразы (сек)", 1.0, 120.0, 0.5)
    obs.obs_properties_add_text(props, self:getParam("totalTextStr"), "Список фраз (через разделитель)", obs.OBS_TEXT_MULTILINE)

    return props
end

-- Расчёт времени показа текста по его длине (UTF-8 безопасный)
function RandomText:calculateShowTime(text)
    if self.properties.charsPerSecond <= 0 then return self.properties.minShowTime end
    local len = utf8 and utf8.len and utf8.len(text) or #text
    local time = len / self.properties.charsPerSecond
    if time < self.properties.minShowTime then time = self.properties.minShowTime end
    if time > self.properties.maxShowTime then time = self.properties.maxShowTime end
    return time
end

function RandomText:getRandomText()
    if #self.properties.totalText == 0 then
        return self.properties.defaultText
    end
    local index = math.random(1, #self.properties.totalText)
    return self.properties.totalText[index]
end

function RandomText:updateText()
    local text_to_show
    if self.properties.isDefaultPhase then
        text_to_show = self.properties.defaultText
        self.properties.currentTimer = self.properties.timeBeforeChange
    else
        text_to_show = self:getRandomText()
        self.properties.currentTimer = self:calculateShowTime(text_to_show)
    end
    self:updateSourceText(text_to_show)
end

function RandomText:functionCallback()
    if self._visible == false or self._processing == false then return end
    self.properties.currentTimer = self.properties.currentTimer - 1.0
    if self.properties.currentTimer > 0 then
        return
    end
    if self.properties.isDefaultPhase then
        self.properties.isDefaultPhase = false
    end
    self:updateText()
end

function RandomText:applySettings(settings)
    self._processing = false
    self.properties.timeBeforeChange = obs.obs_data_get_int(settings, self:getParam("timeBeforeChange"))
    self.properties.delimiter = obs.obs_data_get_string(settings, self:getParam("delimiter"))
    self.properties.defaultText = obs.obs_data_get_string(settings, self:getParam("defaultText"))
    self.properties.charsPerSecond = obs.obs_data_get_double(settings, self:getParam("charsPerSecond"))
    self.properties.minShowTime = obs.obs_data_get_double(settings, self:getParam("minShowTime"))
    self.properties.maxShowTime = obs.obs_data_get_double(settings, self:getParam("maxShowTime"))
    self.properties.totalTextStr = obs.obs_data_get_string(settings, self:getParam("totalTextStr"))
    
    self.properties.totalText = split_string(self.properties.totalTextStr, self.properties.delimiter)
    
    local sourceName = obs.obs_data_get_string(settings, self:getParam("sourceName"))
    self:setSourceName(sourceName)
    self:resetTimer(true)
    self:updateText()
end

function RandomText:resetTimer(boolValue)
    self.properties.isDefaultPhase = true
    self.properties.currentTimer = self.properties.timeBeforeChange
    self._processing = true
end

function RandomText:resetDefaultState(settings)
    obs.obs_data_set_default_int(settings, self:getParam("timeBeforeChange"), 5)
    obs.obs_data_set_default_string(settings, self:getParam("delimiter"), ";")
    obs.obs_data_set_default_string(settings, self:getParam("defaultText"), "Ожидание начала...")
    obs.obs_data_set_default_double(settings, self:getParam("charsPerSecond"), 10.0)
    obs.obs_data_set_default_double(settings, self:getParam("minShowTime"), 3.0)
    obs.obs_data_set_default_double(settings, self:getParam("maxShowTime"), 12.0)
    obs.obs_data_set_default_string(settings, self:getParam("totalTextStr"), "Фраза 1; Фраза 2; Фраза 3")
    self:applySettings(settings)
end

RandomText.loadConfig = RandomText.applySettings

return RandomText