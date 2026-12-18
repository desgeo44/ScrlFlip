<p align="center"><img src="docs/icon.png" width="160" alt="ScrlFlip icon"></p>

<h1 align="center">ScrlFlip</h1>

<p align="center">The flip side of natural scrolling.</p>

---

On a trackpad you want natural scrolling, where content follows your fingers. With a mouse wheel most people want it off. macOS has a single setting for both, buried in System Settings. ScrlFlip puts it one click away in the menu bar.

<p align="center">
  <img src="docs/menu-light.png" width="380" alt="The ScrlFlip menu in light mode">
  <img src="docs/menu-dark.png" width="380" alt="The ScrlFlip menu in dark mode">
</p>

- **Trackpad** turns natural scrolling on. **Mouse** turns it off.
- The change applies immediately, with no logging out, and System Settings shows the same value.
- **⌃⌥⌘S** switches between the two from any app, with a sound. The menu shows the shortcut under Scroll for. With VoiceOver on, see [Accessibility](#accessibility).
- **Flip automatically** picks Mouse when a mouse is connected and Trackpad when it's removed, with a sound. It's off until you turn it on in the menu, needs no permissions, and you can still switch by hand in between.
- **Both at once** keeps natural scrolling on for the trackpad and reverses a mouse's scroll wheel, so each scrolls its own way at the same time. While it's on, Scroll for and Flip automatically are dimmed and the shortcut does nothing. It's off until you turn it on, and it's the only setting that needs a permission: Accessibility access, which it asks for the first time, because ScrlFlip reverses the wheel's scrolling itself. It doesn't reverse a Magic Mouse, which scrolls like a trackpad.
- The menu bar icon shows the current mode: a hand on a trackpad, or a mouse. It also follows changes you make in System Settings.
- Starts at login. You can turn that off in the menu.
- A light and a dark app icon. Choose one in About ScrlFlip, or let it follow your Mac's appearance.
- Light and dark mode, with tactile sounds and trackpad haptics. The sounds respect your "Play user interface sound effects" setting, and the animations respect Reduce Motion.
- Keyboard support: arrow keys, Return, Escape and ⌘Q work while the menu is open.
- Works with VoiceOver. See [Accessibility](#accessibility).

## Accessibility

ScrlFlip is built to work with VoiceOver, the keyboard and your Mac's accessibility settings.

**VoiceOver in the menu**
- Each row says its setting after its name: "Scroll for, Mouse", "Launch at login, On", "Flip automatically, Off".
- A change is announced as soon as you make it, without moving away from the row.
- Launch at login, Flip automatically and Both at once are read as toggles (macOS 14 and later; buttons on macOS 13).
- The menu bar icon says the current mode, for example "Mouse scrolling".
- In About ScrlFlip, the icon choice reads as "App icon, Automatic, pop up button". Press VO-Space to open it.

**Keyboard**
- In the menu, ↑ and ↓ move between rows, ← and → switch between Trackpad and Mouse on the Scroll for row, Return or Space turns a toggle on or off, and Escape closes the menu.
- With VoiceOver on, press **VO-Tab** before **⌃⌥⌘S**. ⌃⌥ are VoiceOver's own keys, so VoiceOver catches the shortcut otherwise. VO-Tab passes the next key press on to the app.

**Switches outside the menu**

With VoiceOver on, ScrlFlip says when it switches from the shortcut or Flip automatically, for example "Mouse connected. Scrolling for Mouse". For the best result:
1. Open VoiceOver Utility (**VO-F8**) and turn on **"Allow VoiceOver to be controlled with AppleScript"** under General.
2. The first time ScrlFlip announces something, macOS asks whether it may control VoiceOver. Click **OK**.

VoiceOver then says it in your VoiceOver voice, after anything it's already saying. If you skip this, the announcements still work, but in the Mac's speech voice: quieter, as VoiceOver turns other sounds down while it speaks, and possibly at the same time as VoiceOver.

**Motion and sound**
- The animations respect Reduce Motion.
- The sounds respect "Play user interface sound effects" in Sound settings.

## Install

**Download:** get `ScrlFlip.dmg` from the [latest release](https://github.com/desgeo44/ScrlFlip/releases/latest), open it and drag ScrlFlip onto Applications. It runs on Apple silicon and Intel Macs with macOS 13 or later.

ScrlFlip isn't notarized by Apple, so the first time you open it macOS says it can't check it:
1. Click **Done**.
2. Open **System Settings → Privacy & Security**, scroll down to Security and click **Open Anyway** next to ScrlFlip.
3. Confirm with your password or Touch ID.

You only do this once.

**Build from source:** you need macOS 13 or later and the Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/desgeo44/ScrlFlip.git
cd ScrlFlip
./build.sh
```

`./build.sh --dmg` makes the release disk image instead, `.build/ScrlFlip.dmg`, built for Apple silicon and Intel, without installing anything.

`build.sh` does the following:
- compiles the app
- installs it to `/Applications/ScrlFlip.app`, replacing any copy already there
- opens it

**Signing:** the first build creates a self-signed certificate on your Mac, in `.signing/`, which is not checked in. Every build is signed with the same identity, so macOS keeps treating it as the same app and its login item keeps working across rebuilds.

**Uninstall:**
1. Quit ScrlFlip from its menu.
2. Delete `/Applications/ScrlFlip.app`.

## How it works

macOS stores natural scrolling as `com.apple.swipescrolldirection`. Writing that preference directly only takes effect after you log out. ScrlFlip instead calls the same function System Settings uses, `setSwipeScrollDirection`, from the private `PreferencePanesSupport` framework. That function applies the change live and saves it.

Because the framework is private:
- ScrlFlip can't be distributed through the Mac App Store.
- A future macOS could remove the function. If that happens, the menu says so and greys out the switch rather than failing silently.

The shortcut is a system hot key, so ScrlFlip never sees your other key presses. Automatic switching only looks at which devices are connected, not at what they do, so it doesn't need Input Monitoring either. A device counts as a mouse if it says it's one and isn't built in or a trackpad. Some wireless receivers say they're a mouse even when only a keyboard is paired to them, and ScrlFlip will see those as a mouse.

Like the System Settings switch, the setting covers the trackpad and the mouse together. macOS has no separate setting for each.

## Project layout

| Path | What it is |
|---|---|
| `Sources/ScrlFlip/main.swift` | The app: menu bar item, menu contents, launch at login |
| `Sources/ScrlFlip/ScrollDirection.swift` | Reading and setting natural scrolling |
| `Sources/ScrlFlip/HotKey.swift` | The ⌃⌥⌘S shortcut |
| `Sources/ScrlFlip/Announcer.swift` | Saying switches made outside the menu to VoiceOver users |
| `Sources/ScrlFlip/MouseWatcher.swift` | Noticing a mouse being connected or removed, for automatic switching |
| `Sources/ScrlFlip/TactileMenu.swift` | The custom menu: panel, rows, switch, segmented control |
| `Sources/ScrlFlip/Feel.swift` | Haptics, and the menu sounds, synthesised at runtime |
| `Sources/ScrlFlip/About.swift` | The About window, and switching between the light and dark app icon |
| `Icon/make-icon.swift` | Draws the app icons in code and writes `Icon/AppIcon.icns` and `Icon/AppIcon-Dark.icns` |
| `build.sh` | Build, sign, install |

To redraw the icons, delete the `.icns` files in `Icon/` and run `./build.sh`, or run `swift Icon/make-icon.swift` for the light icon and `APPEARANCE=dark swift Icon/make-icon.swift` for the dark one.

## Credits

The menu's look, motion and sounds follow the [Tactile design](https://4hands.dev/tactile-design) system. The colours are based on the Radix sand scale.

## License

[MIT](LICENSE)
