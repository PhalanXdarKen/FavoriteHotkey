# Full automatic setup for the Playnite "Favorite Hotkey" plugin.
#
#  1. Checks for the .NET SDK and installs it only if it is missing
#  2. Closes Playnite, builds the plugin and copies it to Playnite\Extensions
#  3. Removes the old AutoHotkey hotkey from the previous version (if present)
#  4. Starts Playnite again
#
# The hotkey is now configured inside Playnite:
#   Add-ons > Extensions > Favorite Hotkey  (default: Shift+F)
#
# Usage:  setup.bat            (or)   setup.bat -PlayniteDir "D:\Games\Playnite"

param(
    [string]$PlayniteDir = "E:\EMULATION\PLAYNITE"
)

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

function Step($msg) { Write-Host ""; Write-Host "==> $msg" -ForegroundColor Cyan }
function Ok($msg)   { Write-Host "    [OK] $msg" -ForegroundColor Green }
function Info($msg) { Write-Host "    $msg" }

function Refresh-Path {
    $machine = [Environment]::GetEnvironmentVariable("Path", "Machine")
    $user    = [Environment]::GetEnvironmentVariable("Path", "User")
    $env:Path = "$machine;$user"
}

# ---------- .NET SDK ----------
function Test-DotNetSdk {
    if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) {
        foreach ($dir in @("$env:ProgramFiles\dotnet", "$env:LOCALAPPDATA\Microsoft\dotnet")) {
            if (Test-Path (Join-Path $dir "dotnet.exe")) { $env:Path += ";$dir"; break }
        }
    }
    if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) { return $false }

    foreach ($line in (& dotnet --list-sdks 2>$null)) {
        if ($line -match '^(\d+)\.' -and [int]$Matches[1] -ge 6) { return $true }
    }
    return $false
}

function Install-DotNetSdk {
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        Info "Installing .NET 8 SDK with winget (a Windows permission prompt may appear)..."
        & winget install --id Microsoft.DotNet.SDK.8 -e --accept-package-agreements --accept-source-agreements
        Refresh-Path
        if (Test-DotNetSdk) { return }
        Info "winget did not complete the install, trying Microsoft's dotnet-install script..."
    }
    $installer = Join-Path $env:TEMP "dotnet-install.ps1"
    Invoke-WebRequest "https://dot.net/v1/dotnet-install.ps1" -OutFile $installer -UseBasicParsing
    & powershell -NoProfile -ExecutionPolicy Bypass -File $installer -Channel 8.0
    if (-not (Test-DotNetSdk)) { throw "Could not install the .NET SDK automatically. Install it from https://dotnet.microsoft.com/download and run this again." }
}

try {
    $playniteExe = Join-Path $PlayniteDir "Playnite.DesktopApp.exe"
    if (-not (Test-Path $playniteExe)) {
        throw "Playnite.DesktopApp.exe not found in '$PlayniteDir'. Run again with -PlayniteDir ""your\playnite\folder""."
    }

    Step "Checking .NET SDK"
    if (Test-DotNetSdk) { Ok ".NET SDK already installed, skipping install" }
    else                { Install-DotNetSdk; Ok ".NET SDK installed" }

    Step "Closing Playnite (if it is running)"
    $procs = Get-Process -Name "Playnite.DesktopApp" -ErrorAction SilentlyContinue
    if ($procs) {
        $procs | ForEach-Object { $_.CloseMainWindow() | Out-Null }
        Start-Sleep -Seconds 3
        Get-Process -Name "Playnite.DesktopApp" -ErrorAction SilentlyContinue | Stop-Process -Force
        Ok "Playnite closed"
    } else {
        Ok "Playnite was not running"
    }

    Step "Building the plugin"
    & dotnet build FavoriteHotkey.csproj -c Release --nologo
    if ($LASTEXITCODE -ne 0) { throw "Build failed. Read the errors above." }

    Step "Installing the plugin into Playnite"
    $dest = Join-Path $PlayniteDir "Extensions\FavoriteHotkey"
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    Copy-Item "bin\Release\net462\FavoriteHotkey.dll" $dest -Force
    Copy-Item "extension.yaml" $dest -Force
    Ok "Copied to $dest"

    # Remove the plugin folder from before the rename, otherwise Playnite loads two copies
    $legacyExt = Join-Path $PlayniteDir "Extensions\FavoriteToggler"
    if (Test-Path $legacyExt) { Remove-Item $legacyExt -Recurse -Force; Ok "Removed old folder $legacyExt" }

    Step "Removing the old AutoHotkey hotkey (previous version)"
    $removed = $false
    Get-CimInstance Win32_Process -Filter "Name LIKE 'AutoHotkey%'" |
        Where-Object { $_.CommandLine -match 'playnite_favorite' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue; $removed = $true }
    $oldLnk = Join-Path ([Environment]::GetFolderPath("Startup")) "Playnite Favorite Hotkey.lnk"
    if (Test-Path $oldLnk) { Remove-Item $oldLnk -Force; $removed = $true }
    $oldDir = Join-Path $env:LOCALAPPDATA "FavoriteToggler"
    if (Test-Path $oldDir) { Remove-Item $oldDir -Recurse -Force; $removed = $true }
    if ($removed) { Ok "Old hotkey removed" } else { Ok "Nothing to remove" }

    Step "Starting Playnite"
    Start-Process -FilePath $playniteExe
    Ok "Done"

    Write-Host ""
    Write-Host "All set. Default hotkey: Shift+F (click a game first)." -ForegroundColor Green
    Write-Host "Change it in Playnite: Add-ons > Extensions > Favorite Hotkey." -ForegroundColor Green
}
catch {
    Write-Host ""
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
