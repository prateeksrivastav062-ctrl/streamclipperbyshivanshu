@echo off
setlocal EnableExtensions EnableDelayedExpansion
cd /d "%~dp0"
title StreamClipper

echo ========================================================
echo   StreamClipper - Turn YouTube Videos into Shorts
echo ========================================================
echo.

REM Include user-local tool folders (Deno, WinGet links, local tools)
set "PATH=%~dp0tools\ffmpeg\bin;%~dp0tools\deno;%USERPROFILE%\.deno\bin;%LOCALAPPDATA%\Microsoft\WinGet\Links;%PATH%"

REM 1. Check Python
python --version >nul 2>&1
if errorlevel 1 (
    echo Python was not found. Trying to install Python automatically...
    where winget >nul 2>&1
    if not errorlevel 1 (
        winget install -e --id Python.Python.3.12 --accept-package-agreements --accept-source-agreements
    )
    python --version >nul 2>&1
    if errorlevel 1 (
        echo.
        echo Please install Python 3.11 or newer from https://www.python.org/downloads/
        echo Make sure to check "Add python.exe to PATH" during installation.
        pause
        exit /b 1
    )
)

REM 2. First-time setup (Python packages, yt-dlp, FFmpeg, Deno)
if not exist ".setup_done" (
    echo First-time setup: checking required tools...
    echo.

    echo [1/4] Installing Python packages and yt-dlp...
    python -m pip install --upgrade -r requirements.txt
    if errorlevel 1 (
        echo.
        echo Could not install Python packages. Please check your internet connection and try again.
        pause
        exit /b 1
    )
    python -m pip install --upgrade yt-dlp >nul 2>&1

    echo [2/4] Checking FFmpeg...
    where ffmpeg >nul 2>&1
    if errorlevel 1 (
        echo Installing FFmpeg...
        where winget >nul 2>&1
        if not errorlevel 1 (
            winget install -e --id Gyan.FFmpeg --accept-package-agreements --accept-source-agreements
        )
        where ffmpeg >nul 2>&1
        if errorlevel 1 (
            echo Downloading FFmpeg portable build into tools\ffmpeg...
            powershell -NoProfile -ExecutionPolicy Bypass -Command "$zip='%~dp0tools\ffmpeg.zip'; New-Item -ItemType Directory -Force -Path '%~dp0tools' | Out-Null; Invoke-WebRequest -Uri 'https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip' -OutFile $zip; Expand-Archive -Path $zip -DestinationPath '%~dp0tools\ffmpeg_tmp' -Force; $sub = Get-ChildItem '%~dp0tools\ffmpeg_tmp' | Select-Object -First 1; Move-Item -Force $sub.FullName '%~dp0tools\ffmpeg'; Remove-Item -Recurse -Force '%~dp0tools\ffmpeg_tmp',$zip"
            set "PATH=%~dp0tools\ffmpeg\bin;%PATH%"
        )
    )

    echo [3/4] Checking Deno...
    where deno >nul 2>&1
    if errorlevel 1 (
        echo Installing Deno...
        where winget >nul 2>&1
        if not errorlevel 1 (
            winget install -e --id DenoLand.Deno --accept-package-agreements --accept-source-agreements
        )
        where deno >nul 2>&1
        if errorlevel 1 (
            powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://deno.land/install.ps1 | iex"
        )
        set "PATH=%USERPROFILE%\.deno\bin;%PATH%"
    )

    echo [4/4] Saving setup status...
    echo ok> .setup_done
    echo Setup complete!
    echo.
)

REM Quick self-check if someone deleted a Python package later
python -c "import gradio, yt_dlp" >nul 2>&1
if errorlevel 1 (
    echo Installing missing Python packages...
    python -m pip install -r requirements.txt
)

REM 3. Ask for Gemini API key once and save to .env
python -c "from streamclipper.friendly import has_gemini_key; raise SystemExit(0 if has_gemini_key('.env') else 1)" >nul 2>&1
if errorlevel 1 (
    echo.
    echo You need a Gemini API key to pick the best viral moments.
    echo Get a free key at: https://aistudio.google.com/apikey
    echo.
    set /p USER_GEMINI_KEY=Paste your Gemini API key and press Enter: 
    if "!USER_GEMINI_KEY!"=="" (
        echo.
        echo No key entered. You can double-click START_APP.bat again whenever you have your key.
        pause
        exit /b 1
    )
    python -c "import os, pathlib; k=os.environ.get('USER_GEMINI_KEY','').strip(); p=pathlib.Path('.env'); lines=[l for l in p.read_text(encoding='utf-8').splitlines() if not l.strip().startswith('GEMINI_API_KEY=')] if p.exists() else []; lines.append(f'GEMINI_API_KEY={k}'); p.write_text('\n'.join(lines)+'\n', encoding='utf-8')"
    echo Saved your Gemini API key to .env!
    echo.
)

REM 4. Launch app and open browser automatically
echo Starting StreamClipper... Your browser will open automatically.
echo Keep this window open while making Shorts.
echo.
python gradio_app.py

if errorlevel 1 (
    echo.
    echo StreamClipper stopped with an error. Check your setup and try again.
    pause
)
