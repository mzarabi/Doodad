<p align="center">
  <img src="docs/icon-4.png" width="128" height="128" alt="Doodad icon">
</p>

<h1 align="center">Doodad</h1>

<p align="center">
  <strong>The little things your Mac was missing.</strong><br>
  Handy tools that live in your menu bar.
</p>

<p align="center">For macOS 26 and later · Free and open source</p>

---

## What you get

### ⌨️ A hyper key

Turn a key you hardly use into a shortcut superpower. Hold **Caps Lock** and press **T**, and your Mac sees **⌃⌥⇧⌘T**, a shortcut no other app is likely to be using. Tap Caps Lock on its own and you get **Escape**.

Prefer another key? Pick any ⌘, ⌥, ⌃, ⇧ or fn instead.

### 🎨 A color picker

Press **⌃⌥⌘C**, point at anything on screen and click. The color is copied, ready to paste. Your last ten colors are saved in Settings.

### 📋 A clipboard history

Press **⌃⌥⌘V** to find something you copied earlier: text, links, images, colors or files. Pick it and it's pasted where you were typing (this needs Accessibility access; without it, the item is copied for you to paste).

| Press | To |
| --- | --- |
| **↩** | Paste the selected item |
| **⇧↩** | Paste it as plain text |
| **⌘↩** | Copy it again without pasting |
| **⌘O** | Open a link in your browser |
| **⌘P** or **⇥** | Show only one kind of item |
| **↑** **↓** or **⌃K** **⌃J** | Move up or down the list |
| **⌘K** | Show every action for the item |
| **⌘D** | Pin an item to the top, where it never expires |
| **⌃X** | Remove an item |

Turn on **Clean copied links** and the links you copy lose their tracking (`utm_*`, `fbclid`, `gclid` and the like) before you paste them. It's off by default.

For files, Doodad remembers where they are rather than making a copy, so one you've since moved or deleted can't be copied again.

Keep your history for a day, a week, a month, longer or forever. It starts at one week.

### ☕ Keep awake

Stop your Mac from dozing off during a download, a long task or a presentation. Pick a time from the menu bar, or press **⌃⌥⌘K**. The dial on the menu bar icon glows amber while it's on, and the glow drains away as your time runs out. It turns itself off if the battery runs low, and closing the lid still puts your Mac to sleep.

### 🪟 Window management

Put the window you're using where you want it, without reaching for the mouse.

| Press | To move it to |
| --- | --- |
| **⌃⌥←** **⌃⌥→** **⌃⌥↑** **⌃⌥↓** | The left, right, top or bottom half |
| **⌃⌥U** **⌃⌥I** **⌃⌥J** **⌃⌥K** | A quarter: top left, top right, bottom left, bottom right |
| **⌃⌥↩** | The whole screen, without going full screen |
| **⌃⌥⌘↩** | Almost the whole screen: 90% of it, in the middle |
| **⌃⌥F** | Full screen, and back again |
| **⌃⌥C** | The middle, at the same size |
| **⌃⌥⌘←** **⌃⌥⌘→** | The previous or next display |

Choose what pressing a half or quarter again does: nothing, cycle through other sizes (½, ⅔, ⅓ or ½, ⅓, ¼), or, for the left and right halves, carry the window on to the next display.

You can change or remove any of these in Settings. If one does nothing, another app may already be using it.

You can also move windows without aiming for the title bar. Turn on **Move and resize with modifiers**, then hold **⌘⇧** and move the pointer to move the window under it, or hold **⌥⇧** to resize it. You can choose other keys and resize from the closest corner.

### 🧽 Keyboard cleaning mode

Wipe your keyboard without typing nonsense. Choose **Clean Keyboard** from the menu bar, or press **⌃⌥⌘L**. The keys lock, the screen dims and a countdown starts. Click **Done** when you're finished, or wait and it unlocks by itself.

You can have it ignore clicks and scrolling too, in which case only the countdown unlocks it. The power button and some system gestures still work.

### 🖱️ Mouse scrolling

Turn the scroll wheel's direction around without touching your trackpad. Switch on **Reverse scroll wheel direction** under **Mouse** in Settings and your mouse scrolls the other way, while the trackpad keeps the direction you've set in System Settings.

Under **Distance** you can make every notch of the wheel move the same amount, by lines or by pixels, instead of macOS speeding it up when you spin fast.

Under **Scroll modifiers** you can also switch on three keys for the wheel: hold **⌥** to scroll precisely, **⌃** to scroll swiftly, or **⌘** to zoom the app in and out. They only act when that one key is held, so other shortcuts are untouched.

### 🫥 Hide apps from the keyboard and mouse indicator

macOS 27.3 lists every app that watches your keys in a small "Accessing keyboard and mouse" indicator. Pick the apps you trust under **Privacy Indicator** in Settings and they stop bringing the indicator up. It still counts them, and it comes back whenever an app you haven't picked uses the keyboard or mouse, so you'd notice one you didn't expect. To keep it quiet, add every app that shows in its list.

This only exists on macOS 27.3 and later, and it relies on a private macOS setting, so a system update may stop it working. macOS always leaves a small menu bar item behind.

## Your stuff stays yours

- **It never leaves your Mac.** Doodad doesn't connect to the internet.
- **It's encrypted.** Your saved history is locked with a key kept in your Mac's Keychain.
- **Passwords are left alone.** Nothing from Passwords or Keychain Access is saved, and you can add more apps to that list. Anything an app marks as a password is skipped too.
- **You're in charge.** The hyper key, clipboard history and window management stay off until you turn them on.

## Getting started

```sh
brew install --cask mzarabi/tap/doodad
open -a Doodad
```

Needs macOS 26+ and [Homebrew](https://brew.sh). Update with `brew upgrade --cask`. If you built Doodad from source before, delete `/Applications/Doodad.app` first.

Doodad is signed with a self-signed certificate and is **not notarized by Apple**, so Apple has not checked it for malware. Installing clears the macOS quarantine flag so it can open. Install it only if you trust the source.

Doodad appears in your menu bar. Open **Settings** to switch on what you want.

The hyper key, window management and cleaning mode need **Accessibility** permission, and Doodad will ask for it. If your copies aren't showing up in the history, allow Doodad under **System Settings › Privacy & Security › Paste from Other Apps**.

## Help, my key is stuck

Quitting Doodad puts your key back to normal. If it crashed and the key still acts strange, just open Doodad again or restart your Mac.

You can also paste this into Terminal. It resets every custom key mapping made this way, not only Doodad's:

```sh
hidutil property --set '{"UserKeyMapping":[]}'
```

## For tinkerers

```sh
make install # build from source into /Applications (needs Xcode 26 and XcodeGen)
make release # publish a GitHub release and update the Homebrew cask
make run     # build and open
make test    # run the tests
make lint    # check code style (brew install swiftlint)
```

The project file is created from `project.yml`, so make your changes there. To avoid granting permission again after every build, put `SIGN_IDENTITY = <your certificate name>` in a file called `Local.mk`.

## License

[MIT](LICENSE) © 2026 Marcus Zarabi
