# ScrlFlip icon in Icon Composer

Icon Composer (Xcode 26 or later, from developer.apple.com) turns these layers into a layered `.icon` file. macOS 26 then renders it as live Liquid Glass, with Default, Dark, Clear and Tinted looks.

## The files

| File | What it is |
|---|---|
| `hand.png` | The front layer: the hand, white on clear |
| `trackpad.png` | The back layer: the trackpad as a closed ring that runs on under the hand, so the hand casts its shadow onto it |

- Both files are 1024 × 1024. They fill Icon Composer's whole canvas: the canvas is the plate, and Icon Composer applies the rounded shape itself.
- The symbol is already sized and placed. It covers about two thirds of the plate and is nudged toward the bottom right so it looks centred, the same as `AppIcon.icns`.
- Import the files as they are; don't move or scale them.
- To redraw the layers, run `swift Icon/make-icon.swift layers`.
- They are PNGs because macOS doesn't expose SF Symbols as vector outlines to scripts. At 1024 they match the canvas one to one, so they stay sharp at every icon size.

## Setting it up

1. **New icon.** Open Icon Composer, choose File > New, and save the file as `AppIcon.icon` in the `Icon` folder.
2. **Background.** Select the icon at the top of the sidebar and set Fill to a linear gradient, top to bottom, using your palette's two colours from the table below.
3. **Back group.** Drag `trackpad.png` in first. It becomes its own group.
4. **Front group.** Drag `hand.png` in next, as a separate group above the trackpad.
   - The hand and trackpad must be in separate groups. Icon Composer gives each group its own glass and casts the shadow between groups, which is the depth we added by hand.
5. **Glass.** On each group:
   - Liquid Glass: on.
   - Shadow: Chromatic, so the shadow picks up the background colour like ours does.
   - Translucency: about 0.4–0.5 for the frosted look. Raise it for clearer glass.
   - Specular: on.
6. **Dark look.** Switch the preview to Dark.
   - Icon Composer darkens the background automatically, and the white layers stay legible, so the automatic result is probably fine.
   - If you want a deeper plate there, set a dark-appearance Fill, for example `#0a1450` → `#16309a`.
7. **Clear and Tinted looks.** These come for free from the white layers. Check them in the preview.

## Background colours

| Palette | Top | Bottom |
|---|---|---|
| Azure (current) | `#008df2` | `#1861e5` |
| Night Sky (SpotNotch) | `#0a1450` | `#5c9bf5` |
| Indigo | `#6f6cff` | `#3b2bc8` |
| Graphite | `#5d6168` | `#26272c` |

The plates in `Icon/make-icon.swift` use 4–5 colour stops. Icon Composer's gradient has two, so the table lists the end colours. Night Sky loses a little of its glow in the middle with only two stops.

## Using the `.icon` in the app

`build.sh` uses `swiftc` and has no asset catalog. To use the `.icon`, compile it with `actool`, which comes with Xcode 26; the Command Line Tools alone don't include it:

```bash
xcrun actool Icon/AppIcon.icon --compile "$APP/Contents/Resources" --app-icon AppIcon --platform macosx --minimum-deployment-target 13.0 --output-partial-info-plist /tmp/icon.plist
```

Then add `<key>CFBundleIconName</key><string>AppIcon</string>` to the Info.plist in `build.sh`.

- Keep `AppIcon.icns` alongside. Versions of macOS before 26 still use it.
- macOS 26 uses the `.icon`.
