# EUEE Prep — Design System

The app has one look, built in `lib/core/design/`. Screens use the tokens and
widgets there and never write colors, sizes or fonts of their own
(Decision 018). Decision 041 records why it looks the way it does.

## The idea

The app is built around the thing every EUEE candidate knows: **the answer
sheet**. Options are lettered bubbles that fill in when chosen. The question
list is a sheet of numbered bubbles. Home shows a paper in progress as a
small sheet of dots, and results are the sheet marked: green for right, a
hollow red ring for wrong, grey for blank. A missed answer can be told from a
right one by its shape as well as its color.

That is the only decorative idea. Everything around it is quiet: a snow white page,
white cards with a hairline border, no shadows and no gradients.

## Color (`AppColors`)

| Token | Hex | Used for |
|---|---|---|
| `colorPrimary` | #142A4E navy | Headings, main buttons, the one navy card on Home |
| `colorSecondary` | #1C4E9C blue | Selection, links, progress |
| `colorTint` | #CFDFF9 | Behind a selected option or an icon |
| `colorAccent` | #E5A33B gold | Flagged and saved questions, the next question |
| `colorBackground` | #F8FAFC | Every page |
| `colorSurface` | #FFFFFF | Cards |
| `colorBorder` | #D0D8E5 | Card edges, dividers |
| `colorSuccess` / `colorError` | #1B7046 / #B3352B | A right / a wrong answer, and nothing else |
| `colorTextPrimary` / `colorTextSecondary` | #18233A / #596275 | Text |
| `colorOutline` | #8C94A3 | Empty bubbles, chevrons |

Each subject has an accent (`SubjectPalette`), used on progress bars and year
tiles, never on text, and a 3D picture (`SubjectIconTile`,
`assets/subjects/`). The nine pictures were made as one set with an image
generator, so a new subject's picture should match their light, angle and navy
and gold details. They stand on the card without a tile, turn grey when the
subject is locked, and get a white tile on navy.

## Type (`AppTypography`)

* **Hanken Grotesk** for the interface.
* **STIX Two Text** for what students read: questions (`typeQuestion`, 19),
  passages, options and explanations (`typeReading`, 17). It was made for
  science publishing and has the symbols the papers use.

Both are bundled in `assets/fonts` under the SIL Open Font License, and their
licences appear under Settings, Licences. Characters neither font has fall
back to the phone's own fonts.

Sizes: display 30, headings 24/20/17, body 15, caption 13. Counts and timers
use tabular figures so they don't jiggle. Copy is sentence case; no
all-capital labels.

## Space and shape

Spacing steps 4, 8, 12, 16, 24, 32, 48; screens have a 20 margin. The bigger
the surface, the rounder: buttons and icon tiles 12, cards and options 16,
the navy card and sheets 20, bubbles round.

## Pieces (`lib/core/design/widgets/`)

| Widget | What it is |
|---|---|
| `AppButton` | primary, secondary, tonal, text, destructive, onDark; `isCompact` inside rows |
| `AppCard`, `AppListCard`, `AppListRow`, `AppIconBadge` | White surfaces and the rows on them |
| `PageTitle`, `SectionTitle` | Tab titles and group titles |
| `AnswerBubble`, `AnswerSheetGrid`, `AnswerSheetMap` | The answer sheet in its three sizes |
| `UnitListCard`, `GradeBadge` (in `features/subjects`) | Textbook units: the grade in a circle, darker blue the higher the grade, then unit, title, count and progress |
| `NoteView`, `NoteText` (in `features/subjects`) | A unit's study note in `typeNote` (Hanken 17/1.6, real bold): short paragraphs, labelled formulas on pale blue, white example cards ending in an answer strip, tables, term cards, one gold card for what the exam asks, "Watch out" cards for mistakes that cost marks, a "Know these by heart" box, and questions whose answer shows on a tap. A progress line, a contents list and four text sizes come with the page |
| `StatusMessage`, `AsyncView`, `CardListSkeleton` | Empty, loading and failed states, always with a next step |
| `AppHeader`, `HeaderPage`, `AppMenu` | The navy band on every tab and screen: menu (three bars) or back, title, subtitle; `AppMenu` opens the side menu. The four tabs share `AppHeader.tab`: only "EUEE Prep", since the bottom bar names the tab |
| `AppBottomNav` | Home, Subjects, Progress, More; the tinted pill slides to the chosen tab. Tabs swap at once with a solid header; only the content under it settles up (`TabRise`). Never fade a whole tab: the page shows through the navy header as a white flash |

## Behaviour

* A paper is one page that scrolls from its first question to its last, in
  practice and in a timed exam alike. Each question is a white card: its
  number in bold over a coloured rule (blue, gold when flagged, green or red
  once marked), the question, then the options as full-width radio rows. The
  chosen row is tinted across the card.
* The navy header shows the paper's name, then one small line: the clock and
  where the student is (and how many are answered while no clock is shown).
  The clock is caption-sized so it does not pull the eye off the question. The header has
  three actions: show or hide the clock, hand in or finish (the check mark),
  and the question list, which jumps anywhere and filters to blank, flagged
  or wrong questions.
* Practice: tapping an option shows "Check answer" under it; the answer and
  explanation then open in place and the other options fade back.
* Exam: tapping again or "Clear answer" takes an answer back; "Flag" marks a
  question for later. The clock turns gold in the last tenth of the time and
  red in the last five minutes; it and a draft of the answers survive the app
  being closed.
* Motion only answers the student: a bubble filling, the list following an
  explanation. It is skipped when the phone asks for reduced motion.
* Every screen is checked at 320×640 and at 160% text by
  `tool/screenshots/run.sh`.
