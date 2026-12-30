# Flow and block lookup: design

**Status:** built, awaiting practice rounds
**Date:** 2026-12-29
**Covers:** the first version of DebateUtils

## Purpose

During a round, a debater has to flow, track time, and find evidence at once, usually in three separate places. This app joins them so that finding a block takes seconds and does not interrupt the flow.

**Goals**

- Go from an argument on the flow to the right card without touching the mouse.
- Cover Public Forum (PF), Lincoln-Douglas (LD), and Policy from setup to final speech.
- Work with existing Word files, with no re-tagging.
- Never lose a round, and never need a network connection.

**Not in the first version:** Congress, speech documents, live sharing with a partner, accounts, card cutting, and AI features.

**It has failed if** a debater falls behind while flowing, trusts a result that points to the wrong card, or loses work mid-round.

## Approaches considered

| Approach | Strength | Weakness |
|---|---|---|
| Offline web app | Runs on any laptop | Folder access varies by browser |
| Extend [debate-flow](https://github.com/Ashwagandhae/debate-flow) | Proven flow editor with timers | GPL-3.0 terms apply; lookup must fit an existing structure |
| **Mac app (chosen)** | Direct, lasting access to evidence folders | Mac only |

## The round window

```text
+------------------------------------------------------------------------------+
| PF | Pro, speaking 1st     1st Rebuttal  2:41     Prep  us 1:50   them 3:00  |
+------------------------------------------------------------------------------+
| [Their case]  [Our case]                         | BLOCKS  "decline war"     |
| 2nd Constr.     | 1st Rebuttal    | 2nd Rebuttal | > US economic decline     |
| C1 Econ         |                 |              |   makes global nuclear    |
|   decline = war | decline war_    |              |   war likely              |
| C2 Terrorism    | ! no answer     |              |   Economy -- War          |
+------------------------------------------------------------------------------+
```

The flow takes most of the window. The block panel opens beside it and can be hidden.

### Setup

The debater picks an event, a side, and, in PF, who speaks first. The app creates the sheets, columns, and timers. The side, speaking order, and times can be changed later in the round. The event cannot, because the sheets depend on it. A change of order is refused if it would drop a column that has arguments in it.

### Sheets and columns

| Event | Sheet | Columns |
|---|---|---|
| PF | First team's case | 1st Constructive, 2nd Rebuttal, 1st Summary, 2nd Summary, 1st Final Focus, 2nd Final Focus |
| PF | Second team's case | 2nd Constructive, 1st Rebuttal, 2nd Rebuttal, 1st Summary, 2nd Summary, 1st Final Focus, 2nd Final Focus |
| LD | Affirmative case | AC, NC, 1AR, NR, 2AR |
| LD | Negative case or off-case | NC, 1AR, NR, 2AR |
| Policy | Case | 1AC, 1NC, 2AC, 2NC/1NR, 1AR, 2NR, 2AR |
| Policy | Off-case | 1NC, 2AC, 2NC/1NR, 1AR, 2NR, 2AR |

LD and Policy debaters can add a sheet for each position.

### Flowing

An answer belongs to the argument it answers and stays level with it as rows are added. One argument can have several answers.

| Key | Action |
|---|---|
| Return | New argument below |
| Tab / Shift-Tab | Answer in the next column / go back |
| Command-K | Look up blocks for this argument |
| Command-T | Start or pause the current speech |
| Shift-Command-T | Finish the current speech early |
| Option-Command-T | Go back to a speech finished by mistake |
| Control-1 / Control-2 | Start or pause our prep / their prep |
| Command-D | Dismiss an unanswered mark |
| Command-Z | Undo |

The [README](../../README.md#shortcuts) has the full list.

### Unanswered arguments

When a speech ends, each argument in the opposing column before it that has no answer on that sheet is marked. The mark clears when an answer is added, and the debater can dismiss it. It is a reminder about the flow, not a claim that the argument was dropped in the round.

### Timers

Command-T starts the current speech and, once it is over, moves to the next. Starting a speech stops any running prep clock; moving to the next speech does not. Defaults are listed in the [README](../../README.md#supported-events) and can be edited and saved for a league. They match the NSDA High School Unified Manual for 2026-2027 (version 2027.1.2).

Clocks are calculated from the system time rather than counted in ticks, so they stay correct if the app stalls.

## Block lookup

### Reading files

The debater picks one or more folders. The app reads `.docx` files, watches for changes, and updates its index. It never modifies them.

Heading levels follow the convention common in debate files:

| Word heading | Meaning |
|---|---|
| 1 to 3 | Sections |
| 4 and below | A card's tag |

Text under a tag is that card's body. Files without headings remain searchable by name and text. Unreadable files are listed for the debater, not skipped silently.

### Searching

Command-K searches for the selected argument's text, which the debater can edit. Matches rank in this order: tag, section, file name, then card text. Each field is scored separately, because a single weighted score let short cards outrank better matches. Partial words match while typing.

Every result shows its file and section, because tags alone are often identical.

- **Return** places the tag on the flow as an answer and links the card.
- **Command-Return** opens the full card with its bold, underline, highlighting, and text size.
- **Escape** returns to the flow.

A linked card is copied into the round, so it still opens if the original file changes.

### Test results

A prototype indexer was run on a library of 546 Word files (3.5 million words).

| Finding | Effect on the design |
|---|---|
| 517 files use headings, giving about 3,400 tagged cards | Existing files work without preparation |
| 835 cards share a tag with another card; 67 are tagged only "Extinction" | Results always show file and section |
| Some whole paragraphs are styled as tags and outranked real matches | Tags over 60 words are treated as card text |
| Reading took about 2.6 s and indexing 0.7 s | Files can be indexed in the background at launch |
| Typical searches took under 1 ms, and the slowest 11 ms | Results can update on every keystroke |
| The document converter built into macOS dropped headings and highlighting | The app needs its own Word reader |

The prototype was written in Python. The app's own code was then timed on the same library, outside the app window: 546 files indexed in 2.5 to 6.5 s depending on what else the Mac was doing. Searches took 2 ms at the median and about 35 ms at most, though one-letter searches reached 110 ms when the Mac was busy. Checking the index for damage at launch adds 0.4 to 0.9 s in the background. Drawing the results is not included.

## Technical design

- **Language:** Swift, with SwiftUI for the window and AppKit for the flow grid, where keyboard control matters most.
- **Search:** SQLite with its FTS5 full-text index, included with macOS.
- **Word files:** a small reader for text, headings, and formatting. ZIPFoundation opens the archive, as macOS has no public API for reading ZIP files.
- **Minimum system:** macOS 14.

| Part | Responsibility |
|---|---|
| `DebateFormats` | Speech orders, times, sheets, and columns for each event |
| `FlowModel` | Arguments, answers, undo, and unanswered marks |
| `RoundClock` | Speech and prep timing |
| `EvidenceIndex` | Reading files, watching folders, and searching |
| `RoundStore` | Saving and restoring rounds |
| `DebateUtils` | Windows and keyboard handling |

All but `DebateUtils` contain no interface code, so they can be tested alone.

**Saving:** a round is saved within one second of any change. Each save replaces the old file only after the new one is complete, and the last open round is restored at launch.

## Testing

- Flow edits, undo, and unanswered marks, including late and multiple answers
- Speech order and prep for each event, including a pause and a sleeping laptop
- Word files with skipped heading levels, no headings, oversized tags, and damaged contents
- Search ranking against a small set of written-for-test files, so no real evidence is published here
- Recovery after the app is force-quit mid-round
- A full practice round in each event, flowed live

**Targets:** results within 50 ms of a keystroke, and a 500-file library indexed within 10 seconds.

## Build order

1. Word reader, index, and lookup window
2. Flow editor with saving and undo
3. Lookup connected to the flow
4. Timers and unanswered marks
5. Practice rounds, then fixes

## Requirements and open questions

- **Build tools:** Apple's free command line tools are enough to build and test the app. Xcode is optional.
- **Sharing:** macOS warns people about apps that Apple has not notarized, and notarizing needs a paid Apple Developer membership. Until then, others can build from source.
- **License:** not chosen. Without one, others have no clear permission to reuse the code.
