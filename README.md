# Super MMS Bros

A small pixel-art platform fighter in the style of Smash Bros, made with Godot 4.7.

## Play

- **In the browser:** https://marcrulo.github.io/SuperMMSBros/
- **Download (Windows / Linux):** [latest release](https://github.com/Marcrulo/SuperMMSBros/releases/latest), unzip and run.

Keyboard: WASD move, Space jump, J attack, K special, L shield, Esc pause. Gamepads work too.

## Run from source

```bash
godot --path super-mms-bros            # needs Godot 4.7
```

The music, the Ink Yugo font and a few other assets aren't in the repo (their licenses), so a
source checkout runs without them.

## Make a release

Needs the Godot export templates (Editor → Manage Export Templates), `gh` logged in, and the
assets above on your machine. On a clean `main`:

```bash
tools/release/release.sh 0.2.0
```

This runs the tests, builds Linux, Windows and Web, publishes a GitHub Release with the zips, and
puts the web version on GitHub Pages.

Credits: see the bottom of the [web page](https://marcrulo.github.io/SuperMMSBros/).
