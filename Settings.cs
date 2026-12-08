using Playnite.SDK;
using System.Collections.Generic;

namespace FavoriteHotkey
{
    public class FavoriteHotkeySettings
    {
        // Stored as text, e.g. HotkeyKey = "F", HotkeyModifiers = "Shift"  (or "Control, Shift")
        public string HotkeyKey { get; set; } = HotkeyRules.DefaultKey;
        public string HotkeyModifiers { get; set; } = HotkeyRules.DefaultModifiers;
    }

    public class FavoriteHotkeySettingsViewModel : ObservableObject, ISettings
    {
        private readonly FavoriteHotkeyPlugin plugin;
        private FavoriteHotkeySettings settings;
        private FavoriteHotkeySettings editingClone;

        public FavoriteHotkeySettings Settings
        {
            get { return settings; }
            set { settings = value; OnPropertyChanged(); }
        }

        public FavoriteHotkeySettingsViewModel(FavoriteHotkeyPlugin plugin)
        {
            this.plugin = plugin;
            Settings = plugin.LoadPluginSettings<FavoriteHotkeySettings>() ?? new FavoriteHotkeySettings();
        }

        public void BeginEdit()
        {
            editingClone = new FavoriteHotkeySettings
            {
                HotkeyKey = Settings.HotkeyKey,
                HotkeyModifiers = Settings.HotkeyModifiers
            };
        }

        public void CancelEdit()
        {
            Settings = editingClone;
        }

        public void EndEdit()
        {
            plugin.SavePluginSettings(Settings);
        }

        public bool VerifySettings(out List<string> errors)
        {
            errors = new List<string>();

            System.Windows.Input.Key key;
            System.Windows.Input.ModifierKeys mods;
            if (!HotkeyRules.TryParse(Settings, out key, out mods))
            {
                errors.Add("Pick a valid hotkey.");
            }
            else
            {
                string error = HotkeyRules.Validate(key, mods);
                if (error != null) errors.Add(error);
            }

            return errors.Count == 0;
        }
    }
}
