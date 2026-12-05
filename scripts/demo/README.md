# Demo GIF

`docs/assets/demo.gif` replays **real output** of the installer and hooks, captured in throwaway repos.
The "Claude" lines in it stand for what Claude does during a session; the hook and installer lines are verbatim.

Regenerate (needs git, python3 + Pillow, node + Playwright with Chromium):
```bash
W=$(mktemp -d)
scripts/demo/capture.sh "$W/run"
mkdir -p "$W/render" && cp scripts/demo/page.html scripts/demo/shoot.js "$W/render/" && cd "$W/render"
python3 "$OLDPWD/scripts/demo/events.py" "$W/run"
node shoot.js
python3 "$OLDPWD/scripts/demo/gif.py"
cp demo.gif "$OLDPWD/docs/assets/demo.gif"
```
