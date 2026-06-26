@echo off
setlocal

set "ROOT=%~dp0.."
set "OSS=%ROOT%\tools\oss-cad-suite\oss-cad-suite"

if not exist "%OSS%\bin\yosys.exe" (
  echo ERROR: OSS CAD Suite not found at:
  echo   %OSS%
  echo.
  echo Download the Windows x64 package from:
  echo   https://github.com/YosysHQ/oss-cad-suite-build/releases/latest
  echo and extract it under tools\oss-cad-suite.
  exit /b 1
)

set "PATH=%OSS%\bin;%OSS%\lib;%PATH%"

if "%~1"=="" (
  echo OSS CAD Suite enabled:
  where yosys
  yosys -V
  where iverilog
  iverilog -V
  where vvp
  vvp -V
  exit /b 0
)

%*
