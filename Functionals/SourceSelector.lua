-- =========Глобал переменные============================
local obs = obslua
local path = script_path():gsub("//", "/")
local Oop = dofile(path .. "Functionals/oop.lua")
local class = Oop.class
local SourceSelector = class()  -- без родителя

function SourceSelector:new()
    local obj = setmetatable({}, self)
    obj.properties = {
       sources = {},
    }
    
    return obj
end