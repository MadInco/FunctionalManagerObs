local obs = obslua
local path = script_path():gsub("//", "/")
local Oop = dofile(path .. "Functionals/oop.lua")
local class = Oop.class
local BaseFunctional = dofile(path .. "Functionals/BaseFunctional.lua")
local RandomText = class(BaseFunctional)

function RandomText:new()
    local obj = BaseFunctional.new(self, "RandomText", "Random text")
    obj.properties = {
        delimiter = ";",
        defaultText = "Просто текст",
        totalText = {
			"Не текст, просто набор символов ;",
			"Здесь мог быть анекдот, просто влом сюда выводить;",
			"ПРОСТО текст Просто текст Просто текст Просто текст ;",
			"ААХАХАХАХАХХАХАХАХАХАХХАХАХАХАХХАХАХА ;",
			"Не смотри сюда.       Ну вот, ты посмотрел(     ;",
			"Привет ;",
			"Супер текст;",
			"ЗАЧЕМ ПОЧЕМУ ЗАЧЕМ ПОЧЕМУ ЗАЧЕМ ПОЧЕМУ;",
			"Script Anekdots.lua activated;",
			"ДРАТУТИ ПРИЯТНОГО ПРОСМОТРА;",
			"РАЗМАЗАНО;",
			"УУУУЭЭЭЭЭЭААААААААААААААА (с) Комар    ;",
			"Чат не читаю: не вижу перед собой, микрофон офнут;",
			"Загрузка лута в схрон;",
			"Какой-то рандомич стримит;",
			"Страшно, вырубай;",
        },
        
        timeBeforeChange = 5,
        currentTimer = 0,

        charsPerSecond = 10.0,
        minShowTime = 5.0,
        maxShowTime = 25.0,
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
    obj._processing = true
    return obj
end

function RandomText:createUi(props, currentTextSources, currentScenes)

    local textSourcesDisplay = obs.obs_properties_add_list(
        props, 
        self.mappedParams["sourceName"], "Текстовый источник", 
        obs.OBS_COMBO_TYPE_LIST,
        obs.OBS_COMBO_FORMAT_STRING
    )

    for index, name in ipairs(currentTextSources) do
        obs.obs_property_list_add_string(textSourcesDisplay, name, name)
    end
        
    obs.obs_properties_add_int(props, self.mappedParams["timeBeforeChange"], "Время показа стандартного текста (сек)", 0, 60, 1)
    obs.obs_properties_add_text(props, self.mappedParams["delimiter"], "Разделитель (по умолчанию ';')", obs.OBS_TEXT_DEFAULT)
    obs.obs_properties_add_text(props, self.mappedParams["defaultText"], "Стандартный текст", obs.OBS_TEXT_DEFAULT)
    obs.obs_properties_add_float(props, self.mappedParams["charsPerSecond"], "Скорость чтения (символов/сек)", 1.0, 100.0, 0.5)
    obs.obs_properties_add_float(props, self.mappedParams["minShowTime"], "Мин. время показа фразы (сек)", 0.5, 30.0, 0.5)
    obs.obs_properties_add_float(props, self.mappedParams["maxShowTime"], "Макс. время показа фразы (сек)", 1.0, 120.0, 0.5)
    obs.obs_properties_add_text(props, self.mappedParams["totalTextStr"], "Список фраз (через разделитель)", obs.OBS_TEXT_MULTILINE)

    return props
end

-- Экранирование спецсимволов Lua-паттернов
local function escape_pattern(s)
    return s:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
end

-- Расчёт времени показа текста по его длине
function RandomText:calculateShowTime(text)
    if self.properties.charsPerSecond <= 0 then return self.properties.minShowTime end
    local len = utf8 and utf8.len and utf8.len(text) or #text
    local time = len / self.properties.charsPerSecond
    if time < self.properties.minShowTime then time = self.properties.minShowTime end
    if time > self.properties.maxShowTime then time = self.properties.maxShowTime end
    return time
end

function RandomText:getRandomText(isDefault)
    if isDefault then return self.properties.defaultText end
    if #self.properties.totalText == 0 then return self.properties.defaultText end
    local index = math.random(1, #self.properties.totalText)
    return self.properties.totalText[index]
end

function RandomText:updateText()
    local time_text = self:getRandomText(false) .. " "
    self:updateSourceText(time_text)
    -- Рассчитываем время показа для следующей итерации
    self.properties.currentTimer = self:calculateShowTime(time_text)
end

function RandomText:functionCallback()
    if self._visible == false  or self._processing == false then return end
    self.properties.currentTimer = self.properties.currentTimer - 1.0
    
    -- Если время еще не вышло, просто ждем следующего тика
    if self.properties.currentTimer > 0 then
        return
    end
    self:updateText()
end

function RandomText:resetDefaultState(settings)
    self:updateSourceText(self.properties.defaultText)
    if self._processing then
        self.properties.currentTimer = self.properties.timeBeforeChange -- Задаем время ожидания
    end
end

return RandomText