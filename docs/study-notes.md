# Study notes

Decision 050. Status: implemented and tested locally. The migration is not applied and the server code is not deployed, so no student can download notes yet. The free units work without either.

## Guides

English and SAT follow no textbook, so each has one skill guide instead of a note per grade. It is stored as grade 0 (`SubjectNotes.guide`) and its units are shown as parts. Part 1 is free. The exam guide (`exam-0.json`) is stored the same way, is free as a whole, and needs no download. Its facts carry the month they were checked: **check them again before each exam year.**

## What is free

The first unit of each grade in every subject, part 1 of a guide, the exam guide, and all of Grade 12 in Mathematics, Physics and Geography (Decision 060). The list is `free` in the private repository's `notes/catalog.json`; after changing it run `tools/notes.py app <this folder>`. `maps` in the same file opens the mind maps of every grade of a subject. The text of a free unit ships in the app but is never committed here (Decision 061).

## Mind maps

Decision 051. A subject's mind maps travel inside its notes: each unit may hold `map` (topics with their facts) and `asked` (its past questions). The format number stays 1, because an app that knows no maps ignores both. So maps share the notes' download, unlock, version and free units, and the server needs no change. A map that is locked shows only its title and count.

- `MindMapScreen` (More, Mind maps) shows one grade. `MindMapLayout` places the boxes and `MindMapView` draws and moves them.
- A topic lists its questions by pack id and number, so "Practise" opens exactly those that are on the phone. `mind_map_test.dart` checks the counts of every unit against `assets/chapters/chapters.json`: after adding a paper, sort its questions into the maps too.
- The map is only the map: no "Test myself", no "Open all". The student drags, zooms, opens branches and taps a box for its explanation.

All seven subjects have maps.

## Flashcards

Decision 052. Cards travel inside the notes as well: a unit may hold `cards` and `card_count`, and a locked unit shows only the count. Each card belongs to a topic of the unit's mind map, which gives it its past questions and its note section.

- A card is turned over to see its answer, and that is all: no choices and no "I knew it" buttons. A card counts as seen once the student goes on to the next.
- `card_deck.dart` holds the rules: a card returns after 1, 3, 7, 14 and then every 30 days. A round has up to 20 cards, at most 12 of them for review while there are new ones. Topics whose past questions the student last got wrong come first, then the most asked ones.
- `cardMarksProvider` keeps `[due day, gap]` in the settings table as `flashcards_<subject>`, by grade, unit and question. Rewording a question makes it a new card.
- The older `flashcards_screen.dart` is a mock-up with invented data that nothing opens.

All nine subjects have flashcards. English and SAT are guides without mind maps, so their cards are listed by part and sit under the titles of the guide's sections.

## Where things are

| What | Where |
|---|---|
| Source text of every note, and the tool that builds it | the private content repository, `notes/` and `tools/notes.py` |
| Titles and counts of every unit | `assets/notes/<subject>-<grade>.json`, written by `tools/notes.py app` |
| Text of the free units and maps | `assets/trial/<subject>-<grade>.json`, written by the same command and ignored by git |
| Paid notes | `notes/<subject>/<version>.zip` in the private `published-papers` bucket |
| List of versions | table `note_packs` (migration `20261226000000_note_packs.sql`) |
| Notes on the phone | `notes/<subject>.sealed` in the app's private folder |

## Server

- `GET /api/notes` lists the newest version of each subject with its size. It holds no links and no text.
- `GET /api/notes/{subject}/{version}/download` needs a bearer token of an account with `all_papers_lifetime`: 401 without a sign-in, 403 without the unlock, otherwise a 302 to a 60-second signed URL. It uses the download log and limits of the papers, as `notes-<subject>`.
- The admin site (Content) publishes a ZIP. It refuses a version that is not newer than the last, a file the app could not show, and the free sample. A published version cannot be edited.

## App

- `subjectNotesProvider` gives the free units, plus the downloaded notes while the account has the unlock. After a refund the download stays on the phone but does not open.
- A download replaces the old notes only after the new file has been read through. A changed file, or one copied from another phone, counts as not downloaded.
- A student with the unlock can still read what the screen shows. The sealing stops copying the file, not copying the text; see `docs/content-protection-offline.md`.

## Before students can download

1. A subject teacher checks the notes.
2. The founder approves applying the migration and deploying the studio.
3. An administrator uploads the ZIP on the admin site, under Content.
