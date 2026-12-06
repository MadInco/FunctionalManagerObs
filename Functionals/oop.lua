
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

-- 🛠 ПРАВИЛЬНЫЙ УНИВЕРСАЛЬНЫЙ КОСТЫЛЬ
-- Назначаем функции метатаблицу. Теперь при обращении к Oop.class
-- Lua будет искать поле class в таблице внутри __index.
return { class = class }

--[[

local Oop = {}
--- Создает новый класс, опционально наследуясь от parent
-- @param parent [table|nil] Родительский класс
-- @return table Новый класс
function Oop.class(parent)
    local cls = {}
    cls.__index = cls
    cls._parent = parent
    cls._virtuals = {}

    if parent then
        setmetatable(cls, { __index = parent })
    end

    -- Конструктор экземпляра
    function cls.new(...)
        local instance = setmetatable({}, cls)
        if instance.init then
            instance:init(...)
        end
        return instance
    end

    -- Регистрация виртуального метода
    function cls:virtual(name, defaultImpl)
        self._virtuals[name] = true
        if defaultImpl then
            self[name] = defaultImpl
        end
    end

    -- Безопасное переопределение метода
    function cls:override(name, func)
        assert(type(func) == "function", "override: second argument must be a function")

        -- Проверяем, что метод действительно объявлен как virtual в цепочке наследования
        local isVirtual = false
        local current = self._parent
        while current do
            if current._virtuals and current._virtuals[name] then
                isVirtual = true
                break
            end
            current = current._parent
        end

        assert(isVirtual, string.format(
            "override: method '%s' is not declared as virtual in any parent class", name
        ))

        self[name] = func
    end

    return cls
end

return Oop



local Oop = require("oop")

-- Базовый класс
local Animal = Oop.class()

Animal:virtual("speak", function(self)
    print("...")
end)

function Animal:init(name)
    self.name = name
end

-- Наследник с корректным override
local Dog = Oop.class(Animal)

Dog:override("speak", function(self)
    print(self.name .. " says: Woof!")
end)

-- Попытка переопределить НЕ-виртуальный метод вызовет ошибку:
-- Dog:override("init", function(self) end)  --> ERROR!

-- Создание экземпляров
local dog = Dog.new("Rex")
dog:speak()  --> Rex says: Woof!


]]