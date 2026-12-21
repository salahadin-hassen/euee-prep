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

That is the only decorative idea. Everything around it is quiet: a warm page,
white cards with a hairline border, no shadows and no gradients.

## Color (`AppColors`)

| Token | Hex | Used for |
|---|---|---|
| `colorPrimary` | #142A4E navy | Headings, main buttons, the one navy card on Home |
| `colorSecondary` | #1C4E9C blue | Selection, links, progress |
| `colorTint` | #E8EEF9 | Behind a selected option or an icon |
| `colorAccent` | #E5A33B gold | Flagged and saved questions, the next question |
| `colorBackground` | #F6F3EC | Every page |
| `colorSurface` | #FFFFFF | Cards |
| `colorBorder` | #E4DED2 | Card edges, dividers |
| `colorSuccess` / `colorError` | #1F7A4D / #B3352B | A right / a wrong answer, and nothing else |
| `colorTextPrimary` / `colorTextSecondary` | #18233A / #596275 | Text |
| `colorOutline` | #8C94A3 | Empty bubbles, chevrons |

Each subject has an accent and a rounded Material icon (`SubjectPalette`),
used only on its icon tile and progress bars, never on text.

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
| `StatusMessage`, `AsyncView`, `CardListSkeleton` | Empty, loading and failed states, always with a next step |
| `AppBottomNav` | Home, Subjects, Progress, Settings |

## Behaviour

* A paper is one page that scrolls from its first question to its last, in
  practice and in a timed exam alike. Each question is a white sheet with
  its number printed large in the reading face.
* The navy header names the paper, holds the clock and draws the whole paper
  as the answer strip: one mark per question (white answered, green right,
  red wrong, gold flagged). Dragging along it jumps to a question; tapping it
  opens the question list, which filters to blank, flagged or wrong ones.
* The bar at the bottom steps to the previous or next question, counts the
  answers and finishes or hands in.
* Practice: tapping an option shows "Check answer" under it; the answer and
  explanation then open in place, the sheet's edge turns green or red and the
  other options fade back.
* Exam: tapping again or "Clear answer" takes an answer back; "Flag" marks a
  question for later. The clock turns gold in the last tenth of the time and
  red in the last five minutes; it and a draft of the answers survive the app
  being closed.
* Motion only answers the student: a bubble filling, the list following an
  explanation. It is skipped when the phone asks for reduced motion.
* Every screen is checked at 320×640 and at 160% text by
  `tool/screenshots/run.sh`.
