# SkiScape

A third-person alpine skiing game for Godot 4.4.1. Open project.godot in Godot and press F6 with Mountain.tscn open, or press F5 from the project editor.

Choose Larch Meadow (blue, 760 m), Col du Vent (red, 1,020 m), or North Couloir (black, 1,240 m). Finish between the orange posts to save your fastest time on that device.

Hold A/D or the left/right arrows to roll onto an edge. Release to flatten the skis. Hold W/up to tuck, S/down or Space to brake, and Esc to pause. Touch devices have on-screen controls.

The 120 Hz simulation projects gravity down the local terrain gradient. Edge angle changes the effective turn radius. A lateral grip limit lets the skis slip when speed demands more turning force than the snow can supply. Tucking reduces aerodynamic drag.

## Builds and releases

Pushes and pull requests build development artifacts in GitHub Actions. Push a stable version tag such as v0.1.0 to rebuild the tagged source, stamp its version and attach the game packages and SHA-256 checksums. Manual release runs default to a dry run. Each version gets a GitHub Release with a platform download table. Desktop packages are portable. Extract the web archive and serve its contents over HTTP.

Android release builds require SKISCAPE_ANDROID_KEYSTORE_BASE64 and SKISCAPE_ANDROID_KEYSTORE_PASSWORD secrets, with key alias skiscape. Use a permanent signing key and keep its backup private. When both secrets are absent, the release includes a clearly labelled debug-signed preview APK with a separate app ID. Partially configured signing fails the build. Development Android builds use debug signing.

## Updating the standalone Windows game

Versioned Windows builds check the latest stable SkiScape GitHub release at startup and every six hours. A newer EXE downloads beside the running game and is checked against the SHA-256 digest published by GitHub. Choose **Restart to update** in the menu to replace the executable and reopen the game. Keep the portable EXE in a folder your account can write to. Saved times stay in the Godot user-data folder.

Install the first updater-enabled version manually. Other platforms have a **View releases** menu button.
