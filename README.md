<div align="center">
<h1>🐤 Canary</h1>

<img src="assets/icon.png" width="128" height="128" alt="Canary Icon">

<p>Monitor GitHub CI and PR status from the macOS menu bar</p>
</div>

---

<p align="center">
  <img src="assets/screenshot.png" width="400" alt="Canary screenshot showing menu bar popover with repo statuses">
</p>

Watch your repos like a canary in a coal mine. CI failures, open PRs, and review requests — all in one place.

## Install

**Homebrew** (recommended):
```bash
brew install --cask maferland/tap/canary
```

**Manual**: Download DMG from [Releases](https://github.com/maferland/canary/releases), open it, drag `Canary.app` to Applications.

**Build from source**:
```bash
git clone https://github.com/maferland/canary.git
cd canary
make install
```

## Features

- **Default branch CI** — live status of main/master workflow runs
- **My PRs** — track your open pull requests and their CI results
- **Review requests** — PRs waiting for your review
- **Branch runs** — CI status on branches you pushed
- **Desktop notifications** — configurable per-repo for failures and review requests
- **Auth** — GitHub OAuth device flow or Personal Access Token (for org repos)
- **Smart polling** — ETag-based conditional requests, configurable interval

## Usage

Run `Canary`. A bird icon appears in your menu bar.

- **Click** — Popover with repo statuses, sorted by issue count
- **Click repo** — Drill-down with CI runs, PRs, and review requests
- **Click any item** — Opens in GitHub
- **Escape** — Close popover
- **Settings** — Poll interval, per-repo toggles, notifications, launch at login

## Requirements

- macOS 14 (Sonoma) or later

## License

MIT — see [LICENSE](LICENSE)
