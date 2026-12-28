@echo off
set output=Total.txt

:: Очищаем файл, если он уже существует
if exist "%output%" del "%output%"

type Functionals\oop.lua >> "%output%"
echo. >> "%output%"
type FunctionalManager.lua >> "%output%"
echo. >> "%output%"
type Functionals\Manager.lua >> "%output%"
echo. >> "%output%"
type Functionals\BaseFunctional.lua >> "%output%"
echo. >> "%output%"
type Functionals\Countdown.lua >> "%output%"
echo. >> "%output%"
type Functionals\Shutdown.lua >> "%output%"
echo. >> "%output%"
type Functionals\RandomText.lua >> "%output%"