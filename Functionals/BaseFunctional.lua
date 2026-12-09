local obs = obslua
local path = script_path():gsub("//", "/")
local Oop = dofile(path .. "Functionals/oop.lua")
local class = Oop.class
local BaseFunctional = class()  -- без родителя

function BaseFunctional:new(name, title)
    local obj = setmetatable({}, self)
    
    if name == nil then error("Empty name detected") end
    obj._name = name
    obj._title = title
    obj._id = -1
    obj._description = "No description"
    obj._processing = false
    obj._visible = false
    obj._obs = obs or nil
    obj._source = nil
    obj._sourceName = ""
    obj.properties = {}
    obj.mappedParams = {}

    -- СОХРАНЯЕМ ссылки на функции, чтобы потом их отключить!
    obj._onShow = function() 
        obj:activate(true)
    end
    obj._onHide = function() 
        obj:activate(false) 
    end

    return obj
end

function BaseFunctional:mappingNames(mappedParams)
    --print(obj._name .. "mapped parameters")
    local temp = ""
    if self._name ~= "" then
        temp = self._name .. "_"
    end
    for _, par in pairs(mappedParams) do
        self.mappedParams[par] =  temp .. par
        --print(obj.mappedParams[par])
    end
    --print(obj._name .. "mapped parameters end")
end

function BaseFunctional:getParam(par)
    return self.mappedParams[par]
end

function BaseFunctional:getSource()
    return self._source
end
function BaseFunctional:setDescription(text)
    self._description = text
end
function BaseFunctional:getDescription()
    return self._description
end
function BaseFunctional:getName()      
    return self._name
end
function BaseFunctional:getTitle()        
    return self._title
end
function BaseFunctional:setId(id)         
    self._id = id
end
function BaseFunctional:getId()        
    return self._id
end
function BaseFunctional:activate(boolValue)
    --print(":" .. self._name.. ":status active ".. tostring(boolValue))
    self._visible = boolValue
    self:resetTimer(boolValue)
    self:updateText()
end
function BaseFunctional:getMetaData()
    local count = 0
    for _ in pairs(self.properties) do
        count = count + 1
    end

    return string.format("id=%d | %s | %s | props: %d",
        self:getId(),
        self:getName(),
        self:getDescription(),
        count
    )
end
function BaseFunctional:setSourceName(name)
    if name == "" then
        print(":" .. self._name.. ":nil source name for updating")
        return
    end
    if self._sourceName == name then
        return
    end
    self._sourceName = name
    self:updateSource() -- Переподключаемся только при смене источника
end
function BaseFunctional:updateSourceText(text)
    if self.properties.text_source_name == "" then
        print(":" .. self._name.. ":nil text for updating")
        return
    end
    local source = self:getSource()
    if source == nil then
        print(":" .. self._name.. ":nil source for updating: " .. text)
        return
    end
    print(":" .. self._name.. ":Update text in source to: " .. text)
    
    local settings = obs.obs_source_get_settings(source)
    if settings == nil then
        print(":" .. self._name.. ":nil source setting for updating: ")
        return
    end
    obs.obs_data_set_string(settings, "text", text)
    obs.obs_source_update(source, settings)
    obs.obs_data_release(settings)
    ---obs.obs_source_release(source)
end

function BaseFunctional:connectSource() 
    local name = self._sourceName
    if name == "" then return false end
    
    if self._source ~= nil then
        self:disconnectSource()
    end
    self._source = obs.obs_get_source_by_name(name)
    if not self._source then return false end
    
    local sh = obs.obs_source_get_signal_handler(self._source)
    
    if sh == nil then
        obs.obs_source_release(self._source)
        self._source = nil
        return false
    end
    -- ПРОВЕРЯЕМ ТЕКУЩУЮ ВИДИМОСТЬ ИСТОЧНИКА!
    -- obs_source_showing возвращает true, если источник виден на текущей активной сцене
    self._visible = obs.obs_source_active(self._source)
    if self._visible then
        print(":" .. self._name .. ": Source is already visible")
    else
        print(":" .. self._name .. ": Source is hidden")
    end

	if self._onShow then
        obs.signal_handler_connect(sh, "activate", self._onShow)
    end
	if self._onHide then
        obs.signal_handler_connect(sh, "deactivate", self._onHide)
    end
    return true
end

function BaseFunctional:disconnectSource() 
    if self._source == nil then
		return
    end
	local sh = obs.obs_source_get_signal_handler(self._source)
    if sh == nil then
        obs.obs_source_release(self._source)
        self._source = nil
	    self._visible = false
        return false
    end
	-- Отключаем сигналы
	if self._onShow then
		obs.signal_handler_disconnect(sh, "activate", self._onShow)
	end
	if self._onHide then
		obs.signal_handler_disconnect(sh, "deactivate", self._onHide)
	end
	
	obs.obs_source_release(self._source)
	self._source = nil
	self._visible = false
end

function BaseFunctional:updateSource()
    -- Если старый источник был — отключаемся
    if self._source ~= nil then
        self:disconnectSource()
    end
    
    -- Подключаемся к новому источнику
    self:connectSource()
end

function BaseFunctional:functionCallback() 
	print("call method class for object " .. self._name .. " without implementation functionCallback()")
end

function BaseFunctional:saveConfig() 
	print("call method class for object " .. self._name .. " without implementation saveConfig()")
end

function BaseFunctional:resetDefaultState(settings) 
	print("call method class for object " .. self._name .. " without implementation resetDefaultState(settings)")
end

function BaseFunctional:loadConfig() 
	print("call method class for object " .. self._name .. " without implementation loadConfig() ")
end

function BaseFunctional:createUi(props, currentTextSources, currentScenes) 
	print("call method class for object " .. self._name .. " without implementation createUi(props, currentTextSources, currentScenes)")
    return props
end

function BaseFunctional:applySettings(settings)
	print("call method class for object " .. self._name .. " without implementation applySettings(settings)")
end

function BaseFunctional:resetTimer(boolValue)
    print("call method class for object " .. self._name .. " without implementation resetTimer()")
end

--[[
local function TestScript()
    local someFunc = BaseFunctional:new("TEST", "Test func")
    print(someFunc:getName())
    print(someFunc:getDescription())
    someFunc:setDescription("TEST DESCR")
    print(someFunc:getDescription())
    print(someFunc:getMetaData())
end
TestScript()
]]

return BaseFunctional