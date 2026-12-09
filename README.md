# Frostbite

A winter rice for Windows 11: a frosted YASB status bar, GlazeWM tiling, a frozen glass dock, and a set of snowy terminal widgets built in PowerShell.

Made for the Winter Rice Contest 2026 by Unknown Tech × SleepyCatHey ([unknowncat.cloud](https://unknowncat.cloud)).

![Desktop](screenshots/desktop.png)

### Full layout

![Full layout](screenshots/layout.png)

### Bar

![Bar](screenshots/bar.png)

### Dock and widgets

<p align="center"><img src="screenshots/dock.png" alt="Dock" width="460"></p>

| | |
|---|---|
| ![Terminal](screenshots/terminal.png) | ![Music overlay](screenshots/music.png) |
| ![Clock](screenshots/clock.png) | ![Snake](screenshots/snake.png) |

## Features

- **Status bar (YASB)**: night-blue frosted glass, glacier and aurora accents, JetBrains Mono everywhere
  - pine-tree home menu, GlazeWM workspaces with a snowflake on the focused one
  - clock with a frosted calendar, weather with a falling-snow forecast card
  - music pill with the album cover filling it, CPU and memory turning from aurora green to holly red under load
  - wallpaper picker, power menu with snow resting on its top edge and a "Bear mode" sleep button
- **Dock (Windhawk)**: the Surface taskbar theme recoloured in Frostbite colours, with round tiles, a frost rim and gradient hover glows. It comes in three versions: frost, dark and Christmas
- **Terminal**: frosted Windows Terminal with its own colour scheme, and winfetch with a pixel-art snowflake and a winter countdown
- **Widgets**:
  - **Frost Clock**: big ice-blue digits with snow settling on them
  - **Frost Music**: now-playing overlay with the real album cover, pill buttons and a progress bar
  - **Frost Snake**: snake in a snowstorm, eating snowballs and holly berries
  - **Frost Cava**: music visualizer in an ice-to-snow gradient
- **Glide**: Alt+Shift+Arrows ease floating windows smoothly across the screen

## Requirements

| What | Why | Get it |
|---|---|---|
| Windows 11 | the dock and Start menu styling are Windows 11 only | |
| JetBrainsMono Nerd Font | all text and icons | [nerdfonts.com](https://www.nerdfonts.com/font-downloads) |
| YASB | the status bar | [github.com/amnweb/yasb](https://github.com/amnweb/yasb) |
| GlazeWM | tiling and shortcuts | [github.com/glzr-io/glazewm](https://github.com/glzr-io/glazewm) |
| Windows Terminal 1.22 or newer | widgets and the album-cover image (Sixel) | Microsoft Store |
| Windhawk | dock, Start menu and notification styling | [windhawk.net](https://windhawk.net) |
| winfetch | system info with the snowflake | `Install-Script winfetch` |
| cava | music visualizer (optional) | `winget install --id karlstav.cava --exact` |
| PowerToys | Alt+drag to move windows without title bars (optional) | [github.com/microsoft/PowerToys](https://github.com/microsoft/PowerToys) |
| A WeatherAPI key | weather widget (free) | [weatherapi.com](https://www.weatherapi.com) |

## Installation

### 1. Font

Download **JetBrainsMono** from Nerd Fonts and install all of its variants. The bar uses `JetBrainsMono NFP`; the terminals use `JetBrainsMono NFM`.

### 2. YASB

1. Copy everything in `yasb/` to `C:\Users\<you>\.config\yasb\`.
2. Open `config.yaml` and replace the placeholders:

| Placeholder | Replace with |
|---|---|
| `YOUR_WEATHERAPI_KEY` | your free key from weatherapi.com |
| `YOUR_CITY` | your city, for example `Berlin` |
| `YOUR_USERNAME` | your Windows user folder name, in the wallpaper path |
| `country_code: "US"` | your country, for calendar holidays |

3. Copy the 12 wallpapers from `wallpapers/` (2560x1440) to the folder you set as the wallpaper path, then pick one with **Ctrl+Alt+W**.

### 3. GlazeWM

`glazewm/config.yaml` is a complete GlazeWM config. Back up your own `C:\Users\<you>\.glzr\glazewm\config.yaml`, replace it with this one and reload with **Alt+Shift+I**.

The music overlay opens in the top right of a 2560x1440 screen. On another resolution, change `--x-pos` in the rule for `Frost Music`.

### 4. Terminal and widgets

Open PowerShell in the `terminal` folder and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

The installer:

- adds the Frostbite colour scheme and profiles to Windows Terminal without touching your own settings
- copies the widget scripts to `C:\Users\<you>\.config\frostbite\`
- installs the winfetch config and the cava config
- builds `frost-glide.exe` with the C# compiler that ships with Windows, and starts it
- adds a winfetch block to your PowerShell profile and switches off any fastfetch or neofetch line there
- offers to install winfetch and cava if they are missing
- backs up everything it replaces as `*.before-frost`

Then close every Windows Terminal window and open it again.

To make PowerShell always open in Windows Terminal, go to **Windows Terminal → Settings → Startup → Default terminal application** and choose **Windows Terminal**.

### 5. Windhawk

Install these mods from Windhawk's Explore page:

- **Windows 11 Taskbar Styler**
  1. Select the **Surface** theme.
  2. Open **Settings → Textual mode**.
  3. Replace everything with the contents of one of the files in `windhawk/`:
     - `taskbar-frost.yaml`: frosty gradient glows
     - `taskbar-dark.yaml`: calm ice-blue glows
     - `taskbar-christmas.yaml`: red, white and green glows
- **Taskbar height and icon size**: taskbar height `70`, icon size `24`, button width `47`
- **Windows 11 Start Menu Styler**: theme **FrostyGlass**
- **Windows 11 Notification Center Styler**: theme **FrostyGlass**

### 6. Windows settings

- **Settings → Personalization → Colors**: dark mode, custom accent colour `#7FB8E0`
- **Settings → Personalization → Start**: turn off *Show mobile device in Start*
- **PowerToys → Grab And Move**: on, if you want Alt+drag

## Shortcuts

| Keys | Action |
|---|---|
| Alt+Enter | PowerShell with the snowflake fetch |
| Alt+Shift+C | Frost Clock |
| Alt+Shift+M | Frost Music |
| Alt+Shift+G | Frost Snake |
| Alt+Shift+Arrows | glide a floating window, or move a tiled one |
| Alt+Shift+H/J/K/L | instant move |
| Alt+Shift+O | pause GlazeWM |
| Alt+Shift+I | reload GlazeWM |
| Ctrl+Alt+W | wallpaper picker |

**Inside the widgets:**

- **Clock and Music:** Esc or Q closes them.
- **Music:** Space plays or pauses, and Left/Right skip tracks. The pill buttons can be clicked too.
- **Snake:** arrows or WASD move, P pauses, R restarts and Esc quits.

## Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File .\terminal\uninstall.ps1
```

This removes everything the installer added, restores your previous configs and switches your old fetch line back on. To undo the rest, put back your GlazeWM and YASB backups, and turn the Windhawk mods off.

## Credits

- [YASB](https://github.com/amnweb/yasb) by amnweb
- [GlazeWM](https://github.com/glzr-io/glazewm) by glzr-io
- [Windhawk](https://windhawk.net) and its styling guides by Ramen Software
- **Surface** taskbar theme by [Jimmy](https://github.com/JimmyLlancaMelo), recoloured here with Frostbite colours
- **FrostyGlass** Start menu and notification centre themes from the [Windhawk styling guides](https://github.com/ramensoftware/windows-11-start-menu-styling-guide)
- [winfetch](https://github.com/lptstr/winfetch) by lptstr
- [cava](https://github.com/karlstav/cava) by karlstav
- [JetBrains Mono](https://www.jetbrains.com/lp/mono/) and [Nerd Fonts](https://www.nerdfonts.com)
- Wallpapers: AI-generated for Frostbite
- Built with help from Claude

## License

[MIT](LICENSE)
