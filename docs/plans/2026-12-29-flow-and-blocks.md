# Flow and Block Lookup Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the first version of DebateUtils: a Mac app that joins a debate flow, round timers, and instant block lookup for PF, LD, and Policy.

**Architecture:** One Swift package. Five library targets hold all the logic and have no interface code; a thin `DebateUtils` target adds the windows. Values are immutable: every edit returns a new value, which makes undo and saving simple.

**Tech Stack:** Swift 6, SwiftUI, AppKit, SQLite FTS5 (system library), ZIPFoundation 0.9.x, Swift Testing.

**Spec:** [docs/design/flow-and-blocks.md](../design/flow-and-blocks.md)

## Global Constraints

- macOS 14 or later. Must build and test with Apple's command line tools alone.
- ZIPFoundation is the only third-party dependency.
- The app never writes to evidence files and makes no network requests.
- Only the `DebateUtils` target may import SwiftUI or AppKit.
- Tags over 60 words are treated as card text.
- Lookup results appear within 50 ms of a keystroke; 500 files index within 10 s.
- A round is saved within 1 s of any change.
- Test fixtures are written for the tests. Never commit real evidence.
- Run tests with `scripts/test.sh`. Commit messages use `feat:`, `fix:`, `test:`, or `docs:`.

## Review Focus

1. **Evidence folder missing** (unplugged drive, renamed folder): keep its indexed cards and report the problem. Task 5.
2. **Formatting set by Word styles** instead of directly on the text: bold, underline, and highlighting still appear. Task 4.
3. **Flow shorthand as a search** (`C1: econ decline -> war!`): punctuation never causes an error, and partial matches still appear. Task 5.
4. **Damaged save file at launch:** keep it, open the newest good round, and tell the user. Task 7.
5. **Nonstop typing:** saving must not wait for a pause. Task 7.

## Files

```text
Package.swift
scripts/test.sh, scripts/build-app.sh
Sources/DebateFormats/   DebateFormat.swift, StandardFormats.swift
Sources/FlowModel/       FlowSheet.swift, FlowLayout.swift, History.swift
Sources/RoundClock/      RoundClock.swift
Sources/EvidenceIndex/   Card.swift, DocxReader.swift, WordStyles.swift,
                         EvidenceIndex.swift, SearchQuery.swift, FolderWatcher.swift
Sources/RoundStore/      Round.swift, RoundStore.swift, Autosaver.swift
Sources/DebateUtils/             DebateUtilsApp.swift, Lookup/, Flow/, Setup/, Timers/
Tests/<Target>Tests/     one test file per source file with logic
```

---

### Task 1: Package and debate formats

**Files:** Create `Package.swift`, `.gitignore`, `scripts/test.sh`, `Sources/DebateFormats/*`, `Tests/DebateFormatsTests/StandardFormatsTests.swift`

**Interfaces — Produces:**

```swift
enum DebateEvent: String, Codable, CaseIterable, Sendable { case publicForum, lincolnDouglas, policy }
enum Team: String, Codable, Sendable { case first, second; var other: Team }   // first = speaks first
struct Speech: Codable, Hashable, Identifiable, Sendable { let id, name: String; let team: Team?; let seconds: Int }  // team is nil for crossfire and CX
struct SheetColumn: Codable, Hashable, Sendable { let title: String; let team: Team; let speechIDs: [String] }
struct SheetTemplate: Codable, Hashable, Sendable { let name: String; let columns: [SheetColumn] }
struct DebateFormat: Codable, Hashable, Sendable {
  let event: DebateEvent; let speeches: [Speech]; let prepSeconds: Int
  let sheets: [SheetTemplate]; let extraSheet: SheetTemplate?      // off-case for LD and Policy, nil for PF
  static func standard(_ event: DebateEvent) -> DebateFormat
  func settingSeconds(_ seconds: Int, forSpeech id: String) -> DebateFormat
  func settingPrep(_ seconds: Int) -> DebateFormat
}
```

Speech IDs are used by later tests: LD is `AC, CX1, NC, CX2, 1AR, NR, 2AR`; Policy is `1AC, CX1, 1NC, CX2, 2AC, CX3, 2NC, CX4, 1NR, 1AR, 2NR, 2AR`; PF is `1C, 2C, CF1, 1R, 2R, CF2, 1S, 2S, GCF, 1FF, 2FF`.

Everything in the library targets' interfaces is `public`.

- [ ] **Step 1: Create the package and test script.** Command line tools do not put Swift Testing on the search path, so `scripts/test.sh` adds it when Xcode is absent:

```bash
#!/bin/bash
set -euo pipefail
dir="$(xcode-select -p)"
flags=()
if [[ "$dir" == *CommandLineTools* ]]; then
  fw="$dir/Library/Developer/Frameworks"; lib="$dir/Library/Developer/usr/lib"
  flags=(-Xswiftc -F -Xswiftc "$fw" -Xlinker -F -Xlinker "$fw"
         -Xlinker -rpath -Xlinker "$fw" -Xlinker -rpath -Xlinker "$lib")
fi
exec swift test ${flags[@]+"${flags[@]}"} "$@"
```

- [ ] **Step 2: Write the failing tests**

```swift
@Test(arguments: [(DebateEvent.publicForum, 35, 3), (.lincolnDouglas, 32, 4), (.policy, 64, 8)])
func totals(event: DebateEvent, minutes: Int, prep: Int) {
  let f = DebateFormat.standard(event)
  #expect(f.speeches.map(\.seconds).reduce(0, +) == minutes * 60)
  #expect(f.prepSeconds == prep * 60)
}
@Test(arguments: DebateEvent.allCases) func columnsAreValid(event: DebateEvent) {
  let f = DebateFormat.standard(event); let ids = Set(f.speeches.map(\.id))
  #expect(ids.count == f.speeches.count)
  for sheet in f.sheets + [f.extraSheet].compactMap({ $0 }) {
    #expect(sheet.columns.allSatisfy { ids.isSuperset(of: $0.speechIDs) && !$0.speechIDs.isEmpty })
    #expect(zip(sheet.columns, sheet.columns.dropFirst()).allSatisfy { $0.team != $1.team })
  }
}
@Test func policyBlockIsOneColumn() {
  #expect(DebateFormat.standard(.policy).sheets[0].columns[3].speechIDs == ["2NC", "1NR"])
}
```

- [ ] **Step 3:** Run `scripts/test.sh --filter DebateFormatsTests`. Expected: build fails, `DebateFormat` not found.
- [ ] **Step 4:** Implement the types. Take speech order and times from the README table and columns from the spec's "Sheets and columns" table.
- [ ] **Step 5:** Run the same command. Expected: PASS.
- [ ] **Step 6:** Commit `feat: add debate formats for PF, LD, and Policy`.

### Task 2: Flow model

**Files:** Create `Sources/FlowModel/*`, `Tests/FlowModelTests/*`

**Interfaces — Consumes:** `SheetColumn`, `SheetTemplate`, `Team`. **Produces:**

```swift
struct Argument: Codable, Hashable, Identifiable, Sendable {
  let id: UUID; let text: String; let column: Int; let parent: UUID?; let cardID: String?; let isDismissed: Bool
}
struct FlowSheet: Codable, Hashable, Identifiable, Sendable {
  let id: UUID; let name: String; let columns: [SheetColumn]; let arguments: [Argument]
  init(template: SheetTemplate, name: String? = nil)
  func adding(_ text: String, column: Int, after: UUID?) -> (sheet: FlowSheet, id: UUID)
  func answering(_ id: UUID, with text: String, column: Int? = nil, cardID: String? = nil) -> (sheet: FlowSheet, id: UUID)?
  func settingText(_ text: String, of id: UUID) -> FlowSheet
  func settingDismissed(_ dismissed: Bool, of id: UUID) -> FlowSheet
  func removing(_ id: UUID) -> FlowSheet                          // also removes its answers
  func rows() -> [UUID: Int]
  func unanswered(ended speechIDs: Set<String>) -> Set<UUID>
}
struct History<State: Equatable & Sendable>: Sendable {
  init(_ state: State, limit: Int = 200)
  let current: State; func pushing(_ state: State) -> History; func undone() -> History; func redone() -> History
}
```

**Rules**

- `answering` uses the next column by default. A later column is allowed, for extending an argument the other team skipped. It returns `nil` when no such column exists.
- `rows`: an argument's height is the larger of 1 and the sum of its answers' heights. Its first answer shares its row.
- `unanswered`: includes an argument when it has text, is not dismissed, every speech in the next column has ended, and it has no answer from the other team. A same-team extension is not an answer.

- [ ] **Step 1: Write the failing tests.** `sheet` is the LD affirmative case.

```swift
@Test func answersStayLevel() {
  let (s1, a) = sheet.adding("A", column: 0, after: nil)
  let (s2, b) = s1.adding("B", column: 0, after: a)
  let (s3, a1) = s2.answering(a, with: "A1")!
  let (s4, a2) = s3.answering(a, with: "A2")!
  let rows = s4.rows()
  #expect([rows[a], rows[a1], rows[a2], rows[b]] == [0, 0, 1, 2])
}
@Test func marksOnlyAfterTheSpeechEnds() {
  let (s, a) = sheet.adding("A", column: 0, after: nil)
  #expect(s.unanswered(ended: ["AC"]).isEmpty)
  #expect(s.unanswered(ended: ["AC", "NC"]) == [a])
  #expect(s.settingDismissed(true, of: a).unanswered(ended: ["AC", "NC"]).isEmpty)
}
@Test func lateAnswerClearsButExtensionDoesNot() {
  let (s, a) = sheet.adding("A", column: 0, after: nil)
  #expect(s.answering(a, with: "ext", column: 2)!.sheet.unanswered(ended: ["AC", "NC"]) == [a])
  #expect(s.answering(a, with: "late", column: 3)!.sheet.unanswered(ended: ["AC", "NC"]).isEmpty)
}
@Test func emptyArgumentIsNeverMarked() {
  #expect(sheet.adding(" ", column: 0, after: nil).sheet.unanswered(ended: ["AC", "NC"]).isEmpty)
}
@Test func removingTakesAnswersToo() {
  let (s, a) = sheet.adding("A", column: 0, after: nil)
  #expect(s.answering(a, with: "A1")!.sheet.removing(a).arguments.isEmpty)
}
@Test func undoRedo() {
  let h = History(1).pushing(2).pushing(3)
  #expect(h.undone().current == 2); #expect(h.undone().redone().current == 3)
  #expect(h.undone().pushing(9).redone().current == 9); #expect(History(1).undone().current == 1)
}
```

- [ ] **Step 2:** Run `scripts/test.sh --filter FlowModelTests`. Expected: build fails.
- [ ] **Step 3:** Implement the interfaces and rules above.
- [ ] **Step 4:** Run again. Expected: PASS.
- [ ] **Step 5:** Commit `feat: add flow model with undo and unanswered marks`.

### Task 3: Round clock

**Files:** Create `Sources/RoundClock/RoundClock.swift`, `Tests/RoundClockTests/RoundClockTests.swift`

**Interfaces — Consumes:** `Speech`, `Team`. **Produces:**

```swift
struct RoundClock: Codable, Hashable, Sendable {
  init(speeches: [Speech], prepSeconds: Int)
  let speeches: [Speech]
  var currentSpeech: Speech? { get }                  // nil after the last speech
  var isSpeechRunning: Bool { get }; var runningPrep: Team? { get }
  func togglingSpeech(at now: Date) -> RoundClock
  func finishingSpeech(at now: Date) -> RoundClock    // end early and select the next
  func togglingPrep(_ team: Team, at now: Date) -> RoundClock
  func speechRemaining(at now: Date) -> TimeInterval  // negative in overtime
  func prepRemaining(_ team: Team, at now: Date) -> TimeInterval   // never below 0
  func endedSpeechIDs(at now: Date) -> Set<String>    // finished, or out of time
}
```

**Rules:** only one clock runs at a time, so starting one pauses the other. `togglingSpeech` starts or pauses while time remains; once time is up, it selects the next speech without starting it.

- [ ] **Step 1: Write the failing tests.** `t(n)` is a fixed date plus `n` seconds; `clock` is standard LD.

```swift
@Test func pauseKeepsTime() {
  let c = clock.togglingSpeech(at: t(0)).togglingSpeech(at: t(60))
  #expect(c.speechRemaining(at: t(999)) == 300)
}
@Test func sleepStillCounts() {
  let c = clock.togglingSpeech(at: t(0))
  #expect(c.speechRemaining(at: t(400)) == -40); #expect(c.endedSpeechIDs(at: t(400)) == ["AC"])
}
@Test func movesOnWithoutStarting() {
  let c = clock.togglingSpeech(at: t(0)).togglingSpeech(at: t(361))
  #expect(c.currentSpeech?.id == "CX1"); #expect(!c.isSpeechRunning)
}
@Test func speechStopsPrep() {
  let c = clock.togglingPrep(.second, at: t(0)).togglingSpeech(at: t(30))
  #expect(c.runningPrep == nil); #expect(c.prepRemaining(.second, at: t(90)) == 210)
}
@Test func prepStopsAtZero() {
  #expect(clock.togglingPrep(.first, at: t(0)).prepRemaining(.first, at: t(500)) == 0)
}
@Test func finishingLastSpeechEndsRound() {
  let c = clock.speeches.reduce(clock) { c, _ in c.finishingSpeech(at: t(0)) }
  #expect(c.currentSpeech == nil); #expect(c.togglingSpeech(at: t(1)) == c)
}
```

- [ ] **Step 2:** Run `scripts/test.sh --filter RoundClockTests`. Expected: build fails.
- [ ] **Step 3:** Implement by storing elapsed seconds plus a start date for the running clock. Use no timers here.
- [ ] **Step 4:** Run again. Expected: PASS.
- [ ] **Step 5:** Commit `feat: add round clock`.

### Task 4: Word reader

**Files:** Create `Card.swift`, `DocxReader.swift`, and `WordStyles.swift` in `Sources/EvidenceIndex/`; `Tests/EvidenceIndexTests/DocxReaderTests.swift` and `DocxFixture.swift`

**Interfaces — Produces:**

```swift
struct CardRun: Codable, Hashable, Sendable { let text: String; let bold, underline: Bool; let highlight: String?; let pointSize: Double? }
struct Card: Codable, Hashable, Identifiable, Sendable {
  let id: String            // "<file path>#<position>"
  let tag: String           // empty when the text has no tag
  let sections: [String]; let filePath: String; let paragraphs: [[CardRun]]
  var fileName: String { get }; var plainText: String { get }
}
enum DocxError: Error, Equatable { case notAWordFile, damaged, tooLarge }
enum DocxReader { static func cards(in url: URL) throws -> [Card] }
// Test helper
func makeDocx(body: String, styles: String = defaultStyles) throws -> URL
```

**Rules**

- Match heading levels by style name (`heading 1` to `heading 9`), ignoring case. Levels 1 to 3 set sections; 4 and up start a card.
- A heading over 60 words starts an untagged card with that text as its first paragraph.
- Resolve formatting in this order: direct, character style, paragraph style, each following `basedOn`. Values `0`, `false`, and `none` turn a property off. `w:shd` fills count as highlighting.
- Skip `mc:Fallback`, which repeats text-box content. Reject a `document.xml` over 100 MB.

- [ ] **Step 1: Write the failing tests**

| Test | Input | Expect |
|---|---|---|
| `readsTagAndSections` | H1 "Econ", H3 "Impacts", H4 "Causes war", one paragraph | one card; tag "Causes war"; sections `["Econ", "Impacts"]` |
| `newSectionClearsDeeperOnes` | H1 "A", H3 "B", H1 "C", H4 "T" | sections `["C"]` |
| `longTagBecomesText` | H4 of 61 words, then H4 of 60 | first tag is empty with 61 words of text; second keeps its tag |
| `noHeadings` | two plain paragraphs | one untagged card, two paragraphs |
| `directFormatting` | bold, single underline, cyan highlight, size 24 | `bold`, `underline`, `"cyan"`, `12` |
| `styleFormatting` | character style based on a bold, underlined style | `bold` and `underline` are true |
| `offValues` | `w:b w:val="0"` inside a bold style | `bold` is false |
| `damagedFiles` | random bytes; a ZIP with no document; cut-off XML | `.notAWordFile`, `.notAWordFile`, `.damaged` |

- [ ] **Step 2:** Run `scripts/test.sh --filter DocxReaderTests`. Expected: build fails.
- [ ] **Step 3:** Implement with ZIPFoundation and `XMLParser`.
- [ ] **Step 4:** Run again. Expected: PASS.
- [ ] **Step 5:** Commit `feat: read cards and formatting from Word files`.

### Task 5: Evidence index

**Files:** Create `EvidenceIndex.swift`, `SearchQuery.swift`, and `FolderWatcher.swift` in `Sources/EvidenceIndex/`; `Tests/EvidenceIndexTests/EvidenceIndexTests.swift`

**Interfaces — Consumes:** `Card`, `DocxReader`, `makeDocx`. **Produces:**

```swift
struct SearchHit: Hashable, Identifiable, Sendable { let id, tag, fileName, preview: String; let sections: [String] }
struct SyncReport: Equatable, Sendable { let indexed, unchanged, removed: Int; let failures: [FileFailure] }
struct FileFailure: Hashable, Sendable { let path, reason: String }
actor EvidenceIndex {
  init(databaseURL: URL) throws
  func sync(folders: [URL]) async throws -> SyncReport
  func search(_ text: String, limit: Int = 30) throws -> [SearchHit]
  func card(id: String) throws -> Card?
}
final class FolderWatcher { init(folders: [URL], onChange: @escaping @Sendable () -> Void) }  // FSEvents, 1 s latency
```

**Rules**

- FTS5 table: `tag, section, file, body`, with `tokenize='porter unicode61', prefix='2 3'`. Order by `bm25(cards, 10, 5, 4, 1)`.
- Split queries on anything that is not a letter or number, then quote each word and match it as a prefix. Require all words first; if nothing matches, accept any.
- Re-read a file only when its size or modified time changes. Skip files starting with `~$`.
- If a chosen folder is missing, keep its cards and add a failure. Remove cards only when the folder exists and the file does not.
- Read files in parallel, but write each sync in one transaction.

- [ ] **Step 1: Write the failing tests**

```swift
@Test func tagBeatsSectionBeatsFileBeatsBody() async throws   // four files, "tariffs" in a different field of each
  // #expect(hits.map(\.fileName) == ["in-tag", "in-section", "tariffs", "in-body"])
@Test func matchesPartialWords() async throws                 // "decl" finds the tag "Economic decline causes war"
@Test func shorthandNeverFails() async throws {
  for q in ["C1: econ decline -> war!", "\"", "NOT", "a* OR (", "   ", "é"] { _ = try await index.search(q) }
  #expect(try await index.search("C1: econ decline -> war!").first?.tag == "Economic decline causes war")
}
@Test func secondSyncSkipsUnchanged() async throws            // indexed 0, unchanged 3
@Test func editedAndDeletedFiles() async throws               // new tag is found, deleted card is gone
@Test func missingFolderKeepsCards() async throws             // removed 0, failures.count 1, search still finds the card
@Test func damagedFileIsReported() async throws               // failures.count 1, other files are indexed
```

Write each commented case as a full test with the stated result.

- [ ] **Step 2:** Run `scripts/test.sh --filter EvidenceIndexTests`. Expected: build fails.
- [ ] **Step 3:** Implement. Link `sqlite3` in `Package.swift` with `.linkedLibrary("sqlite3")`.
- [ ] **Step 4:** Run again. Expected: PASS.
- [ ] **Step 5:** Commit `feat: index and search evidence folders`.

### Task 6: Lookup window

The first version that can be used by hand.

**Files:** Create `scripts/build-app.sh`, `Sources/DebateUtils/DebateUtilsApp.swift`, `Sources/DebateUtils/Lookup/{LookupModel,LookupPanel,CardRenderer,CardWindow,EvidenceSettings}.swift`, `Tests/DebateUtilsTests/{LookupModel,CardRenderer}Tests.swift`

**Interfaces — Consumes:** `EvidenceIndex`, `SearchHit`, `Card`, `FolderWatcher`. **Produces:**

```swift
@MainActor @Observable final class LookupModel {
  init(index: EvidenceIndex)
  var query: String; private(set) var hits: [SearchHit]; private(set) var selection: Int
  func refresh() async; func moveSelection(by offset: Int); func selectedCard() async -> Card?
}
enum CardRenderer { static func attributedString(for card: Card) -> NSAttributedString }
```

- [ ] **Step 1: Write the failing tests:** `selectionStaysInRange` (moving past either end stops there), `newQueryResetsSelection` (to 0), `staleResultsAreDropped` (a slow older search never replaces newer hits), and `rendererKeepsFormatting` (bold, underline, background color, and size at the run's range).
- [ ] **Step 2:** Run `scripts/test.sh --filter DebateUtilsTests`. Expected: build fails.
- [ ] **Step 3:** Implement the models, then the views. Each result shows its tag, sections, and file name. Settings lists the folders and any unreadable files with the reason.
- [ ] **Step 4:** Write `scripts/build-app.sh`: release build, `build/DebateUtils.app` with an `Info.plist` (identifier `io.github.ynjg76.DebateUtils`, minimum system 14.0), then `codesign --force --sign -`.
- [ ] **Step 5:** Run the tests, then `scripts/build-app.sh && open build/DebateUtils.app`. Expected: tests pass; choosing a real folder shows results while typing; a card opens with its highlighting.
- [ ] **Step 6:** Time indexing and search on a library of about 500 files in the release build. Expected: under 10 s and under 50 ms. Record the numbers in the commit message.
- [ ] **Step 7:** Commit `feat: add block lookup window`.

### Task 7: Rounds and saving

**Files:** Create `Sources/RoundStore/*`, `Tests/RoundStoreTests/*`

**Interfaces — Consumes:** `DebateFormat`, `Team`, `FlowSheet`, `RoundClock`, `Card`. **Produces:**

```swift
struct Round: Codable, Hashable, Identifiable, Sendable {
  let version: Int                      // 1
  let id: UUID; let createdAt: Date; let format: DebateFormat; let ourTeam: Team; let sideName: String
  let sheets: [FlowSheet]; let clock: RoundClock; let cards: [String: Card]
  static func new(format: DebateFormat, ourTeam: Team, sideName: String, now: Date) -> Round
  func with(sheets: [FlowSheet]? = nil, clock: RoundClock? = nil, addingCard: Card? = nil) -> Round
}
struct RestoreResult: Sendable { let round: Round?; let damagedFiles: [URL] }
actor RoundStore { init(directory: URL) throws; func save(_ round: Round) throws; func restoreLatest() throws -> RestoreResult }
@MainActor final class Autosaver {
  init(interval: Duration = .milliseconds(500), save: @escaping @Sendable (Round) async throws -> Void, onError: @escaping (Error) -> Void)
  func changed(_ round: Round); func flush() async
}
```

- [ ] **Step 1: Write the failing tests:** `roundTrips` (saved and restored rounds are equal), `restoresNewest`, `damagedFileIsKept` (renamed with `.damaged`, listed in the result, older good round returned), `savesDuringNonstopChanges` (a change every 50 ms for 1.2 s saves at least twice), `flushSavesNow`, and `failedSaveIsReportedAndRetried`.
- [ ] **Step 2:** Run `scripts/test.sh --filter RoundStoreTests`. Expected: build fails.
- [ ] **Step 3:** Implement. Write JSON with `Data.WritingOptions.atomic`, one file per round. The autosaver saves at a steady interval while changes arrive and does not wait for a pause.
- [ ] **Step 4:** Run again. Expected: PASS.
- [ ] **Step 5:** Commit `feat: save and restore rounds`.

### Task 8: Flow editor

**Files:** Create `Sources/DebateUtils/Flow/{FlowController,FlowGridView,FlowView}.swift`, `Sources/DebateUtils/Setup/{RoundSetupView,FormatEditor,FormatStore}.swift`, `Tests/DebateUtilsTests/{FlowController,FormatStore}Tests.swift`

**Interfaces — Consumes:** `Round`, `Autosaver`, `RoundStore`, `History`, `FlowSheet`. **Produces:**

```swift
enum FlowCommand { case newBelow, answer, back, delete, undo, redo, dismissMark }
@MainActor @Observable final class FlowController {
  init(round: Round, autosaver: Autosaver)
  private(set) var round: Round; private(set) var sheetIndex: Int; private(set) var selection: UUID?
  func perform(_ command: FlowCommand); func typed(_ text: String); func endEditing()
  func addSheet(named: String); func selectSheet(_ index: Int); func select(_ id: UUID)
}
struct FormatStore { init(directory: URL); func save(_ format: DebateFormat, league: String) throws; func all() throws -> [String: DebateFormat] }
```

**Rules**

- Tab on an empty answer moves it one column further right, for extensions. Shift-Tab returns to the argument it answers.
- Typing saves continuously but becomes one undo step when editing ends.
- Undo covers the flow only, never the clocks.
- Leaving an empty argument removes it.

- [ ] **Step 1: Write the failing tests:** one for each rule above, plus `returnAddsBelow`, `tabCreatesAnswer`, `deleteSelectsNeighbor`, `undoRestoresDeletedAnswers`, `addSheetUsesExtraTemplate`, and `leagueFormatRoundTrips`.
- [ ] **Step 2:** Run `scripts/test.sh --filter DebateUtilsTests`. Expected: build fails.
- [ ] **Step 3:** Implement the controller and format store.
- [ ] **Step 4:** Run again. Expected: PASS.
- [ ] **Step 5:** Build the grid as an `NSView` in an `NSScrollView`, positioned by `rows()`, with one shared `NSTextView` for editing. Build setup for event, side, PF speaking order, and editable times.
- [ ] **Step 6:** Launch the app and enter 40 arguments across two sheets using only the keyboard, then force-quit and reopen. Expected: no visible typing delay, answers stay level, and nothing entered more than 1 s before quitting is lost.
- [ ] **Step 7:** Commit `feat: add keyboard flow editor and round setup`.

### Task 9: Lookup in the flow

**Files:** Modify `FlowController.swift`, `FlowView.swift`, `LookupPanel.swift`; test in `Tests/DebateUtilsTests/FlowLookupTests.swift`

**Interfaces — Consumes:** `LookupModel`, `FlowController`, `Round.with(addingCard:)`. **Produces:** `FlowController.lookupQuery: String` (the selected text) and `FlowController.place(_ card: Card)`.

`place` fills the selected argument if it is an empty answer; otherwise it adds an answer in the next column. An untagged card uses its first 12 words. In the last column, it does nothing and the panel says there is no later speech.

- [ ] **Step 1: Write the failing tests:** `placesTagAsLinkedAnswer`, `fillsEmptyAnswer`, `untaggedCardUsesFirstWords`, `lastColumnDoesNothing`, `linkedCardSurvivesFileDeletion` (opens from `round.cards`), and `placingIsOneUndoStep`.
- [ ] **Step 2:** Run `scripts/test.sh --filter FlowLookupTests`. Expected: build fails.
- [ ] **Step 3:** Implement. Command-K opens the panel with `lookupQuery` selected, so typing replaces it. Return places, Command-Return opens the card, and Escape returns to the same argument.
- [ ] **Step 4:** Run the tests, then try each key in the app. Expected: PASS, and the mouse is never needed.
- [ ] **Step 5:** Commit `feat: look up blocks from the flow`.

### Task 10: Timers and unanswered marks

**Files:** Create `Sources/DebateUtils/Timers/{TimerBar,ClockController}.swift`; modify `FlowGridView.swift`, `FlowView.swift`; test in `Tests/DebateUtilsTests/ClockControllerTests.swift`

**Interfaces — Consumes:** `RoundClock`, `FlowSheet.unanswered(ended:)`. **Produces:**

```swift
@MainActor @Observable final class ClockController {
  init(flow: FlowController, now: @escaping () -> Date = Date.init)
  func toggleSpeech(); func finishSpeech(); func toggleOurPrep(); func toggleTheirPrep()
  func unanswered(in sheet: FlowSheet) -> Set<UUID>
  static func label(_ seconds: TimeInterval) -> String
}
```

- [ ] **Step 1: Write the failing tests:** `ourPrepUsesOurTeam` (when we speak second), `clockChangesAreSaved`, `marksAppearWhenTimeRunsOut`, `marksAppearOnEarlyFinish`, and `labels` (`161` gives `2:41`, `0` gives `0:00`, `-5` gives `-0:05`).
- [ ] **Step 2:** Run `scripts/test.sh --filter ClockControllerTests`. Expected: build fails.
- [ ] **Step 3:** Implement. Keys: Command-T, Shift-Command-T to finish early, Control-1, and Control-2. Marks use a symbol and a VoiceOver label as well as color.
- [ ] **Step 4:** Run the tests, then put the Mac to sleep for a minute during a speech. Expected: PASS, and the clock is correct on waking.
- [ ] **Step 5:** Commit `feat: add timers and unanswered marks`.

### Task 11: Practice rounds and release notes

**Files:** Modify `README.md`, `docs/design/flow-and-blocks.md`

- [ ] **Step 1:** Run `scripts/test.sh`. Expected: every test passes.
- [ ] **Step 2:** Check speech and prep times against the current NSDA manual and correct the formats, README, and tests if they differ.
- [ ] **Step 3:** Flow a recorded round live in each event with Wi-Fi off. Log every moment the app slowed the debater down.
- [ ] **Step 4:** Fix anything that lost data, showed the wrong card, or forced a pause, with a failing test first. List the rest as GitHub issues.
- [ ] **Step 5:** Update the README with real screenshots that show no real evidence, build steps, shortcuts (including Shift-Command-T), and the new status.
- [ ] **Step 6:** Commit `docs: update README for the first version`.
