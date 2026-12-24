# Color combinations

Colors that Samir likes together. Use them as candidates when a new project needs
a palette, or when a brief asks for color ideas. They are not defaults: an existing
project keeps its own colors, and a new one can choose something else.

Propose the combinations that fit the subject and audience, shown with real
content, and let Samir pick. A combination is a starting point: add the neutrals,
text colors, and status colors the interface needs, then record the result in
`DESIGN.md`.

Contrast is the WCAG ratio between the two colors of a pair. Normal text needs
4.5:1; large text and the parts that identify a control need 3:1. Below 3:1, use
the pair only as separate areas, with text in another color. Measure again after
any adjustment.

## Everyday

Restrained enough to carry most of an interface. None saved yet.

## Bold

Strong pairs for public pages, brand moments, covers, and illustrations. In a
working tool, let one color dominate and keep the other as an accent.

| Pair | Colors | Contrast | Notes |
| --- | --- | --- | --- |
| Lime green and midnight blue | `#8AFF00` `oklch(0.895 0.260 135)`, `#031844` `oklch(0.226 0.088 262)` | 13.45:1 | Text works both ways. Lime is unreadable on white (1.28:1). |
| Royal purple and banana yellow | `#52279B` `oklch(0.403 0.175 294)`, `#FEDC36` `oklch(0.897 0.172 97)` | 7.31:1 | Text works both ways. Yellow is unreadable on white (1.35:1). |
| Olive moss and berry wine | `#A1AA68` `oklch(0.715 0.089 115)`, `#731235` `oklch(0.368 0.132 6)` | 4.53:1 | Barely passes for normal text, so any lightness change can break it. |
| Reef teal and rust orange | `#1F978F` `oklch(0.613 0.100 188)`, `#DE4304` `oklch(0.603 0.200 37)` | 1.20:1 | Never text or an icon of one on the other: their lightness is almost equal. Black text passes on both, white only when large. |
| Pale blue and cocoa brown | `#8AADD3` `oklch(0.735 0.067 251)`, `#2C1616` `oklch(0.231 0.036 20)` | 7.30:1 | Text works both ways. The quietest of the group. |

Source: [All in Motion, "Colour combos that are bold but not loud"](https://www.instagram.com/p/DdJadwJjeVq).

## Adding a combination

Put it under Everyday or Bold with its hex values as published, their OKLCH
equivalents, the measured contrast, what the pair cannot do, and the source link.
Read hex values from the full-size image, not from a thumbnail or a color picker
on a photo. For three or more colors, record the contrast of each pair meant to
carry text.
