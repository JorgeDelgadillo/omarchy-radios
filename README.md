# Omarchy Radios (`jdelgadillo.radios`)

An [Omarchy](https://omarchy.org/) shell bar plugin (`omarchy-shell` / Quickshell) to inspect and toggle built-in (motherboard) and USB Wi-Fi and Bluetooth adapters directly from the top bar.

## Features

- Automatically detects all Wi-Fi (`wlan`) and Bluetooth (`bluetooth`) adapters via `sysfs` and `rfkill`, distinguishing **Motherboard** vs **USB** devices.
- Quick presets when both internal and USB adapters are present:
  - **USB only** (`Solo USB`)
  - **Motherboard** (`Placa madre`)
  - **All** (`Ambos`)
- Individual toggle switches for every Bluetooth and Wi-Fi adapter (no `sudo` required; uses `rfkill` directly).
- Native Omarchy theme, animations, keyboard navigation, and live i18n (`en`, `es`).

## Installation

Install directly with Omarchy's plugin CLI:

```bash
omarchy plugin add https://github.com/JorgeDelgadillo/omarchy-radios --enable
```

Place it on the bar next to Bluetooth and Network:

```bash
omarchy bar put jdelgadillo.radios --before omarchy.bluetooth
```

Or add it manually to `~/.config/omarchy/shell.json` under `bar.layout.right`:

```json
{
  "id": "jdelgadillo.radios"
}
```

## Requirements

- Omarchy (`omarchy-shell`)
- `python3`
- `rfkill` (with user access to `/dev/rfkill`, enabled by default via `systemd-logind`)

## License

MIT
