# DebateUtils

A Mac app for flowing debate rounds, with your evidence one keystroke away.

DebateUtils puts the flow, the timers, and a searchable library of your blocks in one window. It is built for Public Forum, Lincoln-Douglas, and Policy, and works entirely offline.

> **Status: design stage.** There is no app to download yet. The approved design is in [docs/design/flow-and-blocks.md](docs/design/flow-and-blocks.md).

## Why

Most debaters flow in one window, time in another, and dig through folders of Word files for the right answer while prep runs down. DebateUtils connects the three: select an argument on the flow, and the blocks that answer it appear beside it.

## Planned for the first version

- **Flow:** keyboard-driven columns for each event, with every answer lined up against the argument it answers.
- **Block lookup:** instant search across a folder of Word documents, using the headings already in your files.
- **Timers:** the full speech order for each event, plus separate prep clocks for both teams.
- **Unanswered arguments:** marked as soon as the speech that should have answered them ends.
- **Offline and private:** rounds save automatically, and your evidence never leaves your Mac.

## Supported events

| Event | Speech order (minutes) | Prep per team |
|---|---|---|
| Public Forum | 4-4-3-4-4-3-3-3-3-2-2 | 3 |
| Lincoln-Douglas | 6-3-7-3-4-6-3 | 4 |
| Policy | 8-3-8-3-8-3-8-3-5-5-5-5 | 8 |

These are defaults, including crossfire and cross-examination. Leagues differ, so every time can be edited.

## Roadmap

1. Evidence library and block lookup
2. Flow editor
3. Timers and unanswered-argument marks
4. Speech documents for Policy
5. Card checker, which compares a cut card with its source
6. Congress tools, including precedence and recency tracking

Steps 1 to 3 make up the first version.

## Feedback

Suggestions from debaters, coaches, and judges are welcome in [Issues](https://github.com/ynjg76/DebateUtils/issues).
