local path = script_path():gsub("//", "/")
local Oop = dofile(path .. "Functionals/oop.lua")
local class = Oop.class

Coroutine = class()

function Coroutine:new(lambda)
    local obj = setmetatable({}, self)
    obj.co = nil
    obj.result = nil
    obj.success = false

    if type(lambda) == "function" then
        obj.co = coroutine.create(lambda)
    end
    return obj
end

function Coroutine:resume(...)
    if (self.co ~= nil) then 
        self.success, self.result = coroutine.resume(self.co, ...)
        return self.result
    end
end

function Coroutine:status()
    if (self.co ~= nil) then 
        return coroutine.status(self.co)
    end
end

return Coroutine