using Playnite.SDK;
using Playnite.SDK.Events;
using Playnite.SDK.Plugins;
using System;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;

namespace FavoriteHotkey
{
    /// <summary>
    /// Adds/removes the selected game(s) to Favorites with a user-configurable hotkey
    /// (Add-ons > Extensions > Favorite Hotkey). Default: Shift+F.
    /// Also registers playnite://favtoggle[/on|/off] for use from other tools.
    /// </summary>
    public class FavoriteHotkeyPlugin : GenericPlugin
    {
        private static readonly ILogger logger = LogManager.GetLogger();
        private static bool hooked;

        private readonly FavoriteHotkeySettingsViewModel settingsVM;

        public override Guid Id { get; } = new Guid("b4f3a1d2-6c7e-4e0a-9d51-2f8c3a7e1b90");

        public FavoriteHotkeyPlugin(IPlayniteAPI api) : base(api)
        {
            settingsVM = new FavoriteHotkeySettingsViewModel(this);
            Properties = new GenericPluginProperties { HasSettings = true };
        }

        public override ISettings GetSettings(bool firstRunSettings)
        {
            return settingsVM;
        }

        public override UserControl GetSettingsView(bool firstRunSettings)
        {
            return new FavoriteHotkeySettingsView(settingsVM);
        }

        public override void OnApplicationStarted(OnApplicationStartedEventArgs args)
        {
            PlayniteApi.UriHandler.RegisterSource("favtoggle", HandleUri);

            if (PlayniteApi.ApplicationInfo.Mode != ApplicationMode.Desktop)
            {
                return;
            }

            PlayniteApi.MainView.UIDispatcher.Invoke(new Action(() =>
            {
                if (!hooked)
                {
                    // Listen for keys on every window, but only act on the main window (see handler).
                    EventManager.RegisterClassHandler(typeof(Window), UIElement.PreviewKeyDownEvent,
                        new KeyEventHandler(OnWindowPreviewKeyDown));
                    hooked = true;
                }
            }));

            logger.Info("FavoriteHotkey loaded. Hotkey: " +
                        settingsVM.Settings.HotkeyModifiers + " + " + settingsVM.Settings.HotkeyKey);
        }

        private void OnWindowPreviewKeyDown(object sender, KeyEventArgs e)
        {
            try
            {
                if (e.Handled) return;
                if (!ReferenceEquals(sender, Application.Current == null ? null : Application.Current.MainWindow)) return;

                Key wanted;
                ModifierKeys wantedMods;
                if (!HotkeyRules.TryParse(settingsVM.Settings, out wanted, out wantedMods)) return;

                if (HotkeyRules.NormalizeKey(e) != wanted) return;
                if (Keyboard.Modifiers != wantedMods) return;

                // A hotkey without Ctrl/Alt must not steal normal typing (e.g. Shift+F in the search box).
                bool typingLike = (wantedMods & (ModifierKeys.Control | ModifierKeys.Alt | ModifierKeys.Windows)) == 0;
                if (typingLike && IsTextInputFocused()) return;

                e.Handled = true;
                if (!e.IsRepeat)
                {
                    Toggle(string.Empty);
                }
            }
            catch (Exception ex)
            {
                logger.Error(ex, "FavoriteHotkey hotkey handler failed.");
            }
        }

        private static bool IsTextInputFocused()
        {
            IInputElement focused = Keyboard.FocusedElement;
            if (focused is TextBoxBase || focused is PasswordBox) return true;
            var combo = focused as ComboBox;
            return combo != null && combo.IsEditable;
        }

        private void HandleUri(PlayniteUriEventArgs args)
        {
            string mode = (args.Arguments != null && args.Arguments.Length > 0)
                ? args.Arguments[0].ToLowerInvariant()
                : string.Empty;

            try
            {
                PlayniteApi.MainView.UIDispatcher.Invoke(new Action(() => Toggle(mode)));
            }
            catch (Exception ex)
            {
                logger.Error(ex, "FavoriteHotkey URI handler failed.");
            }
        }

        // Must run on the UI thread (selected games live in the UI).
        private void Toggle(string mode)
        {
            var games = PlayniteApi.MainView.SelectedGames == null
                ? null
                : PlayniteApi.MainView.SelectedGames.ToList();
            if (games == null || games.Count == 0)
            {
                return;
            }

            bool makeFavorite;
            if (mode == "on") makeFavorite = true;
            else if (mode == "off") makeFavorite = false;
            else makeFavorite = !games.All(g => g.Favorite); // all already favorite -> remove, else add

            foreach (var game in games)
            {
                if (game.Favorite != makeFavorite)
                {
                    game.Favorite = makeFavorite;
                    PlayniteApi.Database.Games.Update(game);
                }
            }

            logger.Info("FavoriteHotkey: " + games.Count + " game(s) set to favorite=" + makeFavorite);
        }
    }
}
