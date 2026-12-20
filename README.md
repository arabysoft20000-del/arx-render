# arx-render

Distributed Godot render tests for ARX animated shorts (EM Clips).
A 10-second café world test (720x1280, 30fps, 300 frames) is split into
20 frame-range chunks rendered in parallel on GitHub Actions runners,
then merged into one mp4.

- Push to `main` (or run the workflow manually) to render.
- Final mp4 is uploaded as a workflow artifact (`cafe-10s-final`).
- Contact sheet + timings are committed to the `render-results` branch.
- Environment textures/models: Poly Haven (CC0), downloaded in CI.
- Engine: Godot 4.5.1, Compatibility renderer under Xvfb (no GPU on runners).
