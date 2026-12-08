# Favorite Hotkey

A [Playnite](https://playnite.link) extension that adds or removes the selected game(s) from **Favorites** with a hotkey.
Playnite has no native shortcut for this.

- Author: **DraKmuR**
- Default hotkey: **Shift+F** (desktop mode, click a game first)
- Change it in Playnite: **Add-ons > Extensions > Favorite Hotkey**
- Playnite's own hotkeys (F1, F3, F5, F11, F12, Ctrl+F, Ctrl+G, ...) can't be bound
- Hotkeys without Ctrl/Alt are ignored while typing in a text box
- No network access, no data collected

## Install

1. Download the `.pext` file from the [latest release](https://github.com/PhalanXdarKen/FavoriteHotkey/releases/latest)
2. Close Playnite
3. Double-click the `.pext` file and accept the install prompt
4. Start Playnite

## Build from source

Run `setup.bat` (installs the .NET SDK if missing, builds and installs the plugin).

## Other tools

`playnite://favtoggle` toggles favorite on the selected game(s); `playnite://favtoggle/on` and `/off` force a state.

## License

MIT