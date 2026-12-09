-- Файл: Functionals/init.lua

-- Принимаем root_dir из главного скрипта
return function(root_dir)
    print("Including in folder " .. root_dir)
    return {
        Oop          = dofile(root_dir .. "Functionals/oop.lua"),
        BaseFunctional = dofile(root_dir .. "Functionals/BaseFunctional.lua"),
        Countdown      = dofile(root_dir .. "Functionals/Countdown.lua"),
        Shutdown       = dofile(root_dir .. "Functionals/Shutdown.lua"),
        RandomText     = dofile(root_dir .. "Functionals/RandomText.lua"),
        FunctionalManager = dofile(root_dir .. "Functionals/Manager.lua"),
    }
end