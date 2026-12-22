# Source and reuse

The kit is released under the MIT License, Copyright (c) 2026 The Tideframe authors. See LICENSE for the full text. Apart from the third-party snippets credited below, all material shipped in this kit was authored for this project.

| Included file | Origin and contents |
|---|---|
| SKILL.md | Original skill instructions and review workflow. |
| README.md | Original installation and troubleshooting instructions. |
| FIRST_PROMPT.md | Original starter prompt. |
| MY_STYLE.md | Original blank preference form. |
| ASSETS.md | Original inventory and permission statement. |
| LICENSE | MIT License text for the kit. |
| guides/STUDY.md | Original measurement method and pooled numerical observations only. |
| guides/DIRECTION.md | Original directing guide and lighthouse exercise storyboard. |
| guides/BUILD.md | Original build, timing and inspection guide. |
| scripts/episode.mjs | New five-second performance, caption text, camera controls, melodic notes and effect timing. |
| scripts/stage.mjs | Original reusable geometry and shading adapted from our own lighthouse project. Includes keeper, clothing, faces, turtles, beach, water, sky, lamp, tower, boat, pier, houses, contact shadows, lighting, procedural textures, reflection pass, camera and captions. |
| scripts/sound.mjs | Original oscillator score, synthesized click, chirp, footfall, wave noise and echo. |
| scripts/make.mjs | Original local capture, checks, mixing, versioning and encoding driver. |
| scripts/study.mjs | Original frame, audio, study and review utilities. |

There are no bundled images, videos, recordings, samples, fonts, third-party libraries or reference extracts. Captions request a generic local sans-serif face. No font file is copied. The installed browser, runtime, renderer library and media tools are separate dependencies under their own terms. Personal scripts, voice recordings and later additions require their own permissions. Share only the listed clean source files, with the preference form blank.

## Third-party snippets

- scripts/stage.mjs, the `hash` function in the water shader of `ocean`: the one-line hash from "Hash without Sine" by Dave Hoskins, used under the MIT License. Its licence requires this notice:

```
Copyright (c) 2014 David Hoskins.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

- scripts/stage.mjs and scripts/sound.mjs also use well-known public formulas, written from their common published form: the 0x45d9f3b integer hash (`field`), the fitted ACES filmic curve (`film`), the classic fract(sin(dot())) hash (`hash` in the sky shader), the interleaved gradient noise dither (`hash` in the screen shader) and the linear congruential generator with the constants 1664525 and 1013904223 (`rand`, and the noise in sound.mjs).
