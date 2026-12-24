# Components

Defaults for specific components. Read only the sections for the components in
scope. They follow the same override rule as every other default in this skill.
Motion described here applies to projects whose `DESIGN.md` allows it; see
[Visual decisions](visual.md#motion-supports-continuity).

## Tabs

Slide the active indicator to the new tab, animating position and width together.
Swap the panel at once: do not fade it out, pause, and fade the next one in. A
tab change made from the keyboard is instant, indicator included.

Keep what sits below the panel from jumping when panels differ in height. Reserve
a minimum height rather than a fixed one that clips longer content.

Follow the APG tabs pattern: arrow keys move between tabs, Home and End reach the
first and last, and Tab leaves the strip for the panel. Draw the focus ring so it
cannot be mistaken for the active tab, with a different color from the indicator.

When the tabs do not fit, keep them on one line and scroll sideways. Do not wrap
them onto a second row. Show that more exist with an edge fade, and add arrow
buttons for pointer users. Scroll the active tab into view.

On a phone, do not shrink the desktop strip. A few short labels become a segmented
control. When they do not fit, use a picker that shows the current section and
opens the full list, such as a bottom sheet. Decide by whether the labels fit at
a readable size in the longest supported language, not by a fixed count.

## Modals

Opening a modal must not move the page behind it. On the web:

- Stop the page from scrolling while the modal is open, with `overflow: hidden`
  on the root element.
- Compensate for the scrollbar that disappears. Either pad the page by
  `innerWidth - documentElement.clientWidth`, measured before locking, or set
  `scrollbar-gutter: stable` on the root. Padding does not reach `position: fixed`
  elements, so a fixed header needs the same offset. The gutter stays reserved on
  pages that do not scroll.
- Put `overscroll-behavior: contain` on the modal's scrolling region, so reaching
  its end does not scroll the page.
- Where iOS Safari still scrolls the page, pin the body with `position: fixed` at
  minus the current scroll offset, and restore that offset on close.

Check whether the project's dialog primitive already does this before adding it.
Test with classic, always-visible scrollbars: overlay scrollbars hide the jump.
Focus and dismissal follow [Accessibility](accessibility.md) and [UX](ux.md).

## Carousels and scrolling strips

Fade the edge with a mask only on the side that has more content. A permanent fade
on both sides dims the first item at rest and suggests content that is not there.
The fade is a visual cue and does not replace a keyboard path or visible controls.

## Skeletons

Use a skeleton when the shape of the content is known, and match the real layout
so nothing moves when it arrives. The shimmer can reveal the content as it passes
instead of a hard swap, provided the reveal starts when the data arrives and never
holds it back. A skeleton must end: on failure, replace it with the error and a
retry.

## Buttons that hold or report progress

Choose these case by case; neither is the default.

Hold to confirm suits an irreversible action that a dialog would interrupt too
often. State the consequence next to it, fill the button while it is held, and
drain it back on an early release. Holding cannot be the only way: a keyboard,
switch, or screen reader user needs another path, such as a confirmation dialog on
a plain activation. Do not use it for actions with external effects, which need
the confirmation described in [UX](ux.md#protect-consequential-actions).

A button can become the progress bar of the action it started when that action has
real, measurable progress. Keep the same element, footprint, and focus, expose the
progress to assistive technology, and return to the button at the end or on
failure. Without a real percentage, use a pending label instead.

## Cards, lists, and reordering

A card that opens in place grows from where it is, so the person keeps their
position in the list.

When rows change order, move each one to its new place rather than redrawing the
list. This suits short lists reordered by the person. On long or constantly
updating lists, reorder instantly. Focus follows its row.

While something is dragged, move the other items aside to show where it will land.
Provide the non-drag path required by [Accessibility](accessibility.md).

Undoing a deletion returns the item to the position it left, not to the end of the
list. Where motion is allowed, show it leaving and coming back.
