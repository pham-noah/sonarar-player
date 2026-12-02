# Changelog

Release notes for versions before 0.3.0 live on the [GitHub releases page](../../releases).

## 0.3.11 — 2026-12-02

0.3.10's new surfaces promised four things they did not keep, and one of them was
silent: a playlist add that reported success and then un-happened at the next
launch. This is those, plus the touch targets the first-run screen never had a
floor for.

### Fixed

- **Adding several songs to a playlist now survives the app.** The bar said
  `3 ADDED TO DRIVING` and nothing was written: every other playlist change in
  the shell saves `playlists.json`, that one did not, so the playlist forgot them
  the moment the app closed. The single-track `ADD TO` page had the same hole and
  is fixed with it.
- **The A–Z rail files what the sort files.** The list sorts folded — `Ástor`
  under A, `Björk` under B — while the rail read the raw first letter, so one
  accented name grew a `#` section between A and B that jumped to itself. The rail
  now folds through the same table, and a test pins both names.
- **`ADD TO PLAYLIST` no longer opens an empty sheet.** The action appeared
  whenever there was a handler; with no playlists of your own it opened a sheet
  with nothing in it. It now needs somewhere to add, and the sheet scrolls — eight
  playlists used to overflow past the top of the screen.
- **The buttons on Home are buttons.** `SHUFFLE EVERYTHING` was 44pt tall and
  `ADD MUSIC` 33pt — the first thing a new install touches — and neither the
  invite nor the context tile announced itself to a screen reader. Both are 48
  now, and both say what they are.
- **The rail can be used without dragging.** Each letter is a button as well as a
  drag target, and the hit mapping accounts for the strip's own inset, so the top
  letter is the top letter.

### Verified

- `flutter analyze --no-pub`: 0 issues. The suite: 2,434 passed, 4 skipped, and one
  failure — `shell_home.png`, re-baselined in the same commit because the first-run
  card's button grew; its pixel diff is 6,182 px inside that card and nowhere else.
  New cases: a marked name files under its letter, and bulk add writes the file.

## 0.3.10 — 2026-11-30

0.3.9 shipped the motion fix alone, on purpose. This is everything the tree has
been carrying since 0.3.8: a library you can search, select and jump through, a
Home that works on a phone that has never played anything, a download page where
every row has one thing to do, and a play log that no longer re-reads itself.

### Added

- **Search finds what it was opened for.** Typing in the library now looks at
  playlist names as well as songs, draws the matching playlists above the
  matching tracks, and says `NO MATCHES` when neither has one. The search key
  appears when the library has anything to search — playlists included — not
  when it has enough songs.
- **Long-press to pick several rows.** A bar above the list then queues them,
  likes them, or adds them to a playlist in one go. A selection belongs to the
  list it was made on: filtering a picked row away, changing the view, opening
  or closing a playlist, or searching drops it. Search results cannot start one.
- **An A–Z rail on the artists list**, showing only the letters the library
  actually has, and only when there is more than one letter to jump between.
  Tap or drag it.
- **Home has a first screen.** With nothing played and more than a dozen tracks,
  Home draws `START HERE` — a rail of covers and a `SHUFFLE EVERYTHING` button —
  instead of the old silence. With no music at all it says `NO MUSIC YET` and
  offers `ADD MUSIC`; the `PLAY WHAT FITS NOW` button no longer offers a mix of
  nothing. The context tiles are pressable: `SET A PLACE` opens the places page.
- **The download page says what each row is doing.** One control per row —
  finished, queued, failed, blocked, no engine, or download — a queued job can be
  cancelled, and a failed row keeps its reason and gains a retry. An empty search
  says so instead of an empty list. Quiet, the page offers the library's own
  artists as chips.

### Fixed

- **An imported playlist stopped at 100 tracks.** YouTube answers a GET of a
  browse continuation with 405, so the reader never left the first page: a
  141-video playlist imported 100. It pages through POST now, until the token
  repeats, and reads only the playlist's own rows — not the recommended shelves
  whose video ids look like tracks.
- **The "set up downloads" banner came back after every update**, over an engine
  that was still on the phone. `DownloadManager` asks the phone once per run
  whether the engine is installed, and the banner waits for that answer.
- **A track with no cover drew a blank panel**, which reads as an image that
  failed to load. It draws one dimmed note on the skin's panel now, everywhere a
  cover appears.
- **Personalization could hide a place behind the edge**, and a saved look could
  be deleted by one mis-tap on an 18 dp cross. The five place tiles wrap, a saved
  look is deleted behind a question, and `RESET` only exists once something has
  been moved.
- The Home tab's preview is the page: reordering a section moves it in the
  miniature, and a section that is off says `HIDDEN` and leaves the picture.
- Every control on Personalization announces itself to a screen reader, and the
  touch targets under 48 dp are 48 dp.

### Performance

Measured on the emulator with Flutter's own `FrameTiming`, two runs each side.

- **A play re-read a 4 MB log up to four times.** At the 20k-event cap one read
  cost 59–100 ms of UI thread; the play it had just written was read back for
  the snapshot, the derived playlists and the rails, and a track change read it
  again. The log is now appended in memory and the derived lists are built from
  that. On 400 tracks and 8 play taps: build p95 7.43/6.48 → 3.24/3.25 ms,
  build max 54.2/15.8 → 11.9/12.3 ms, boot restore 364 → 162/179 ms.
- **A play/pause repainted the whole shell.** The handler rebuilt the scaffold,
  the drawer, the skin, the backdrop and the tab content on every tick. Playback
  now repaints exactly two regions — the content and the mini player: raster max
  591/210 → 198/49 ms, raster mean 51.4/18.5 → 21.6/10.1 ms. The build number did
  not move beyond the noise, and is not claimed.
- Home built a track map once per playlist card per rebuild; it builds one per
  library and reuses it (6.17 → 0.068 ms on 8,000 tracks, in a scratch test).
  The quick-pick cards shuffle once instead of on every rebuild.

### Verified

- `flutter analyze --fatal-infos`: 0 issues. `flutter test`: 2,430 passed,
  4 skipped, 0 failed.
- Two goldens were re-baselined after looking at them, not before: the shell's
  home and library tabs, and the library diff was shown to be chrome by cropping
  it at native size.

## 0.3.9 — 2026-11-26

0.3.8 went out before the last five moving things in the app were found. This
release is that fix and nothing else, so the notes and the binary agree.

### Fixed

- **Five things still moved for a user who asked them not to.** The cover's
  620ms slide-in, the panel's 180ms open, the row highlight's 120ms fade, the
  lyrics' 420ms glide to the current line, and the stagger that holds a title
  blank for 60ms while it swaps — that last one was the worst, because the slide
  honoured Reduce Motion and the hold did not, so the row went blank and then
  snapped in. All five ask `Motion` now, and the lyrics view takes its zero
  answer through the `jump` path it already had.
- **The toast's fade duration had two answers.** The controller carried a
  literal 160ms while `didChangeDependencies` set it from `Motion`; the literal
  is gone.
- `test/motion_sweep_test.dart` keeps this countable: every numeric duration in
  `lib/` must ask `Motion`, live in `theme/motion.dart`, or be listed with the
  reason it is not motion — a timer, an audio ramp and how long a toast stays up
  are time, not motion. A list entry whose code is gone fails the suite too.

### Verified

- `flutter analyze --fatal-infos`: 0 issues. `flutter test`: 2,305 passed,
  4 skipped, 0 failed.
- Removing the stagger's `Motion` call fails the swap test; restoring the 620ms
  literal fails the sweep and names the line.

## 0.3.8 — 2026-11-26

The UI pass. Every screen now has a name for every control, a duration for every
transition, and something to say when a tap does nothing. Most of what is below
was found by measuring the app — at 200% text, with a screen reader, with
animations disabled, and as it boots — rather than by looking at it.

### New

- **The library can be searched.** Search shipped in code but no phone could
  reach it: the screen only rendered when a flag nothing set was true, and the
  one trigger focused a field that was not on screen. The library header now
  carries a search control, its close control returns to the list, and asking
  for search opens the screen and puts the cursor in the field on the next frame.
- **Personalization is reachable, and it says what it is doing.** The screen
  existed with four tabs and no route. Every swatch now announces "ACCENT, 3 of
  18" and whether it is worn, the arrows say which way they move, and the
  headings are localised in all five languages.
- **Tapping the tab you are already on returns the list to its first row.** It
  used to re-navigate to the same tab: a rebuild that left the scroll position
  exactly where it was, so the tap looked broken in a library three hundred rows
  deep.
- **A queue can be worked without swiping.** Every row action a swipe performs
  has a menu entry, the drag handles are 48dp, and the swipe removal speaks the
  word the library already ships instead of a hardcoded English "REMOVE".
- **Undo for the two largest single-tap losses.** Clearing what is up next and
  removing a track from a playlist showed a dead-end toast; both offer UNDO now,
  like removing one track already did.
- **Downloads moved behind the library, and Settings took the third seat.** The
  bar offered SEARCH, which opened the YouTube downloader — a screen that can do
  nothing offline and needs a 14 MB engine. It is a page the library opens, and
  an empty library offers it next to the folder picker.

### Accessibility

- **Every control has a name.** On Personalization alone, 53 controls announced
  themselves as "button": the back arrow, 18 colour swatches, four stepper
  arrows and every toggle. The same sweep covered Settings' steppers ("Less:
  Fade in"), the mini player's keys, and the sort chips — which read as one run
  of text, "RECENTS UPDATED A–Z", with no way to tell which was chosen.
- **The app says the song's name when the song changes.** `SemanticsService` was
  called in zero places, so skipping five tracks gave a screen reader nothing to
  distinguish them; each new track is announced once, in the language in force,
  and not on position ticks.
- **The app says why a row did nothing.** A track whose file is gone failed into
  a `debugPrint` and went idle — indistinguishable from paused. It says so now,
  and a failure with somewhere to go stays silent so only the dead end speaks.

### Fixed

- **Search compares letters, not bytes.** "bjork" found nothing under Björk,
  "sigur ros" nothing under Sigur Rós. Diacritics, full-width Latin and case are
  folded now, punctuation is preserved (`re:zero`, `Svefn-g-englar`), and CJK,
  Cyrillic and Greek are left alone rather than mangled.
- **A failed save is no longer silent.** Four stores caught `FileSystemException`
  in their own `save()` and printed it, so a full disk or a read-only volume ate
  a session's work with nobody told. Writes let the exception out, the guard
  publishes it, and the app says "Couldn't save your changes — the disk may be
  full."
- **A slow load cannot label the engine with the track it stopped loading.** Two
  in-flight loads let the slower one land last, so a track tapped first played
  under the title of the one tapped second.
- **Two layouts painted Flutter's overflow marker over their own controls at
  200% text**, and the tab label clipped mid-word at the longest locale. Page
  titles scale down instead of ellipsising, previews ignore text scaling, and
  rows that can overflow wrap.

### Motion

- **Reduce Motion is honoured, with zero duration rather than a shorter one.**
  `MediaQuery.disableAnimations` was read in zero places, so a user who asked
  the system to stop still got the 90ms press, the 200ms morph, the 320ms tab
  arrival and the 528ms backdrop. `Motion.of(context, token)` is now the only
  duration source, and it answers with zero.

### Verified

- `flutter analyze --fatal-infos`: 0 issues. `flutter test`: 2,302 passed,
  4 skipped, 0 failed — including 159 adversarial probes over hostile manifests,
  queues, caches, prefs, playlists, release documents and layouts at 2× text.
- The UI guard suite pins what a screenshot cannot: no control unnamed, no
  overflow at 1.3× or 2×, no transition running under Reduce Motion, no tab
  label below 65% width, toast clearance measured on the real shell.

## 0.3.7 — 2026-11-09

### Fixed

- **A half-written library cannot freeze the app any more.** A truncated or wrong-typed
  `library_manifest.json` used to throw out of the library read, and the boot sequence that
  called it was not guarded, so the app sat on "reading your library" forever. The manifest
  reader now skips what it cannot understand (first duplicate id wins), the repository treats
  an unreadable manifest as an empty library, and the boot sequence catches any step that
  fails and still shows the shell.
- **The same tolerance for the files read at launch.** A `"loop_count": "3"` in
  `loop_points.json` or a `"completion_points": "6"` in `bonds.json` threw at boot; both read
  as defaults now. Lyrics survive a row whose fields are not strings, a cache entry whose
  values are not numbers, and a timestamp like `[1e308:00]` (refused instead of overflowing);
  a cached lyric file is written inside `lyrics/` even when the track id is a path.
- **The update check offers the right digest.** When a release published a digest for more
  than one APK, the first one was used for whichever build was offered, so the other build
  deleted its own download and never updated. The digest is now taken from the offered
  asset's line (or its `full`/`lite` line), and an ambiguous body verifies on size alone
  rather than against another file's hash. Prerelease tags are no longer auto-installed.
- **Ids and paths are unique and contained.** The queue dedupes on construction, on
  `replaceSource` and on every insert; a manifest cannot name a file outside the library
  folder; a playlist no longer keeps empty track ids; a negative duration reads as unknown.
- The README's install line names the build it actually ships.

### Verified

- `flutter analyze`: 0 issues. `flutter test`: 2,130 passed, 4 skipped, 0 failed —
  including 159 adversarial probes (`flutter test --tags adversarial`) over hostile
  manifests, queues, caches, prefs, playlists, release documents and layouts at 2× text.
- The boot harness now really boots: every test in `shell_harness_test.dart` reaches
  `boot 100% ready` and the loaded-state assertion checks the splash is gone.

## 0.3.6 — 2026-11-06

### Fixed

- **The engine install no longer deletes itself.** The download arrived, matched its
  checksum and unpacked — and then the library threw "Failed to initialize" and took it
  away again. The staleness marker ytdl-android checks is not a version string: it is
  the byte length of `libpython.zip.so` in the APK's native lib directory, and a lite
  build removes that archive to stay small, so the marker read `0`. Writing our own
  archive's length made every lite install look stale; the library deleted the payload
  just unpacked and tried to unzip a file that was not in the APK. The marker now
  records what the library will actually see, so it keeps the payload we installed.

  This was arm64-only because arm64 is the ABI the lite build strips the archive from —
  on x86_64 the bundled archive happened to make the marker line up.

### Verified

- Reproduced on an x86_64 emulator by removing the bundled archive from the build, so
  it had the phone's exact shape (0 archives in the APK): launch logged
  `engine not bundled (failed to initialize)`, the tap downloaded and installed
  (`engine installed from libpython.zip.so (14302766 bytes); library marker 0`), and
  `yt-dlp update: DONE` followed — the engine running.
- `flutter analyze`: 0 issues. `flutter test`: 1,971 passed, 0 failed.


## 0.3.5 — 2026-11-06

### Fixed

- **Panel text survives a bright cover.** In Glass the sheet's fill is a white wash at
  20%, and a wash only reads while the room under it is dark — so over a bright album
  cover the sheet went pale and the near-white text disappeared into it. The sheet now
  carries the room's own colour under the wash, held almost solid, which is the same
  colour on any backdrop. Both glass skins are tested for AA text against it.
- **The engine fetch retries a short read** before giving up. A reset connection hands
  back half an archive; the checksum is the only thing that notices, and "the fetch
  failed" is a poor answer to a carrier hiccup. `EngineLoader` re-reads once.
- **A failed engine install says which stage failed.** `DownloadManager.engineFailure`
  records one of: no archive for the ABI, a checksum mismatch, a cut-short download, an
  archive that would not install, or the plugin's own `engineError` — and the search
  banner prints it under the sentence, so a report of "it didn't work" carries the
  reason with it.
- **An old engine payload that cannot be deleted no longer blocks the install.** The
  plugin used to abort; it now unpacks over it.
- The download buffer is filled once instead of copied on every chunk — 14 MB collected
  in 64 KB pieces was gigabytes of copying that read as a hang.

### Verified

- `flutter analyze`: 0 issues. `flutter test`: 1,971 passed, 0 failed.
- On an x86_64 emulator the whole fetch path works: the tap downloads the 14,302,766-
  byte archive, matches its pinned sha256, and unpacks it (`engine installed from
  libpython.zip.so`). Whatever fails on arm64 now names its stage on screen.


## 0.3.4 — 2026-11-06

### Fixed

- **Glass panels read like panels again.** The queue was the odd one out: it painted the
  room's background over the frosted sheet, so it was a flat black box under a grey
  header, and its rows were black cards on glass. The sheet is the surface now, and the
  rows sit on it the way This Track and Audio always did. Panels also hold more of their
  own colour, so text no longer competes with the player moving underneath.
- **"Clear upcoming" is just "Clear".** It sits under a header that already says UP NEXT,
  on the only screen it appears. The other five languages lose the same redundancy.

### Changed

- **Queue edits stopped redrawing the app.** A reorder, a removal, a shuffle or a repeat
  change now repaints the queue and the player only, instead of rebuilding the whole
  shell — the shell had been compensating by hand with its own `setState` after every
  shuffle, which is what a missing distinction looks like.

### Under the hood

The five refactors from the 0.4 plan, each with its own tests:

- `PlayQueue` keeps one list of tracks instead of a play order and a shadow source list
  edited in parallel, so a track cannot be in one and missing from the other. Clearing
  what is up next is final now; a play-next survives a shuffle toggle.
- `AppPrefs` states each key once — default, decoder, range, old name — and `fromJson`
  and `copyWith` resolve through the same table, so a value cannot be clamped on one
  path and not the other.
- The transport's five booleans are one state with four phases, and each flag's reason
  is written down where it is now enforced.
- `AppState`'s bonds and context domains are objects that derive what they can, the
  context's rules from the places they come from.
- `main._load()` is a list of named boot steps, with the phase log generated rather than
  printed by hand.

### Verified on an emulator

A debug x86_64 build, Glass: the boot log still prints the same seven phases with their
timings; shuffle from the mini player and repeat from the player repaint from the queue
notifier alone; removing a queue row closes the list up, UNDO restores it to the same
slot, and a skip moves the title, the up-next line and the queue badge.


## 0.3.3 — 2026-11-05

### Changed

- **The APK is 15 MB instead of 62.** 36 MB of it was ffmpeg for a step the downloads
  never ran, and 14 MB was a CPython runtime for yt-dlp. ffmpeg is gone (the download
  path asks for one audio stream and keeps its container), and the interpreter is
  fetched **once, on the first download** — after which this build behaves exactly like
  the old 62 MB one. One APK for everyone; no lite/full split to choose between.
- **The engine archive matches the device.** arm64 and x86_64 archives are published
  and picked by ABI, so x86 tablets, Chromebooks and emulators work too.

### Fixed

- **Downloads could not run at all in a build without the bundled engine**, and the
  install path had a bug that only appears on a real download: `ZipInputStream` writes
  a symlink as a text file, so the interpreter's `libz.so.1` became 13 bytes and Python
  died with `zlib not available`. Installs recreate symlinks now.
- **Persona's first-run colour chips stored a preference that layout never read** —
  pressing CRIMSON moved the selection and left every accent cyan. Persona writes
  `skinId`; Solid and Glass keep their palette index.
- **An update would have reinstalled the engine a lite user avoided**: the release now
  offers the asset matching the build that asked.

### Verified on a device

A fresh install of this APK on an x86_64 emulator: search rows offer "Set up downloads",
one tap installs the engine, the rows become download controls, and a track lands on
disk (6 MB webm + cover + manifest entry) with ffmpeg absent throughout.

## 0.3.2 — 2026-11-04

### Added

- **A real update screen.** The offer used to be a strip you tapped, which downloaded
  immediately and threw the file at the system installer — no notes, no size, no
  progress worth watching, and nothing to say when a download failed. It is now a
  sheet: what version is out, what changed in it, how big it is, then Download with a
  progress bar, then **Install**. Settings → CHECK FOR UPDATES NOW opens the same
  sheet, so both entry points answer the same way.
- **Release notes reach the app.** The check always fetched the release body and then
  dropped it on the floor; it is shown now, trimmed to a readable slice.

### Changed

- **The update strip is on every layout.** It was mounted only in the docked shell
  frame, so Solid and Glass — which float their bars — showed no offer *and never ran
  the automatic check at all*, because the check lived inside that widget.
- **The first run picks its colours for real.** The colour chips were drawn with an
  empty tap handler and a selection pinned to the first palette, and there was nowhere
  to store the choice anyway: the layout was applied with a palette index of 0 on every
  preference change. The palette is a preference now and survives.

### Fixed

- **A queue edit no longer stops the music for a moment.** Changing the queue (add,
  remove, reorder, play next) reloaded the whole engine queue — handing just_audio a
  brand new source, which tears the platform player down. The queue is edited in place
  now: only the entries that actually changed are inserted, removed or moved.
- **A queue change that leaves the track alone no longer rewinds it.** When the engine
  already held the same queue, the loader seeked the playing track to zero and back to
  its position, which sounded like the same stutter from a different line.
- **The first run wears the layout you picked.** The screen was built outside the
  presentation scope, so the START button kept the old palette's accent while the
  background followed.
- **The retitled library cannot go stale.** The tag overrides, the library as the disk
  reports it, and the retitled copy were three fields kept in sync by hand; one missed
  call and the app painted yesterday's titles.

### Internal

- The diagnostics log now receives everything the app logs. It only hooked
  `debugPrint`, while 45 call sites used `print` — every audio load failure and boot
  timing went to logcat and never into the log the diagnostics screen reads.
- Twelve swallowed exceptions now report what failed instead of vanishing, including
  every state write, which used to fail silently.
- One `AutoAdvance` enum instead of two identical ones.
- Playback, loading, the engine window, the ticker, the fade and the interruption rules
  were lifted out of the widget and are covered by unit tests that need neither a
  device nor an audio stack: 1,785 of them, up from 1,759.
- CI: analyze and the full suite run on every push and pull request.

## 0.3.1 — 2026-11-02

### Changed

- **The check row is named for what it does** — "CHECK FOR UPDATES NOW", in all five
  languages. It sat directly under the CHECK FOR UPDATES switch with a label that did
  not say which of the two ran a check.

## 0.3.0 — 2026-11-02

### Added

- **Five languages** — English, Tiếng Việt, Suomi, 简体中文 and 日本語. Chosen in
  Settings → SYSTEM → INTERFACE → Language, or followed from the phone. The change
  applies immediately, without a restart.
- **Per-script typography** — capitals and letter-spacing follow the script being
  drawn. Japanese, Chinese, Korean and Thai are neither upper-cased nor tracked.
- **Every screen speaks** — 590 strings across the five locales: toasts, the deep
  panels, rule explanations, places and weather, history, the compendium, library,
  player, queue, imports, YouTube search, diagnostics and first run.
- **Download errors** say which problem it is — a missing all-files grant, or a
  folder that cannot be written — in the reader's language, in the queue toast, on
  the YouTube row and in the playlist importer.

### Changed

- **The library starts empty.** A new install holds no songs, and nothing in the
  app reads as though music is missing.
- **The playlist importer's status line** is one localized summary of added,
  skipped and failed counts instead of an English sentence.

### Fixed

- **The update check compared the wrong version.** The build reported 0.2.5 while
  the package said 0.3.0, so a newer build could look like the one already
  installed.
- **The title normaliser cut short tokens out of track titles** — any title
  containing a bare alphanumeric suffix such as "P5" lost it before matching
  duplicates.
- **A failed preview write no longer reads as a layout change.** The preview suite
  writes images instead of comparing them, and a full disk is now reported as a
  disk error.
