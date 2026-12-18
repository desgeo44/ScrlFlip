# The ScrlFlip palette

Every colour ScrlFlip uses, and what each one is for. Anything new for ScrlFlip (the app, the site, the icon, a video, an image, a post) takes its colours from here.

There are three families, and each has one job:

| Family | Job | Where |
|---|---|---|
| **Brand** | What ScrlFlip *is*: the lit crimson switch on porcelain | The icon, and the grounds, accents and type of promo material |
| **Sand** | What ScrlFlip *looks like to use*: quiet, warm neutrals | The menu, the About window, the website |
| **Signal** | A state, never a decoration | The switch that's on |

Interface and promo meet in one place: a promo that shows the app or the site (a menu, a page, the end card) draws them in Sand, exactly as they are, on a Brand ground.

---

## Brand

From the icon: a glossy crimson rocker switch, lit from inside, in a machined black bezel, set in a porcelain tile. Drawn by `Icon/make-icon.swift`.

### The lit switch: Pink to Crimson

The switch's plastic runs from Pink to Crimson, blended through OKLCh. The three middle stops are points on that blend.

| Name | Hex | Use |
|---|---|---|
| Pink | `#EC4899` | The lit end of the scale; gradients only, never a ground |
| Rose | `#E93C83` | Gradient stop |
| Raspberry | `#E6306D` | Gradient stop |
| Ruby | `#E12356` | Gradient stop |
| **Crimson** | `#DC143C` | **The brand colour.** The one accent ground in promo material (a full-screen page, a badge, a highlight). Type on it is Highlight (about 5:1). Its darker reds are Crimson darkened in OKLCh, never a new hue |

- **The gradient** (Pink → Crimson, in OKLCh) is for light and glow: the switch, a lit edge, a sweep across a title. Not for text grounds.
- **One Crimson moment per piece.** In a video, one page; on a page, one element.

### Porcelain: the light grounds

| Name | Hex | Use |
|---|---|---|
| **Highlight** | `#FDFCFA` | **The light ground of promo material**: first and last screens, the end card, image backgrounds. Type on it is Sand ink-12 and ink-11 |
| Tile | `#F2F0EB` | The tile's middle tone: a second light ground, for a page that must read as a change from Highlight |
| Base | `#EFEDE8` | The tile's flat colour: the ground under cards and windows in a promo scene |
| Shade | `#E3E0D8` | The tile's lower edge: a tinted panel or band on a light page, not a full ground |
| Well light | `#E9E6DF` | The well's lit edge; a recess or inset area |
| Well | `#D8D4CB` | The well's shadowed side; dividers and outlines on porcelain |
| Warm shadow | `#2A2216` | Shadows cast on porcelain (at low alpha, 0.1–0.4), never a fill |

### The bezel: the darks

| Name | Hex | Use |
|---|---|---|
| Side lit | `#3A3A40` | The bezel's lit top; the lightest step of a dark gradient |
| Side | `#18181B` | A raised surface on a dark ground (a card on Body) |
| **Body** | `#101012` | **The dark ground of promo material**: a page that goes dark, a dark image background. Type on it is Highlight and Sand dark ink-11 |
| Shade | `#0A0A0B` | The opening the rocker sits in; the deepest shadow |

### Markings

| Name | Hex | Use |
|---|---|---|
| Warm white | `#F6F4EF` | The "I" and "O" on the switch; marks and icons drawn on Crimson or Body |

### Graphite: the dark icon

The dark-mode icon swaps the porcelain for graphite ceramic. These are for the dark icon only; promo darks use the bezel's.

| Hex | Use |
|---|---|
| `#2E2E33` → `#202023` → `#161618` | The tile, lit from above |
| `#1F1F22` | The tile's flat colour |
| `#121214` → `#1B1B1E` | The well |

---

## Sand

Radix sand: a warm 12-step neutral, light and dark. It is the whole interface, in the app (`Ink` in `Sources/ScrlFlip/TactileMenu.swift`) and on the site (`--ink-*` in `site/style.css`), with the same values in both.

| Step | Light | Dark | Use |
|---|---|---|---|
| 1 | `#FDFDFC` | `#111110` | Text on the primary button; the panel in dark |
| 2 | `#F9F9F8` | `#191918` | **The page's ground** (light); a row's hover; raised surfaces in dark |
| 3 | `#F1F0EF` | `#222221` | Wells and fields; a row's press; controls in dark |
| 4 | `#E9E8E6` | `#2A2A28` | Fills |
| 5 | `#E2E1DE` | `#31312E` | Fills; lines in dark |
| 6 | `#DAD9D6` | `#3B3A37` | Hairlines and dividers |
| 7 | `#CFCECA` | `#494844` | The switch when off (light); outlines in dark |
| 8 | `#BCBBB5` | `#62605B` | Stronger lines |
| 9 | `#8D8D86` | `#6F6D66` | Faint text: shortcuts such as ⌘Q |
| 10 | `#82827C` | `#7C7B74` | Meta text; the focus ring |
| 11 | `#63635E` | `#B5B3AD` | Secondary text and labels |
| 12 | `#21201C` | `#EEEEEC` | Strong text; the primary button's fill |

| Also | Hex | Use |
|---|---|---|
| Surface | `#FFFFFF` | Raised surfaces in light: the menu, cards, buttons |
| Dark ground | `#080807` | The site's page in dark |
| Switch off, dark | `#343434` | The switch's track when off, in dark |
| Shadow ink | `rgb(33 32 28)` | Every light-mode shadow, at low alpha; dark-mode shadows are black |

---

## Signal

| Name | Hex | Use |
|---|---|---|
| Green 9 | `#30A46C` | **A switch that is on**, in the app, on the site and in any replica of them. Nothing else: not a ground, not an accent, not a highlight |

---

## Rules

1. **Interface in Sand, brand in Brand.** The app and the site never use the LED colours, and promo grounds never use Sand's steps as a stand-in for porcelain.
2. **Promo grounds, in order of use:** Highlight (light), Body (dark), Crimson (the one accent). Base or Tile when a light page must differ from Highlight.
3. **Type on Brand grounds:** Sand ink-12 and ink-11 on porcelain; Highlight on Body and Crimson. Every word passes 4.5:1.
4. **Replicas stay true.** A menu, the site or the end card shown in a promo keeps its Sand colours and its green switch, so it matches what people get.
5. **Green means on.** Never as a ground or decoration.
6. **New colours are made from these**, in OKLCh (lighter or darker, same hue), never picked fresh.
