using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;

namespace FavoriteHotkey
{
    /// <summary>Very small settings page built in code: click the box and press the hotkey you want.</summary>
    public class FavoriteHotkeySettingsView : UserControl
    {
        private readonly FavoriteHotkeySettingsViewModel vm;
        private readonly TextBox hotkeyBox;
        private readonly TextBlock status;

        public FavoriteHotkeySettingsView(FavoriteHotkeySettingsViewModel vm)
        {
            this.vm = vm;

            var panel = new StackPanel { Margin = new Thickness(20) };

            panel.Children.Add(new TextBlock
            {
                Text = "Hotkey that adds / removes the selected game(s) from Favorites:",
                TextWrapping = TextWrapping.Wrap,
                Margin = new Thickness(0, 0, 0, 10)
            });

            hotkeyBox = new TextBox
            {
                IsReadOnly = true,
                Width = 260,
                HorizontalAlignment = HorizontalAlignment.Left,
                Text = CurrentText()
            };
            hotkeyBox.PreviewKeyDown += OnHotkeyKeyDown;
            panel.Children.Add(hotkeyBox);

            var reset = new Button
            {
                Content = "Reset to Shift+F",
                HorizontalAlignment = HorizontalAlignment.Left,
                Margin = new Thickness(0, 10, 0, 0),
                Padding = new Thickness(12, 4, 12, 4)
            };
            reset.Click += (s, e) =>
            {
                vm.Settings.HotkeyKey = HotkeyRules.DefaultKey;
                vm.Settings.HotkeyModifiers = HotkeyRules.DefaultModifiers;
                hotkeyBox.Text = CurrentText();
                ShowStatus("Reset. Click Save to apply.", false);
            };
            panel.Children.Add(reset);

            status = new TextBlock
            {
                TextWrapping = TextWrapping.Wrap,
                Margin = new Thickness(0, 12, 0, 0)
            };
            panel.Children.Add(status);

            panel.Children.Add(new TextBlock
            {
                Text = "Click the box, then press the key combination you want, then press Save. " +
                       "Playnite's own hotkeys (F1, F3, F5, F11, F12, Ctrl+F, Ctrl+G, ...) can't be used. " +
                       "Hotkeys without Ctrl/Alt are ignored while you are typing in a text box.",
                TextWrapping = TextWrapping.Wrap,
                Opacity = 0.7,
                Margin = new Thickness(0, 16, 0, 0)
            });

            Content = panel;
        }

        private string CurrentText()
        {
            Key key;
            ModifierKeys mods;
            if (HotkeyRules.TryParse(vm.Settings, out key, out mods))
                return HotkeyRules.Format(mods, key);
            return "(none)";
        }

        private void OnHotkeyKeyDown(object sender, KeyEventArgs e)
        {
            e.Handled = true;

            Key key = HotkeyRules.NormalizeKey(e);
            if (key == Key.None || key == Key.DeadCharProcessed || HotkeyRules.IsModifierKey(key))
                return; // wait for the real key

            ModifierKeys mods = Keyboard.Modifiers;
            string error = HotkeyRules.Validate(key, mods);
            if (error != null)
            {
                ShowStatus(error, true);
                return;
            }

            vm.Settings.HotkeyKey = key.ToString();
            vm.Settings.HotkeyModifiers = mods.ToString();
            hotkeyBox.Text = HotkeyRules.Format(mods, key);
            ShowStatus("Hotkey set. Click Save to apply.", false);
        }

        private void ShowStatus(string text, bool isError)
        {
            status.Text = text;
            if (isError) status.Foreground = Brushes.OrangeRed;
            else status.ClearValue(TextBlock.ForegroundProperty);
        }
    }
}
