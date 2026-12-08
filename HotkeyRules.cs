using System;
using System.Collections.Generic;
using System.Windows.Input;

namespace FavoriteHotkey
{
    internal static class HotkeyRules
    {
        public const string DefaultKey = "F";
        public const string DefaultModifiers = "Shift";

        // Native Playnite desktop-mode hotkeys (from the Playnite docs) plus keys
        // that would break normal navigation / editing. These can't be bound.
        private static readonly Dictionary<string, string> Reserved =
            new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
        {
            { "F1", "About dialog" },
            { "F3", "Edit selected game(s)" },
            { "F5", "Refresh game library" },
            { "F11", "Fullscreen mode" },
            { "F12", "Reload script extensions" },
            { "Ctrl+G", "Toggle Filter panel" },
            { "Ctrl+E", "Toggle Explorer panel" },
            { "Ctrl+D", "Metadata download window" },
            { "Ctrl+F", "Focus the search box" },
            { "Ctrl+Q", "Emulated games wizard" },
            { "Ctrl+T", "Platforms and emulators" },
            { "Alt+Q", "Exit Playnite" },
            { "Insert", "Add a new game" },
            { "Delete", "Remove selected game(s)" },
            { "Enter", "Start or install a game" },
            { "Ctrl+A", "Select all games" },
            { "Ctrl+C", "Copy" },
            { "Ctrl+V", "Paste" },
            { "Ctrl+X", "Cut" },
            { "Ctrl+Z", "Undo" },
            { "Ctrl+Y", "Redo" },
            { "Alt+F4", "Close window" },
            { "Escape", "Cancel / close" },
            { "Tab", "Move focus" },
            { "Space", "Select" },
            { "Backspace", "Edit text" },
            { "Up", "Navigation" },
            { "Down", "Navigation" },
            { "Left", "Navigation" },
            { "Right", "Navigation" },
            { "Home", "Navigation" },
            { "End", "Navigation" },
            { "PageUp", "Navigation" },
            { "PageDown", "Navigation" }
        };

        public static bool IsModifierKey(Key key)
        {
            return key == Key.LeftCtrl || key == Key.RightCtrl ||
                   key == Key.LeftAlt || key == Key.RightAlt ||
                   key == Key.LeftShift || key == Key.RightShift ||
                   key == Key.LWin || key == Key.RWin;
        }

        public static Key NormalizeKey(KeyEventArgs e)
        {
            Key k = e.Key;
            if (k == Key.System) k = e.SystemKey;
            else if (k == Key.ImeProcessed) k = e.ImeProcessedKey;
            else if (k == Key.DeadCharProcessed) k = e.DeadCharProcessedKey;
            return k;
        }

        public static string DisplayKey(Key key)
        {
            switch (key)
            {
                case Key.Return: return "Enter";
                case Key.Back: return "Backspace";
                case Key.Prior: return "PageUp";
                case Key.Next: return "PageDown";
                case Key.D0: return "0";
                case Key.D1: return "1";
                case Key.D2: return "2";
                case Key.D3: return "3";
                case Key.D4: return "4";
                case Key.D5: return "5";
                case Key.D6: return "6";
                case Key.D7: return "7";
                case Key.D8: return "8";
                case Key.D9: return "9";
                default: return key.ToString();
            }
        }

        public static string Format(ModifierKeys mods, Key key)
        {
            var parts = new List<string>();
            if ((mods & ModifierKeys.Control) != 0) parts.Add("Ctrl");
            if ((mods & ModifierKeys.Alt) != 0) parts.Add("Alt");
            if ((mods & ModifierKeys.Shift) != 0) parts.Add("Shift");
            if ((mods & ModifierKeys.Windows) != 0) parts.Add("Win");
            parts.Add(DisplayKey(key));
            return string.Join("+", parts);
        }

        /// <summary>Returns null if the combination is allowed, otherwise a message for the user.</summary>
        public static string Validate(Key key, ModifierKeys mods)
        {
            if (key == Key.None) return "Pick a valid key.";
            if (IsModifierKey(key)) return "Press a key together with the modifiers, not a modifier on its own.";
            if ((mods & ModifierKeys.Windows) != 0)
                return "Combinations with the Windows key are handled by Windows and can't be used.";

            string name = Format(mods, key);
            string what;
            if (Reserved.TryGetValue(name, out what))
                return name + " is already used by Playnite (" + what + "). Choose another combination.";

            return null;
        }

        public static bool TryParse(FavoriteHotkeySettings s, out Key key, out ModifierKeys mods)
        {
            key = Key.None;
            mods = ModifierKeys.None;
            if (s == null || string.IsNullOrEmpty(s.HotkeyKey)) return false;
            if (!Enum.TryParse(s.HotkeyKey, out key)) return false;
            if (!Enum.TryParse(s.HotkeyModifiers ?? "None", out mods)) return false;
            return true;
        }
    }
}
