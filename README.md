<p align="center">
  <img src="Resources/AppIcon.svg" width="96" alt="Notchtambule icon">
</p>

<h1 align="center">Notchtambule</h1>

<p align="center">
  <strong>Your Mac's notch, turned into a clipboard hub and quick-action center.</strong>
</p>

<p align="center">
  <a href="https://github.com/theroich/notchtambule/releases/latest"><strong>⬇️ Download latest release</strong></a>
  ·
  <a href="doc/README.md">Technical documentation</a>
</p>

---

## What is Notchtambule

**Notchtambule** is a native macOS application that lives in the menu bar and uses the camera notch—or the top edge of the screen on Macs without a notch—as an interface to browse and reuse everything you copy.

Every time you copy text, a link, an image, or a file, Notchtambule saves it in a local history with search, filters, pinned items, and direct pasting. It also analyzes the content and offers **contextual actions**: download audio or video from a YouTube link, strip tracking parameters from a URL, format JSON, or convert a color to another format.

Everything happens on your Mac: no accounts, no cloud, and no telemetry. History and preferences are stored locally. The only exception is the **YouTube Audio & Video** module, which queries the video URL on YouTube's public oEmbed endpoint to fetch the title, channel, and thumbnail.

<p align="center">
  <img src="doc/images/notchtambule-clipboard.jpg" width="820" alt="Clipboard history open in the notch, with search, filters, pinned items, and quick actions">
  <br>
  <em>Clipboard history in the notch: search, filters, source apps, and module actions.</em>
</p>

## Features

### Clipboard

- **Universal history** for text, links, images, and files.
- **Instant search** and type filters: all, text, links, images, files, and pinned items.
- **Deduplication** of repeated copies via SHA-256 hashing.
- **Pinned items** that are never automatically removed.
- **Configurable limit** from 10 to 500 items.
- **Optional local persistence** across restarts.
- **Source application** and timestamp on every item.
- **Click to paste** into the previously focused application, or `⌥ + click` to copy only.
- **Privacy by default**: ignores content marked as confidential or transient by password managers and other apps.

### Notch

- Opens when **moving the cursor near** the notch.
- Dynamic tabs for **Clipboard** and module activity panels.
- Real-time counters for items and active tasks.
- Adapts to Macs with and without a notch, as well as multi-display setups.
- Contextual prompts auto-dismiss and pause while the cursor hovers over them.

### Built-in Modules

| Module | What it does |
|---|---|
| **YouTube Audio & Video** | Detects YouTube links and downloads **audio** (**MP3**, **WAV**) or **video** (**MP4 720p**, **MP4 1080p**) using `yt-dlp` and `ffmpeg`. Displays title, channel, and thumbnail, manages a download queue, and automatically retries 403 errors. |
| **URL Cleaner** | Removes tracking parameters (`utm_*`, `fbclid`, `gclid`, `igshid`, `si`, etc.) while keeping the rest of the URL intact. |
| **JSON Formatter** | Formats (`Prettify`) or compacts (`Minify`) valid JSON documents. |
| **Color Converter** | Converts `#RGB`, `#RRGGBB`, `#RRGGBBAA`, and `rgb(r, g, b)` colors to HEX, RGB, or SwiftUI `Color`. |
| **OCR Text** | Extracts selectable, copyable text from clipboard images locally using Apple Vision, without sending anything over the network. |
| **File Actions** | Detects files copied from Finder and lets you reveal them in Finder, copy their POSIX paths (one per line), open them with their default app (with an optional confirmation prompt when opening many files), or open their folder in the terminal app configured in Settings. Deleted or moved files are skipped with a warning without interrupting the rest. |
| **Developer Toolkit** | Decodes JWTs (header and payload without signature verification), Base64 / Base64URL text, and percent-encoded (`%XX`) URLs or strings. |

> **Note on Developer Toolkit:** All analysis runs locally. JWT decoding is structural only (it does not verify cryptographic signatures or replace a validation library); Base64 supports both standard (`+`, `/`) and Base64URL (`-`, `_`) alphabets with optional padding; and URL decoding applies standard percent-encoding without converting `+` into a space.

#### YouTube Audio & Video Formats

| Format | Type | Extension | Notes |
|---|---|---|---|
| **MP3** | Audio | `.mp3` | Highest-quality audio extraction (`%(title)s.mp3`). |
| **WAV** | Audio | `.wav` | Uncompressed audio (`%(title)s.wav`). |
| **MP4 720p** | Video | `.mp4` | H.264/AAC up to 720p for QuickTime and Finder compatibility (`%(title)s [720p].mp4`). |
| **MP4 1080p** | Video | `.mp4` | H.264/AAC up to 1080p (`%(title)s [1080p].mp4`). |

> **Note on video downloads:** MP4 downloads require `ffmpeg` to merge video and audio streams and can take up significantly more disk space than audio. The module's internal identifier (`com.notchclip.plugin.youtube-audio`) remains unchanged to preserve your existing preferences.

<p align="center">
  <img src="doc/images/notchtambule-downloads.jpg" width="820" alt="Notch Downloads tab showing the queue of completed YouTube downloads">
  <br>
  <em>YouTube Audio & Video download queue, showing format, status, and access to the final file.</em>
</p>

### More

- **Menu bar menu** with recent items and shortcuts to main actions.
- **Modular settings** (`⌘,`) to enable or disable each module, choose its trigger behavior, and configure its preferences.
- **English and Spanish**, with an in-app language picker.
- **Module architecture** designed to add new capabilities without touching the core.
- **Swift 6**, SwiftUI, and AppKit, with strict concurrency checking.

## Installation

### Download a published release

1. Open **[the latest release](https://github.com/theroich/notchtambule/releases/latest)**.
2. Download the `.dmg` (or `.zip`) and drag **Notchtambule.app** into `/Applications`.
3. Open the app. Since builds are ad-hoc signed and not notarized, macOS may block it on first launch:
   - **Right-click → Open**, or
   - remove the quarantine attribute from Terminal:

   ```bash
   xattr -dr com.apple.quarantine "/Applications/Notchtambule.app"
   ```

4. If you want to use the **YouTube Audio & Video** module, install its dependencies:

   ```bash
   brew install yt-dlp ffmpeg
   ```

5. For **auto-paste on click**, grant **Accessibility** permission when the app prompts for it, or via **System Settings → Privacy & Security → Accessibility**.

> Releases include the `.dmg`, the `.zip`, and a `SHA256SUMS.txt` file to verify downloads.

### Requirements

| Component | Version / notes |
|---|---|
| macOS | 14 Sonoma or later |
| `yt-dlp` + `ffmpeg` | Optional. Required for the YouTube Audio & Video module (including MP4 video merging). |
| Accessibility | Optional. Required for auto-pasting with `⌘V`. |

## Quick Start

1. **Copy something** with `⌘C` in any app.
2. **Press `⌃⌘V`** (`Control + Command + V`) from any app—or **hover near the notch**—to open the clipboard panel.
3. **Navigate with `↑` / `↓`** and press **`Enter`** (or **click an item**) to paste it into your previously active app; hold `⌥` (`⌥ + Enter` or `⌥ + click`) to copy without pasting, or press **`Esc`** to close without pasting.
4. Use the **action buttons** on each row to run actions from the module that recognizes that content.
5. Open **Settings** with `⌘,` to change the history limit, privacy options, language, trigger mode for each module, and downloads folder.

You can also open the panel from the **menu bar icon** if hover is unavailable. (The global `⌃⌘V` shortcut is fixed for now; shortcut customization is outside the scope of this release.)

## Build from Source

Requirements: **Xcode 16 or later** (Command Line Tools alone are not sufficient, because DynamicNotchKit uses SwiftUI's `@Entry` macro) and Swift 6.

```bash
git clone https://github.com/theroich/notchtambule.git
cd notchtambule

./Scripts/build-app.sh
open build/Notchtambule.app
```

To run the tests:

```bash
swift test
```

The full development workflow, project structure, architecture, and guide for creating new modules are in [`doc/`](doc/README.md).

## Releases

Versions are published as `vX.Y.Z` tags from GitHub Actions, with `.dmg`, `.zip`, and checksum artifacts:

- **[Latest release](https://github.com/theroich/notchtambule/releases/latest)**
- **[All releases](https://github.com/theroich/notchtambule/releases)**

The publishing and versioning process is documented in [`doc/development.md`](doc/development.md#versioning-and-releases).

## Technical Documentation

| Document | Contents |
|---|---|
| [`doc/README.md`](doc/README.md) | Index and entry point |
| [`doc/structure.md`](doc/structure.md) | Folder structure and responsibilities |
| [`doc/architecture.md`](doc/architecture.md) | Flows, state, services, and design decisions |
| [`doc/creating-extensions.md`](doc/creating-extensions.md) | Step-by-step guide to creating new modules |
| [`doc/plugin-api.md`](doc/plugin-api.md) | Protocol and model reference |
| [`doc/development.md`](doc/development.md) | Building, testing, localization, and releases |
