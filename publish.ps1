# One-click publisher for the Playnite "Favorite Hotkey" extension.
#
#  1. Installs Git and the GitHub CLI only if they are missing
#  2. Logs you in to GitHub once (opens your browser)
#  3. Builds the plugin and packs it into a .pext
#  4. Creates the public GitHub repo (first run) or pushes your changes (later runs)
#  5. Publishes a GitHub Release with the .pext attached
#  6. Writes installer.yaml + addon-manifest.yaml, ready for Playnite's add-on database
#
# To publish an update: raise "Version:" in extension.yaml, then run publish.bat again.
#
# Usage:  publish.bat
#         publish.bat -RepoName "MyRepo" -PlayniteDir "D:\Games\Playnite"

param(
    [string]$PlayniteDir = "E:\EMULATION\PLAYNITE",
    [string]$RepoName = "FavoriteHotkey",
    [string]$Changelog = "Configurable hotkey to add or remove the selected game(s) from Favorites"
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

function Write-Utf8($path, $text) {
    [IO.File]::WriteAllText((Join-Path $PWD $path), $text, (New-Object System.Text.UTF8Encoding($false)))
}

# Runs a native command without PowerShell turning stderr output into errors.
function Exec([scriptblock]$Block, [switch]$AllowFail) {
    $old = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try { $out = & $Block 2>&1 | ForEach-Object { "$_" } }
    finally { $ErrorActionPreference = $old }
    $code = $LASTEXITCODE
    if ($code -ne 0 -and -not $AllowFail) { throw "Command failed (exit code $code):`n$($out -join "`n")" }
    return @{ Code = $code; Out = ($out -join "`n") }
}

function Get-Yaml($key) {
    $m = Select-String -Path "extension.yaml" -Pattern "^$key\s*:\s*(.+?)\s*$"
    if (-not $m) { throw "'$key' not found in extension.yaml" }
    return $m.Matches[0].Groups[1].Value
}

function Ensure-Tool($cmd, $wingetId, $label, $extraDir) {
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue) -and (Test-Path (Join-Path $extraDir "$cmd.exe"))) {
        $env:Path += ";$extraDir"
    }
    if (Get-Command $cmd -ErrorAction SilentlyContinue) { Ok "$label already installed, skipping install"; return }

    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw "$label is missing and winget is not available. Install $label manually and run this again."
    }
    Info "Installing $label with winget (a Windows permission prompt may appear)..."
    & winget install --id $wingetId -e --accept-package-agreements --accept-source-agreements
    Refresh-Path
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue) -and (Test-Path (Join-Path $extraDir "$cmd.exe"))) {
        $env:Path += ";$extraDir"
    }
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) { throw "$label install did not complete. Install it manually and run this again." }
    Ok "$label installed"
}

try {
    if (-not (Test-Path "extension.yaml")) { throw "extension.yaml not found. Run this from the project folder." }
    $id      = Get-Yaml "Id"
    $name    = Get-Yaml "Name"
    $author  = Get-Yaml "Author"
    $version = Get-Yaml "Version"
    $tag     = "v$version"
    $pextName = "{0}_{1}.pext" -f $id, ($version -replace '\.', '_')

    Step "Checking tools (.NET SDK, Git, GitHub CLI)"
    if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) { throw ".NET SDK not found. Run setup.bat first, then publish.bat." }
    Ok ".NET SDK found"
    Ensure-Tool "git" "Git.Git" "Git" "$env:ProgramFiles\Git\cmd"
    Ensure-Tool "gh" "GitHub.cli" "GitHub CLI" "$env:ProgramFiles\GitHub CLI"

    Step "Logging in to GitHub"
    $auth = Exec { gh auth status } -AllowFail
    if ($auth.Code -ne 0) {
        Info "A browser window will open. Sign in and approve the login."
        & gh auth login --web --git-protocol https
        if ($LASTEXITCODE -ne 0) { throw "GitHub login failed or was cancelled." }
    }
    $login = (Exec { gh api user --jq .login }).Out.Trim()
    $uid   = (Exec { gh api user --jq .id }).Out.Trim()
    Ok "Logged in as $login"

    Step "Building the plugin"
    & dotnet build "FavoriteHotkey.csproj" -c Release --nologo
    if ($LASTEXITCODE -ne 0) { throw "Build failed. Read the errors above." }

    Step "Packing $pextName"
    $stage  = Join-Path $env:TEMP "FavoriteHotkey_stage"
    $outDir = Join-Path $PSScriptRoot "dist"
    foreach ($d in @($stage, $outDir)) {
        if (Test-Path $d) { Remove-Item $d -Recurse -Force }
        New-Item -ItemType Directory -Force -Path $d | Out-Null
    }
    Copy-Item "bin\Release\net462\FavoriteHotkey.dll" $stage
    Copy-Item "extension.yaml" $stage

    $pext = $null
    $toolbox = Join-Path $PlayniteDir "Toolbox.exe"
    if (Test-Path $toolbox) {
        Exec { & $toolbox pack $stage $outDir } -AllowFail | Out-Null
        $pext = Get-ChildItem $outDir -Filter *.pext -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($pext) { Ok "Packed with Playnite's Toolbox" }
    }
    if (-not $pext) {
        Info "Toolbox not available or failed, packing as a ZIP-based .pext instead..."
        $zip = Join-Path $outDir "package.zip"
        Compress-Archive -Path (Join-Path $stage "*") -DestinationPath $zip -Force
        Move-Item $zip (Join-Path $outDir $pextName) -Force
        $pext = Get-Item (Join-Path $outDir $pextName)
    }
    $pextName = $pext.Name
    Ok "Created $($pext.FullName)"

    Step "Preparing repository files"
    if (-not (Test-Path ".git")) {
        Exec { git init } | Out-Null
        Exec { git branch -M main } -AllowFail | Out-Null
    }
    $gitName = (Exec { git config user.name } -AllowFail).Out.Trim()
    if (-not $gitName) {
        Exec { git config user.name $author } | Out-Null
        Exec { git config user.email "$uid+$login@users.noreply.github.com" } | Out-Null
    }

    Write-Utf8 ".gitignore" "bin/`nobj/`ndist/`n*.pext`n"

    if (-not (Test-Path "README.md")) {
        $readme = @"
# $name

A [Playnite](https://playnite.link) extension that adds or removes the selected game(s) from **Favorites** with a hotkey.
Playnite has no native shortcut for this.

- Author: **$author**
- Default hotkey: **Shift+F** (desktop mode, click a game first)
- Change it in Playnite: **Add-ons > Extensions > $name**
- Playnite's own hotkeys (F1, F3, F5, F11, F12, Ctrl+F, Ctrl+G, ...) can't be bound
- Hotkeys without Ctrl/Alt are ignored while typing in a text box
- No network access, no data collected

## Install

1. Download the ``.pext`` file from the [latest release](https://github.com/$login/$RepoName/releases/latest)
2. Close Playnite
3. Double-click the ``.pext`` file and accept the install prompt
4. Start Playnite

## Build from source

Run ``setup.bat`` (installs the .NET SDK if missing, builds and installs the plugin).

## Other tools

``playnite://favtoggle`` toggles favorite on the selected game(s); ``playnite://favtoggle/on`` and ``/off`` force a state.

## License

MIT
"@
        Write-Utf8 "README.md" $readme
    }

    $date = Get-Date -Format "yyyy-MM-dd"
    $installer = @"
AddonId: $id
Packages:
  - Version: $version
    RequiredApiVersion: 6.11.0
    ReleaseDate: $date
    PackageUrl: https://github.com/$login/$RepoName/releases/download/$tag/$pextName
    Changelog:
      - $Changelog
"@
    Write-Utf8 "installer.yaml" $installer

    $manifest = @"
AddonId: $id
Type: Generic
Name: $name
Author: $author
ShortDescription: Add or remove the selected game from Favorites with a configurable hotkey.
InstallerManifestUrl: https://raw.githubusercontent.com/$login/$RepoName/main/installer.yaml
SourceUrl: https://github.com/$login/$RepoName
Tags: ['favorites', 'hotkey', 'shortcut']
"@
    Write-Utf8 "addon-manifest.yaml" $manifest
    Ok "README.md, installer.yaml and addon-manifest.yaml are ready"

    Step "Uploading to GitHub"
    Exec { git add -A } | Out-Null
    if ((Exec { git status --porcelain }).Out.Trim()) {
        Exec { git commit -m "Release $tag" } | Out-Null
    }
    $hasRemote = (Exec { git remote }).Out.Trim()
    if (-not $hasRemote) {
        Exec { gh repo create $RepoName --public --source . --remote origin --push --description "Playnite extension: configurable hotkey to add/remove the selected game from Favorites" } | Out-Null
        Ok "Created https://github.com/$login/$RepoName"
    } else {
        Exec { git push -u origin main } | Out-Null
        Ok "Pushed changes"
    }

    Step "Publishing release $tag"
    $notes = "$Changelog`n`nInstall: close Playnite, double-click the .pext file, start Playnite. Then set your hotkey in Add-ons > Extensions > $name."
    $exists = (Exec { gh release view $tag } -AllowFail).Code -eq 0
    if ($exists) {
        Exec { gh release upload $tag $pext.FullName --clobber } | Out-Null
        Ok "Release $tag already existed, file replaced"
    } else {
        Exec { gh release create $tag $pext.FullName --title "$name $version" --notes $notes } | Out-Null
        Ok "Release $tag published"
    }

    Write-Host ""
    Write-Host "Done. Share this link:" -ForegroundColor Green
    Write-Host "  https://github.com/$login/$RepoName/releases/latest" -ForegroundColor Green
    Write-Host ""
    Write-Host "Playnite add-on database: new plugin submissions are on hold. Your manifests are in the repo," -ForegroundColor Yellow
    Write-Host "ready for when submissions reopen (addon-manifest.yaml + installer.yaml)." -ForegroundColor Yellow
}
catch {
    Write-Host ""
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
