---
name: design
description: Design, build, refine, and review interfaces across web and native apps. Use for UI/UX work on screens, components, forms, navigation, reading experiences, and public sites; for accessibility, typography, color, layout, motion, and interface copy. Applies shared defaults that each project's DESIGN.md can override with a reason.
---

# Design

Help someone complete a task, understand content, or make a decision. Visual
choices serve that purpose; novelty is not a requirement.

This skill owns the process, the UX checks, and a set of defaults. The project's
`DESIGN.md` owns its visual identity and interaction conventions. There is no
default palette, font pairing, radius, page template, animation curve, or
preferred framework.

## Defaults and overrides

The rules in the references, numbers included, are guidelines that apply by
default. A project can skip any of them by recording an override in its
`DESIGN.md`, under a "Design overrides" heading: the rule, what the project does
instead, and why. For example: "Grays step by 5 points of lightness instead of
15, because the monochrome look depends on faint layers."

- Respect a recorded override and do not report it as a defect.
- Do not skip a rule silently. When a new design needs an exception, propose the
  override and its reason.
- When existing work departs from a default and nothing records why, report it
  rather than assuming either a mistake or an intention.
- An override cannot make an accessibility failure compliant.

## Establish the boundary

1. Read the project's instructions and `DESIGN.md`. Inspect nearby components,
   tokens, copy, and the rendered surface when available.
2. Identify the person, their immediate goal, and the requested surface: a task,
   reading, or a decision. One product can need all three.
3. Separate a new design, a refinement, and a review. Missing design
   documentation does not make an existing interface a blank canvas.

Ask one focused question when missing context would materially change the work.
For a small component change, inspect its surroundings instead of reopening the
whole brand.

- **Refinement preserves the system**: its components, vocabulary, navigation,
  and supported platforms. A redesign does not authorize deleting routes,
  changing business behavior, rewriting factual copy, or replacing the stack.
- **Review is read-only** unless implementation was also requested. A request
  to fix one component does not authorize an audit of every other component.

## Read the relevant references

Resolve these paths relative to this skill, not the project:

| Work | Read |
| --- | --- |
| Flows, controls, states, navigation, forms, or interface copy | [UX](references/ux.md) |
| Keyboard, assistive technology, contrast, targets, or text resizing | [Accessibility](references/accessibility.md) |
| Visual direction, typography, color, layout, responsiveness, or motion | [Visual decisions](references/visual.md) |
| Tabs, modals, carousels, skeletons, hold or progress buttons, cards, or reorderable lists | [Components](references/components.md) |
| Choosing colors for a new project, or saving a combination | [Color combinations](references/palettes.md) |
| Reviewing or verifying an implementation | [Verification](references/verification.md) |

A new screen or whole-flow review needs all of them except Color combinations,
with only the sections of Components that apply. A focused change needs only its relevant references and
verification. If a reference cannot be read, name
the gap rather than claiming its checks passed.

## The shared React library

[`@samirettali/ui`](https://github.com/samirettali/ui), checked out in
`~/dev/ui`, has the behavior of Samir's React components and no look. This skill
says what a component should do and why, the library does it, and the project's
`DESIGN.md` says how it looks.

- **A new React site of Samir's starts with it.** Its `docs/adoption.md` says how
  to install it.
- **A site whose `package.json` has it** takes its components from there, instead
  of writing its own. A behavior that is missing or wrong is fixed in the library,
  not in the site.
- **A site without it** keeps its own components. Moving it to the library is
  Samir's request to make.

When a rule of this skill changes and the library implements it, open an issue in
the library.

## Decide the experience before its appearance

Sketch the shortest complete path through the task, with the states and exits
that can actually occur. Show what matters through order, grouping, and emphasis
before adding badges or chrome. Preserve recognizable controls and platform
behavior. Feedback must not erase the control, move the target, or discard the
user's work.

For a consequential flow, show a compact sketch before building. For a routine
edit, use the established pattern without ceremony.

## Choose style per project

- **Existing system**: apply its decisions, including choices this skill's
  sources would dislike. Check their usability, not their fashion.
- **New system**: derive a direction from the subject, audience, content, and
  supplied references. Propose the composition and a small set of tokens with
  real copy and representative data. Confirm project-wide choices before
  spreading them across screens. Offer materially different examples only when
  words cannot settle the choice; do not build variants unasked.
- **Motion is a project decision.** When starting a product, ask how much its
  interface moves, and record the answer in `DESIGN.md`. See
  [Visual decisions](references/visual.md#motion-supports-continuity).
- Record an agreed new system in `DESIGN.md`: roles, component behavior,
  values, and overrides with their reasons. Link to the code that owns the tokens.
  No logs, branded stamps, theme catalogs, or token exports as a side effect.
- **A locked system can still contain a defect.** Report the evidence and
  propose a system-level correction; do not silently change the palette or call
  a documented exception compliant. Ask before changing a locked decision, and
  ask before migrating existing uses of a new shared rule. A request to bring a
  project up to date with this skill is that permission, except for its recorded
  overrides.

## Build and verify

Prefer, in order: what the platform provides, what the project provides, an
established accessible primitive. Own custom behavior only when the task
requires it. Stay in the project's stack.

Make the smallest coherent change. Verify the rendered result and the relevant
interactions per [Verification](references/verification.md). Fix observed
defects together, then check the affected states again. Stop when the scoped
work passes.

Report what changed, what you checked, and any remaining limitation, separating
measured failures from suggestions. Never claim a visual review from source
alone, or accessibility compliance from an automated audit alone.
