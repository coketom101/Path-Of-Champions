@echo off
rem Usage: run_tests.bat "C:\path\to\Godot_console.exe"
if "%~1"=="" (echo Pass the path to the Godot 4 console executable. & exit /b 1)
"%~1" --headless --path "%~dp0." --import
"%~1" --headless --path "%~dp0." -s tests/run_tests.gd > "%~dp0test_output.txt" 2>&1
type "%~dp0test_output.txt"
findstr /C:"SCRIPT ERROR" "%~dp0test_output.txt" >nul && echo WARNING: script errors were found. Please send test_output.txt.
