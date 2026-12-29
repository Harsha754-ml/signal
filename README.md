# SIGNAL — Rainmeter

[![Build SIGNAL](https://github.com/Harsha754-ml/signal/actions/workflows/build.yml/badge.svg)](https://github.com/Harsha754-ml/signal/actions/workflows/build.yml)

SIGNAL is a transparent, monochrome technology-discovery widget with eight public feeds and a local personal watchlist. It has no paid backend, subscriptions, API keys or telemetry.

## Install

[**Download SIGNAL v1.0.3 (.rmskin)**](dist/SIGNAL-1.0.3.rmskin) · [Manual installation ZIP](dist/SIGNAL-1.0.3.zip)

Rainmeter 5.0 on Windows 10/11 is recommended.

1. Open `dist/SIGNAL-1.0.3.rmskin` in Rainmeter Skin Installer. Review the package and choose **Install**. Existing unrelated skins are not part of this package.
2. If your installer does not accept the package, extract `dist/SIGNAL-1.0.3.zip` into the Rainmeter **Skins** directory. Keep the `SIGNAL` folder as a single root configuration. In Rainmeter Manager, click **Refresh all**, select **SIGNAL > SIGNAL.ini** and click **Load**.
3. Allow the first background sync to finish. If there is no network, SIGNAL shows an honest empty/offline state until data is available.

The skin uses Windows PowerShell and Rainmeter's RunCommand measure. It does not require API keys or a separate backend.

## Controls

- **Refresh feeds:** right-click a section heading or empty area and select Refresh feeds. A small refresh action appears when data is unavailable; each collector has a two-minute manual cooldown.
- **More categories:** expand the menu below GitHub repositories and Tech News. Select any of the seven additional feeds, or choose Hide additional feed.
- **GitHub repositories and Tech News:** always displayed together, with independent pagination.
- **Title / metadata:** open the original source in the default browser.
- **Right-click an item:** save or remove the item in your local watchlist. Up to 250 saved links. Enable Show save buttons in Settings if you prefer inline + / - controls.
- **< / >** or mouse wheel over titles: page through the relevant feed independently.
- Drag an unlinked feed heading to position the widget. Right-click the skin and select **Settings** to open the separately loadable `SIGNAL\Settings\Settings.ini` panel. Use its Layout, Appearance, Refresh and Sources pages, then Apply. Edit config opens the underlying preferences file for custom values and source URLs.

## Data sources and refresh intervals

| Category | Source | Normal refresh |
|---|---|---:|
| GitHub Trending | Public daily trending page; fallback to GitHub REST search for highly-starred new repos | 60 min |
| Trending Developers | Public daily trending developers page; fallback to owners from repository cache | 60 min |
| Tech News | Ars Technica, TechCrunch RSS | 20 min |
| AI & ML | Hugging Face blog and arXiv AI/ML RSS | 30 min |
| Software Releases | GitHub release Atom feeds for VS Code, CPython, Node.js, PowerShell, Ollama, PyTorch | 120 min |
| Hacker News | Official Firebase API, top stories | 30 min |
| DEV Articles | Public DEV/Forem articles API, weekly top | 45 min |
| Project Discovery | Official Hacker News Show HN feed | 60 min |
| Personal Watchlist | Local saved items only | Immediate |

The GitHub fallbacks are clearly labeled; they are approximations, not official trending rankings. Public endpoints are subject to availability, rate limits, format changes and terms of use. No credentials are required by the current collector. The user can edit RSS/Atom lists and refresh intervals in `@Resources/Config/Settings.ini`.

## Architecture

```text
Public endpoints (HTTPS)
        |
PowerShell collector (RunCommand, no elevation)
        |
Normalize + validate links + deduplicate
        |
Per-category JSON cache (atomic replacement)
        |
Lua controller (local cache, category, page, watchlist)
        |
Native Rainmeter string/image meters
```

The collector wakes every five minutes, checks each category's refresh deadline, and only fetches due categories. A failed source retains the previous successful cache and records a stale status. The collector has a mutex to prevent concurrent collection, bounded network timeouts, and a two-minute manual refresh throttle. Stale categories retry after at most 15 minutes. The UI reads local cache periodically rather than making direct HTTP requests. It never inserts remote HTML as executable content.

## Appearance

Default background opacity is **0**. The skin uses compact normal-weight white/gray typography, subtle black text shadows and faint section rules, with near-transparent clickable areas. Routine cached-feed status and save buttons are hidden by default. Full headlines are visible in tooltips. There is no opaque rectangular panel. Very light wallpapers can reduce readability; use darker wallpaper or adjust the colors and optional background alpha.

Edit `SIGNAL/@Resources/Config/Settings.ini` inside the installed skin to customize layout, widths, row counts, font sizes, colors, background alpha, refresh timing, and RSS/Atom sources. Refresh the skin to apply changes. `Layout=auto` chooses compact below an 800px work-area height or 1000px work-area width by default; set compact or expanded in Settings.ini to override it. The widget height adjusts to the displayed feeds and dropdown. The old Settings.inc and Sources.json are no longer used; migrate any custom settings from them manually when upgrading.

## Local files and privacy

`@Resources/Cache/` stores each feed separately, plus `watchlist.json` after you save your first item. Feed caches contain public titles, source links, details, timestamp and status. Saved links remain local. Back up `watchlist.json` before uninstalling or replacing your skin. The release archive deliberately excludes runtime cache and personal watchlist files.

## Development and checks

From this project folder:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Test-Collector.ps1
New-Item -ItemType Directory -Force .\tests\runtime\Scripts, .\tests\runtime\Cache
lua .\tests\Test-Controller.lua
lua .\tests\Test-Settings.lua
python .\build_package.py
```

## Automated builds

GitHub Actions builds the installer and manual ZIP on pushes to `main`, pull requests, and manual workflow runs. Open the [Build SIGNAL workflow](https://github.com/Harsha754-ml/signal/actions/workflows/build.yml), select a successful run, and download its `SIGNAL-<version>` artifact. It also includes `SHA256SUMS.txt` for package verification.

To publish a new version, set the same `Version=` in both `SIGNAL/SIGNAL.ini` and `SIGNAL/Settings/Settings.ini`, commit the changes, and push a matching version tag, for example:

```bash
git tag v1.0.3
git push origin v1.0.3
```

Use a new version tag for future releases. A matching tag automatically triggers a verified build and publishes the installer, ZIP, and checksums to GitHub Releases. Mismatched version tags fail the build. For a local clean build, run `python build_package.py --output build-output`.

The tests use small synthetic XML, HTML and JSON fixtures, and a mocked Rainmeter controller. They do not modify the installed Rainmeter skins. To run the collector manually for debugging, launch `Collect.ps1` with Windows PowerShell; it supports `-Force` and `-CacheDirectory`. Rainmeter launches it hidden using a per-process execution policy override rather than modifying machine or user policy.

## Verification limits

PowerShell collector fixture tests, Lua controller tests and settings panel tests pass. The developer's desktop screenshots confirm the current minimal layout, working GitHub and Tech News feeds, dropdown and settings pages. Other sources remain subject to network conditions and endpoint availability. The included package was generated programmatically and its archive checksum and structure were checked; the manual ZIP is also provided. No demo data is included.





## License

MIT — see [LICENSE](LICENSE). Linked articles and third-party services remain the property of their respective owners.

