# DebateUtils

A Mac app for flowing debate rounds, with your evidence one keystroke away.

DebateUtils puts the flow, the timers, and a searchable library of your blocks in one window. It is built for Public Forum, Lincoln-Douglas, and Policy, and works entirely offline.

![A Lincoln-Douglas round with block lookup open. The evidence shown is made up.](docs/images/flow.jpg)

> **Status: first version, ready to try.** It has not been used in a live round yet, so keep a paper flow as a backup. There is no download; you build it from source, which takes a few minutes.

## Why

Most debaters flow in one window, time in another, and dig through folders of Word files for the right answer while prep runs down. DebateUtils connects the three: select an argument on the flow, press Command-K, and the blocks that answer it appear beside it.

## Features

- **Flow:** keyboard-driven columns for each event, with every answer lined up against the argument it answers.
- **Block lookup:** instant search across folders of Word documents, using the headings already in your files.
- **Timers:** the full speech order for each event, plus separate prep clocks for both teams.
- **Unanswered arguments:** marked as soon as the speech that should have answered them ends.
- **Offline and private:** rounds save automatically, your evidence never leaves your Mac, and your files are never changed.

## Install

You need macOS 14 or later and Apple's free command line tools (`xcode-select --install`). Xcode is not required.

```bash
git clone https://github.com/ynjg76/DebateUtils.git
cd DebateUtils
scripts/build-app.sh
open build/DebateUtils.app
```

Then open Settings (Command-comma) and add the folders that hold your evidence. To keep the app, drag it from `build` to Applications.

Lookup reads `.docx` files. Word headings 1 to 3 are treated as sections, and heading 4 as a card's tag, which is how most debate files are already set up.

## Shortcuts

| Key | Action |
|---|---|
| Return | New argument below |
| Tab / Shift-Tab | Answer in the next column / go back |
| Arrow keys | Move between arguments |
| Command-K | Look up blocks for this argument |
| Return / Command-Return in lookup | Place the block on the flow / open the full card |
| Command-Return | Open the card linked to this argument |
| Command-D | Dismiss an unanswered mark |
| Backspace / Command-Delete | Remove an empty argument / delete an argument and its answers |
| Command-Z / Shift-Command-Z | Undo / redo |
| Command-T | Start or pause the speech |
| Shift-Command-T | Finish the speech early |
| Option-Command-T | Go back to the previous speech |
| Control-1 / Control-2 | Start or pause our prep / their prep |
| Command-1 to Command-9 | Switch sheets |
| Command-N / Shift-Command-N | New round / new sheet (LD and Policy) |

## Supported events

| Event | Speech order (minutes) | Prep per team |
|---|---|---|
| Public Forum | 4-4-3-4-4-3-3-3-3-2-2 | 3 |
| Lincoln-Douglas | 6-3-7-3-4-6-3 | 4 |
| Policy | 8-3-8-3-8-3-8-3-5-5-5-5 | 8 |

These include crossfire and cross-examination, and match the [NSDA High School Unified Manual](https://www.speechanddebate.org/high-school-unified-manual/) for 2026-2027. Leagues differ, so every time can be edited and saved.

## Roadmap

1. Speech documents for Policy
2. Card checker, which compares a cut card with its source
3. Congress tools, including precedence and recency tracking

## Development

Run the tests with `scripts/test.sh`, and build a faster debug copy with `scripts/build-app.sh debug`. The [design](docs/design/flow-and-blocks.md) explains how the app works and why.

## Feedback

Suggestions from debaters, coaches, and judges are welcome in [Issues](https://github.com/ynjg76/DebateUtils/issues).

## License

[MIT](LICENSE)
