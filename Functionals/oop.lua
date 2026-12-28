
-- Базовый "конструктор класса". Возвращает таблицу с метатаблицей.
local function class(parent)
    local cls = {}
    if parent then
        setmetatable(cls, { __index = parent })
    end
    cls.__index = cls
    cls._parent = parent
    return cls
end

--теперь при обращении к Oop.class Lua будет искать поле class в таблице внутри __index.
return { class = class }