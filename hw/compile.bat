@echo off
cd /d "%~dp0"
where quartus_sh >nul 2>&1
if %errorlevel%==0 (
    quartus_sh -t compile.tcl
) else if exist "C:\intelFPGA_lite\18.1\quartus\bin64\quartus_sh.exe" (
    "C:\intelFPGA_lite\18.1\quartus\bin64\quartus_sh.exe" -t compile.tcl
) else (
    echo ERROR: quartus_sh not found in PATH or C:\intelFPGA_lite\18.1\quartus\bin64
    pause
    exit /b 1
)
pause
