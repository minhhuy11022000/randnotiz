# Randnotiz: Palette Options

Nov 4, 2026 · @Dylan Dang

## Overview

Two palettes are proposed for Randnotiz, the German journaling app. Both aim for a calm, friendly tone with pastel colours, moderate corner radius, and no alarm red for corrections. Palette A uses a dusty blue accent. Palette B uses a butter yellow accent. Both meet WCAG AA contrast for the main text pairs.

## Palette A: dusty blue

A quiet, focused feel, like a personal notebook. Good for long writing sessions.

| Role | Colour | Note |
| --- | --- | --- |
| Background | #FBF9F4 | Warm cream |
| Surface (cards, input) | #F0EDE5 | Slightly darker than background |
| Primary text | #2F3A46 | 11.0:1 on background |
| Secondary text | #5B6670 | 5.0:1 on surface |
| Primary accent (Save) | #3F6F9C | White label at 5.3:1 |
| Correction highlight | #FCE7A1 | Soft yellow, not red |

Dark mode: background #1E2630, accent #7FA7CC.

The pale yellow highlight does not compete with the blue button, so the two can share a screen.

## Palette B: butter yellow

A warm, friendly feel. Closer to the "encouraging" tone, but needs restraint so yellow does not feel bright.

| Role | Colour | Note |
| --- | --- | --- |
| Background | #FFFBF2 | Warm ivory |
| Surface (cards, input) | #F5F1E4 | Slightly darker than background |
| Primary text | #2E2A1F | 13.9:1 on background |
| Secondary text | #6B6353 | 5.3:1 on surface |
| Primary accent (Save) | #F4D35E | Dark label at 9.8:1 |
| Links and details | #2F5F8A | Blue keeps links readable |
| Correction highlight | #CFE3F5 | Soft blue, not red |

Dark mode: background #262217, accent #D9BE64.

If yellow is used for both the Save button and the correction highlight, users may confuse action with error. Use blue for corrections in this palette.

## Contrast results

Ratios are WCAG 2.x contrast ratios. AA requires 4.5:1 for body text.

| Text on background | Ratio | Result |
| --- | --- | --- |
| A: primary text on background | 11.0:1 | Pass |
| A: white label on blue button | 5.3:1 | Pass |
| A: primary text on correction highlight | 9.4:1 | Pass |
| A: secondary text on surface | 5.0:1 | Pass |
| B: primary text on background | 13.9:1 | Pass |
| B: dark label on yellow button | 9.8:1 | Pass |
| B: primary text on correction highlight | 10.5:1 | Pass |
| B: secondary text on surface | 5.3:1 | Pass |
| B: blue link on background | 6.5:1 | Pass |

Dark mode colours have not been measured yet. Check them before use.

## Recommendation

Choose Palette A if the app should feel quiet and focused. Choose Palette B if it should feel warm and encouraging.

A blended option is also possible: keep the dusty blue accent from Palette A for buttons, and use the soft yellow from Palette A for correction highlights. This keeps the warmth without the risk of confusing action and error.

Open question: which feeling fits your users best?

## Next steps

- [ ] Choose Palette A, Palette B, or the blended option
- [ ] Measure dark mode contrast for the chosen palette
- [ ] Update section 1.2 and the design system prompt in randnotiz-screens.md
- [ ] Run the design system prompt in Stitch and check the result against the checklist in section 5
