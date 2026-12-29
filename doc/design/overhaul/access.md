# Serving everyone

What kept people from using the map, ranked by how much of it they lost, and
what was done. The guide for apps is [For everyone](../../guides/access.md).

How it was found: Flutter's semantics tree in widget tests, Chrome's
accessibility tree over a web build, and the engine's source for TalkBack and
VoiceOver. No screen reader, phone or switch was tried.

| | Who | What was wrong | Now |
| --- | --- | --- | --- |
| 1 | screen reader in a browser | The map was a slider from 1 to 1: Flutter gives a slider its range from the next and the previous value, and there were none, so it could not zoom (measured) | It says the zoom, the next and the last |
| 2 | screen reader, keyboard | Points, lines and areas of the app were not in the tree at all, though they take taps (measured) | Each one in view with a name can be found and tapped, the 40 nearest the middle |
| 3 | keyboard | Tab passed every marker by (measured) | Markers in view are stops with a ring; those out of view are not |
| 4 | screen reader | Nothing said what the map shows, and it could only be zoomed | The places in view are its value, and are said after the user's own move; four actions move it |
| 5 | low vision, in a browser | Control and plus zoomed the map and not the page (measured) | Left to the browser, with command and alt |
| 6 | motion sickness, on an iPhone | Reduce Motion was not heard: Flutter tells of it apart from `disableAnimations` (read) | Flights and glides jump |
| 7 | whoever cannot pinch | No control zoomed | `VmapZoomButtons`, 48 pixels each |
| 8 | keyboard | No sign that the map had the focus, no way to tap a place, arrows taken from text fields on the map and from remote controls | A ring, a cross in the middle for Enter, and the arrows left alone there |
| 9 | right to left | The distance was laid out right to left whatever its letters, the credit stood where the scale bar goes and its marks changed sides, all words were English | Text goes by its own direction, the credit to the end of the line, words and digits by the locale |
| 10 | screen reader | The map's name ran on into the credit and markers' texts; the user's place was not told | Each by itself |
| 11 | low vision | Lesser names stood at 5.0 to 1 against their outline and 4.4 against the land | 6.0 and 5.2; with high contrast 7, and road edges at 3 |
| 12 | colour blind | An old position differed from a fresh one, and the compass's north from its south, mostly by hue | An old one is a ring, and the south is paler |

## Decisions

- **Features are found as markers that draw nothing**, in a layer that lets
  pointers through. They are read once the map rests, and only while semantics
  are on or the keyboard is on the map. With 10,000 points in view one reading
  takes about a third of a second in test mode, 30 to 60 ms of it on the UI
  thread in one piece, so a map under a finger or a mouse does without.
- **No scroll actions.** They would turn the map into a scroll view on iOS, which
  is no longer a slider there. Named actions do the same on Android and iOS; a
  browser has none, and there the arrow keys move the map.
- **On the web the map has no tap of its own in the tree.** A browser gives every
  click on such an element to its middle.
- **Words are in the package**, not asked of each app. `VmapWords.delegate`
  replaces them through Flutter's own localizations.
- **High contrast and bold text change only the built in style.** What another
  style's colours mean is not known.

## Cost

Building a page again with 500 markers that take taps took 51 ms, from 25 ms; the
first build about 200 ms, from 120 ms; a moving frame is unchanged at 18 ms (test
mode on Linux, not a release build).

## Not checked

- TalkBack, VoiceOver, Voice Control, Switch Access and NVDA themselves.
- The Kurdish, Arabic, Persian and Turkish words, by someone who speaks them.
- Names on the map carry no language for the screen reader's voice.
- Water against land by day is 1.6 to 1 also with high contrast.
- Markers of `vmap_flutter_map` are flutter_map's own.
