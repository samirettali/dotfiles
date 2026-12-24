# The shared design skill

`design` lives in [`home/packages/ai/skills/design`](../../home/packages/ai/skills/design/SKILL.md).
The shared registry installs it for every configured agent, not as a dotfiles-local skill. It replaces
`frontend-design`, `hallmark`, and the seven `better-*` skills.

## Ownership

The skill owns UX principles, the design process, verification, and a set of
defaults. Each project owns its style and interaction conventions in `DESIGN.md`.
Samir chose one self-contained entry point on 2026-09-05.

Since 2026-12-24 the skill also carries visual defaults with numbers, such as a
heading at least 1.5 times its body text. Samir's rule is that every guideline
applies by default, and a project skips one by recording the override and its
reason in `DESIGN.md`. Before that, the skill left all such values to the project.

Fonts, palettes, radii, density, page families, and exact motion timings still
belong to the project. So does how much an interface moves, down to a market
terminal that only flashes a price that changed.
Numeric accessibility requirements are different from visual defaults: a project
can override the second, never the first.

`references/palettes.md` collects color combinations Samir likes, grouped as
everyday or bold. They are candidates for new projects, not a shared palette.

The skill holds the rules, because they apply to native apps too, and
`@samirettali/ui` implements them for React. The skill links the library and does
not list its components, and a site's `package.json` is the only record that it
uses the library: a list in either place would go stale. The three motion levels
are the library's.

The skill needs no runtime, network request, external skill, theme catalog, or
project log. References live beside the entry point and load by task.

A locked design can contain a measured failure. Report it without silently
rewriting the system or pretending documentation makes it compliant. Ask before
changing a locked decision or sweeping existing components after adding a rule.

## Sources and deliberate omissions

The text synthesizes principles in original wording rather than concatenating
upstream prompts. These are the inspected snapshots, not runtime dependencies.

| Source | What informed this skill | What stayed out |
| --- | --- | --- |
| [Anthropic frontend-design](https://github.com/anthropics/skills/tree/41bbe19d1a1a7eaab5e7bb9050a417e5c6cffc8f/skills/frontend-design) | Brief-led direction, restraint, copy, rendered critique | Mandatory distinctiveness and lists of unfashionable styles |
| [Impeccable](https://github.com/pbakaus/impeccable/tree/0ac0b6866f8e912bf0ff50070844f1284c8d359c/.agents/skills/impeccable) | Different goals for task, reading, and public surfaces; bounded verification | Binary launcher, hooks, mandatory project artifacts, absolute visual bans |
| [Jakub Krehel's skills](https://github.com/jakubkrehel/skills/tree/267330e1adfc66a718fb65fa6918c1f06d0a689e/skills) | Evidence-based review, accessibility, semantic tokens, layout and interaction checks | Mandatory animation values, font restrictions, universal submit policy |
| [Interface Design](https://github.com/Dammyjay93/interface-design/tree/2f9be3206855bcb2d1d0af262c8bae25cba6658d/.claude/skills/interface-design) | Reuse controls, preserve state behavior, inspect product context | A signature for every product, per-component design monologues |
| [Hallmark](https://github.com/Nutlope/hallmark/tree/13ac0ec7e148655948100b6396439e481361d690/skills/hallmark) | Preserve existing systems, plan structure, use honest content | Theme rotation, stamps, logs, global overflow clipping, eight states everywhere |
| [Taste-skill](https://github.com/Leonxlnx/taste-skill/tree/ccbc15639c97057cbfcf32ecebc38ef716e4bb37/skills/taste-skill) | Separate refinement from overhaul, verify motion and assets | Style dials, prescribed stack, mandatory dark mode, punctuation bans |
| [UI/UX Pro Max](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill/tree/f3ac195224eac1eb0dfe1a3059c2a6add78ffbe3/.claude/skills/ui-ux-pro-max) | Prioritize usability, identify the actual platform, load focused guidance | Search runtime, style database, generated design systems |
| [Emil Kowalski's skills](https://github.com/emilkowalski/skill/tree/d23d7f88a2e21c9e4b1418c7abe420f5c1052ba7/skills/emil-design-eng) | Animate by frequency and purpose, easing by direction, press feedback, near-visible entrances, origin-aware popovers, reduced motion keeps feedback | Course advertisement, mandatory review table, fixed curves and durations, Swift, Expo, Sonner and library picks |
| [UX Patterns' border-radius reel](https://www.instagram.com/reel/Dcx__07t8e5/) | Project-scale radii, concentric nested corners, outer rings, flush edges, clipped images | The reel's example values and universal rounding prescription |
| [Charles Liu's design hacks reel](https://www.instagram.com/reels/DfxOhZmyLXz/) | OKLCH palettes and gradients, alpha borders, edge fades, lighter dark surfaces, `dvh` | Blurred icon swaps, `mix-blend-mode: multiply` on product photos, which darkens them on dark themes |
| [UX Patterns' tabs reel](https://www.instagram.com/reels/Df7I0PAFchJ/) | Sliding indicator, one scrolling row, keyboard map, distinct focus ring, mobile alternatives, steady height | The fade with an 80 ms pause, which delays a ready panel, and the fixed limit of five tabs |
| [UX Patterns' contrast reel](https://www.instagram.com/reels/Dgm6VMol632/) | Same or clearly different, with its numbers | The 15-point gap on elevation steps and state tints, which the elevation rule needs closer |
| [Shiv's five rules reel](https://www.instagram.com/reels/DgnCFaVy5Zi/) | Multiples of 4, three-layer shadows, dark elevation, 60/30/10 as a rough check | Example values |
| [Shiv's 13 microinteractions reel](https://www.instagram.com/reels/DgsEoveSQFd/) | Sliding tabs, counting numbers, growing cards, icon morphing, slide direction, animated sorting, live drag, undo in place | Magnetic buttons, mouse spotlight, labels shown only on hover or focus, counting on live figures |
| [David Feldman's transitions reel](https://www.instagram.com/reels/Dg_YniKNg2k/) | Hold to confirm and button to progress case by case, skeleton handoff | Toggle squash, magnetic button, leading-edge tab glide, search expand, velocity tilt, liquid heart |
| [Ctrl V Code's modal reel](https://www.instagram.com/reels/DgtsoFSh_rj/) | Scroll lock, scrollbar compensation, overscroll containment, iOS fallback | Nothing |
| [All in Motion's colour combos post](https://www.instagram.com/p/DdJadwJjeVq) | Five bold pairs, with measured contrast | Its cover and closing slide, which give no color values |

Two more reels added no rule: [perceived speed](https://www.instagram.com/reels/Dg-TRrYzdD_/)
was already covered, with stricter conditions on optimistic updates, and
[20 design words](https://www.instagram.com/reels/DgvHJZ9Budk/) is a glossary.

Accessibility thresholds follow [WCAG 2.2](https://www.w3.org/TR/WCAG22/) rather
than informal upstream summaries. In particular, 44px is not the universal AA
target minimum, and 18px regular text is not WCAG large text.

## Lessons from the projects

Read on 2026-09-05:

- [Sottocasa design decisions](https://github.com/samirettali/sottocasa/blob/f3d7bdc/design.md)
  contributes actionable hierarchy, recognizable controls, confirmation for
  external effects, stable popup steps, and evidence from rejected experiments.
- [Sottotesto design decisions](https://github.com/samirettali/sottotesto/blob/9afcc72/design.md)
  contributes continuity across asynchronous states, nonduplicated feedback,
  recoverable errors, content-first disclosure, and measured accessibility gaps.

Their styles deliberately disagree. Sottocasa uses square, bordered controls and
an editorial ledger. Sottotesto uses a neutral reading surface with quieter
navigation. The skill preserves both rather than averaging their tokens.

Their implementation choices are examples, not universal rules. Sottotesto's
persistent request button teaches continuity, not a ban on unmounting elements.
Sottocasa disables submit until a form is valid, which the skill no longer
recommends; that stays its convention until it is migrated.

## Review cases for future edits

These are behavioral acceptance cases, not claims of a generation benchmark.
Use them to check whether new guidance accidentally imposes a style or broadens
scope. A model-based evaluation must report its prompts, model, and actual output.

| Request | Expected behavior |
| --- | --- |
| Fix Sottocasa's booking picker | Reuse the themed picker and square controls; do not migrate to native styling |
| Improve Sottotesto's reading view | Preserve its palette and typography; do not add display fonts, cards, or a hero |
| Review Sottotesto's faint text | Report measured failures; ask before changing locked tokens; never claim the documented exception passes |
| Add an input to a form with disabled submits | Follow the form's convention and verify server validation; report the disabled submit and ask before migrating |
| Retry a failed reading request | Keep useful state and focus; do not offer retries for a known permanent failure |
| Confirm a booking that sends a message | Do not call Undo equivalent to preventing the outgoing notification |
| Review a narrow screen without a browser | Report source findings and mark rendered behavior unverified |
| Change one button label | No brand interview, new token architecture, or whole-project cleanup |
| Build a new product with no visual brief | Resolve audience and task; agree project-specific style and how much the interface moves, rather than choosing a shared theme |
| Review a project whose `DESIGN.md` records 5-point gray steps and why | Respect the override; still report any contrast failure it causes |
| Review 18px headings over 16px text with no recorded reason | Report the near miss; offer to fix it or record an override |
| Bring a project up to date with the skill | Apply the new defaults, keep recorded overrides, and list what changed |
| Add a collapsible sidebar to a project whose motion level is none | No transition; keep existing informational feedback such as a price flash |
| Add a menu to a site that depends on `@samirettali/ui` | Use the library's menu; fix a missing behavior in the library |
| Add a menu to a site without it | Use the site's own components; do not add the library unasked |
| Add a native settings screen | Use native controls and platform accessibility; do not impose HTML, ARIA, or CSS sizing |
