# Clean My Omarchy

A bar icon that opens a dialog to clean the system, remove apps and switch to gaming mode. The interface text is in Indonesian.

![Preview](preview.png)

- **Junk**: old cache, trash, yay and pacman caches, system logs, orphan packages (unchecked by default).
- **Apps**: pacman/AUR and Flatpak apps by size; removal opens a terminal for confirmation.
- **Performance**: memory and disk usage, power profile, gaming mode (restored when turned off).

## Install

    omarchy plugin add https://github.com/rafaelnuansa/omarchy-clean-my-omarchy.git --enable

## Use

Click the broom in the bar. `Esc` or a click outside the dialog closes it.

To also list it in the Omarchy menu, add this to `~/.config/omarchy/extensions/omarchy-menu.jsonc`:

    "cleanmyomarchy": {"icon":"󰃢","label":"Clean My Omarchy","action":"omarchy-shell rafael.cleanmyomarchy open"},

## Permissions

Deletes files under your cache and trash directories. Uses `pkexec` (with its password prompt) for pacman cache, journal and orphan cleanup.

## Dependencies

Omarchy 4.6+, `pacman-contrib` (paccache), `power-profiles-daemon`, polkit. `flatpak` and `yay` are optional.

## Test

    ./test.sh

## Remove

Turn gaming mode off first, then:

    omarchy plugin remove rafael.cleanmyomarchy
