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

## Local Factory client

The optional macOS client reads a local Factory queue without starting workers, deciding tasks or changing the watcher. The regular GitHub app and release build remain standalone.

Build a private copy from a trusted Factory CLI that supports `task focus` and `task delivery`. Use a new output path.

```sh
scripts/build_factory_client.sh /absolute/path/to/codefactory "$PWD/Canary Factory.app"
open "Canary Factory.app"
```

To start in the menu bar only, append `--args --background`. Factory mode counts only decisions and silences GitHub notifications. Selecting GitHub restores its configured notifications while that tab is open.

Before launch, put a private JSON file at `~/.config/canary/factory.json`. Each source points at an existing store and its ordered manifest. No Canary login is needed. Linked owner reviews use the existing GitHub CLI session.

```json
{
  "sources": [{"store": "/path/to/tasks", "manifest": "/path/to/queue.json"}],
  "triage": "/path/to/tasks/github-triage.json",
  "receipts": ["/path/to/delivery.json"],
  "parked": "/path/to/held-ideas.json",
  "context": {
    "TASK_ID": {
      "revision": "FULL_COMMIT",
      "title": "Choose a layout",
      "question": "Which layout should we keep?",
      "pr": "https://github.com/owner/project/pull/1",
      "gallery": "/path/to/index.html",
      "sha256": "GALLERY_FILE_SHA256"
    }
  }
}
```

Only `sources` is required. The first occurrence of a task ID wins. High priority comes first, then normal and low, preserving source and manifest order within each level. The badge counts human input, unresolved evidence decisions and owner reviews. Linked owner reviews require a matching open PR head and clear checks. A source error shows partial coverage. Click refresh or wait two minutes for a new read.

Context applies only to the named revision. A local `resolved: true` entry hides that exact historical candidate without approving it. Use trusted local HTML and assets only. The client verifies the index digest at opening, not linked files. A parked ledger has an `items` array with `project`, `title`, `state` and `resume_condition`. Entries marked `blocked_by_human` there stay outside the badge. Verified delivery rows use trusted local `release_verified` receipts matched to the PR and task revision. Keep configuration, receipts and screenshots private.
