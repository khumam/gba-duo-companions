# Contributing a companion pack

Thank you for making a pack for [GBADuo](https://github.com/khumam/gba-duo).

You do **not** need to add your pack's files to this repository. Host the pack in your own
GitHub repository and send one pull request that adds a single entry to
[`companions.json`](companions.json). The app and the [packs page](https://github.com/khumam/gba-duo-companions)
read that file, so your pack shows up in the catalog as soon as the pull request is merged.

Several packs for the same game are welcome. Each one keeps its own author.

## What you need

1. A pack that works. Follow the [README](README.md#make-a-pack) and the guides linked there, and
   test it on a device or in the simulator.
2. The pack as a zip.
   - Name it `<pack-id>-<version>.zip`.
   - Put `manifest.json` at the **root** of the zip (not inside a folder).
   - Leave out files the pack does not need at runtime: `art/`, `screenshoots/`, `NOTES.md`,
     `scenarios.yaml`, `preview-data.json`.

   ```sh
   cd my-pack && zip -rX ../my-game-companion-yourname-1.0.0.zip . -x '*.DS_Store' 'art/*' 'screenshoots/*' 'preview/*' NOTES.md scenarios.yaml preview-data.json
   ```
3. A public link to that zip on GitHub. Either of these works:
   - **A release asset** (recommended): publish a release in your repository and attach the zip.
     The link looks like `https://github.com/you/repo/releases/download/v1.0.0/my-game-companion-yourname-1.0.0.zip`.
   - **A file in your repository**: commit the zip and link it pinned to a **tag or commit**, like
     `https://github.com/you/repo/raw/v1.0.0/my-game-companion-yourname-1.0.0.zip`.
     Never link a branch such as `main`: when you replace the file, the `sha256` no longer matches
     and the app refuses to install the pack.

   The link must start with `https://github.com/` and end with `.zip`.
4. The SHA-256 of that zip, which the app checks before it installs the pack:

   ```sh
   shasum -a 256 my-game-companion-yourname-1.0.0.zip
   ```

## The id must be unique

The `id` in your pack's `manifest.json` is what the app uses to install and update the pack.
It is also the folder the pack is installed into. Two packs with the same id overwrite each other,
even when they come from different authors.

- Pick an id that is not already in `companions.json`.
- The `id` in `manifest.json` and the `id` in `companions.json` must be **identical**.
- Because many people may make a pack for the same game, add your name or a short tag to the id,
  for example `wario-land-4-companion-yourname`.
- Use lowercase letters, digits and single hyphens only.

## The pull request

Edit only `companions.json`. Add your entry at the end of the `companions` list, indented with tabs
like the others:

```json
{
	"id": "my-game-companion-yourname",
	"title": "My Game Companion",
	"description": "One or two sentences for the catalog card (200 characters at most).",
	"version": "1.0.0",
	"author": "your-github-username",
	"official": false,
	"repo": "your-github-username/my-game-companion",
	"tag": "v1.0.0",
	"url": "https://github.com/your-github-username/my-game-companion",
	"download": "https://github.com/your-github-username/my-game-companion/releases/download/v1.0.0/my-game-companion-yourname-1.0.0.zip",
	"sha256": "<64 hex characters from shasum>",
	"games": [
		{ "title": "My Game", "region": "US", "gameCode": "ABCE" }
	],
	"tags": ["community"],
	"canModifyGame": false,
	"overview": ""
}
```

| Field | Notes |
|---|---|
| `id` | Same as `manifest.json`. Unique in the catalog. |
| `title`, `description` | Shown on the card. Description: 200 characters at most. |
| `version` | Same as `manifest.json` and the zip name. |
| `author` | Your GitHub username. |
| `official` | Always `false` for community packs. |
| `repo`, `tag`, `url` | Your repository, the release tag (or the tag the zip is pinned to) and the page that describes the pack. |
| `download` | The `https://github.com/...zip` link from step 3. The app downloads the pack from here. |
| `sha256` | **Required** for community packs. |
| `games` | `gameCode` is the 4-letter code the app shows for the game (the region you mapped it for). Game Boy and Game Boy Color codes start with `DMG-` or `CGB-`. `region` is one of `US`, `EU`, `JP`, `AU`, `KR`, `CN`, `World`. |
| `tags` | Lowercase words, for example `community`, the genre, the game. |
| `canModifyGame` | `true` only if `main.lua` writes to the game's memory. |
| `minAppVersion` | The oldest app that can run the pack, if it uses newer features. |
| `overview` | Optional. Leave it `""`, or give a `raw.githubusercontent.com` link to a picture of the pack's pages. |
| `path` | Only if the pack is in a sub-folder of your repository. Leave it out when the pack is at the root. |

All fields are described in [`companions.schema.json`](companions.schema.json).

Before you open the pull request, check that:

- `companions.json` is still valid JSON (a missing comma is the usual mistake).
- The `download` link opens in a browser and downloads the zip.
- `shasum -a 256` of that download matches `sha256`.
- Your `id` appears once in the file.

## Releasing an update

Publish a new zip (a new release, or a new tag), then change `version`, `tag`, `download` and `sha256`
in your entry and open another pull request. Raise the version in `manifest.json` as well. The app
offers an update when the catalog version is higher than the installed one.

## Packs inside this repository

Packs that live in this repository (the folders next to this file) are maintained here. If you want
yours to be one of them, open an issue first. Their zips are attached to the
[releases](https://github.com/khumam/gba-duo-companions/releases) and follow the steps in the
README's "Releasing packs" section.

## Rules

- Do not include a game, a ROM, a save or a BIOS in your pack or in the pull request.
- Say where the artwork comes from. Graphics taken from a game belong to their owners; we remove
  them on request.
- Do not submit work that is not yours or that you do not have the right to share.
- A pack that writes to game memory should say so and set `canModifyGame` to `true`.

By sending a pull request you agree that the entry can be listed in this catalog and shown in the
GBADuo app. You keep ownership of your pack.
