---
name: PassaGo Driver System
colors:
  surface: '#fbf9f6'
  surface-dim: '#dbdad7'
  surface-bright: '#fbf9f6'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f5f3f0'
  surface-container: '#efeeeb'
  surface-container-high: '#eae8e5'
  surface-container-highest: '#e4e2df'
  on-surface: '#1b1c1a'
  on-surface-variant: '#51434a'
  inverse-surface: '#30312f'
  inverse-on-surface: '#f2f0ed'
  outline: '#83737a'
  outline-variant: '#d5c1ca'
  surface-tint: '#8d4674'
  primary: '#180011'
  on-primary: '#ffffff'
  primary-container: '#410332'
  on-primary-container: '#bc6e9f'
  inverse-primary: '#ffaede'
  secondary: '#b3006a'
  on-secondary: '#ffffff'
  secondary-container: '#dd1586'
  on-secondary-container: '#fffbff'
  tertiary: '#020a00'
  on-tertiary: '#ffffff'
  tertiary-container: '#0d2500'
  on-tertiary-container: '#72905b'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#ffd8ec'
  primary-fixed-dim: '#ffaede'
  on-primary-fixed: '#3b002d'
  on-primary-fixed-variant: '#712e5c'
  secondary-fixed: '#ffd9e4'
  secondary-fixed-dim: '#ffb0cd'
  on-secondary-fixed: '#3e0021'
  on-secondary-fixed-variant: '#8d0052'
  tertiary-fixed: '#ccedb0'
  tertiary-fixed-dim: '#b0d096'
  on-tertiary-fixed: '#0b2000'
  on-tertiary-fixed-variant: '#334e21'
  background: '#fbf9f6'
  on-background: '#1b1c1a'
  surface-variant: '#e4e2df'
typography:
  headline-lg:
    fontFamily: Roboto
    fontSize: 36px
    fontWeight: '700'
    lineHeight: 44px
    letterSpacing: -0.02em
  headline-lg-mobile:
    fontFamily: Roboto
    fontSize: 28px
    fontWeight: '700'
    lineHeight: 36px
    letterSpacing: -0.01em
  headline-md:
    fontFamily: Roboto
    fontSize: 24px
    fontWeight: '700'
    lineHeight: 32px
  headline-sm:
    fontFamily: Roboto
    fontSize: 20px
    fontWeight: '600'
    lineHeight: 28px
  title-lg:
    fontFamily: Roboto
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
  title-md:
    fontFamily: Roboto
    fontSize: 16px
    fontWeight: '600'
    lineHeight: 22px
  body-lg:
    fontFamily: Roboto
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  body-md:
    fontFamily: Roboto
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
  body-sm:
    fontFamily: Roboto
    fontSize: 12px
    fontWeight: '400'
    lineHeight: 16px
  label-lg:
    fontFamily: Roboto
    fontSize: 15px
    fontWeight: '600'
    lineHeight: 20px
    letterSpacing: 0.01em
  label-md:
    fontFamily: Roboto
    fontSize: 13px
    fontWeight: '500'
    lineHeight: 18px
    letterSpacing: 0.02em
  label-sm:
    fontFamily: Roboto
    fontSize: 11px
    fontWeight: '500'
    lineHeight: 16px
    letterSpacing: 0.03em
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  gutter: 1rem
  margin: 1rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2rem
---

## Brand & Style

This design system is built for Philippine tricycle drivers aged 30 to 50 operating in dynamic, real-world conditions—ranging from harsh midday sunlight to dimly lit evening streets. The visual language prioritizes immediate legibility, zero-friction interaction, and dependable utility over decorative flair.

The aesthetic follows a **Corporate / Modern** approach grounded in Android and Flutter Material principles, paired with **crisp, low-contrast outlines** and **tonal surface separation**. Every interface element is purposeful: flat solid colors replace decorative gradients, and opaque, high-contrast surfaces replace glassmorphism or translucent blurs.

- **Brand Personality:** Practical, trustworthy, steady, and direct.
- **Emotional Response:** Calm confidence and immediate clarity, allowing drivers to process trip requests, fare amounts, and navigation cues at a single glance.
- **Interaction Philosophy:** Large, forgiving touch targets (48dp minimum) and subtle, purposeful transitions (150–200ms) ensure reliable operation whether parked or mounting a device on handlebars.

## Colors

The color system preserves a distinct brand identity while maintaining strict WCAG AA/AAA contrast ratios across both **Light Mode** (default for daytime visibility) and **Dark Mode** (for night driving and reduced glare). All surfaces use flat, solid fills with no decorative gradients.

### Brand & Accent Colors
- **Primary (`#410332` Deep Plum):** Used for primary navigation bars, key headers, primary action buttons, and active structural indicators.
- **Secondary / Accent (`#D4047F` Vibrant Magenta):** Reserved for high-priority driver actions (e.g., accepting a ride, going online), active status badges, and critical focus states.

### Light Mode (Daytime Default)
- **Background Surface (`#FBF9F6`):** Warm off-white canvas that reduces harsh white glare in direct sunlight.
- **Card & Elevated Surface (`#FFFFFF`):** Pure white containers for trip cards, fare summaries, and bottom sheets.
- **Crisp Borders (`#ECE7EB`):** 1px structural borders separating cards and list items cleanly without heavy shadows.
- **Primary Text:** Deep charcoal/plum-black (`#1A0B16`) for maximum legibility.

### Dark Mode (Night & Low-Light)
- **Background Surface (`#140D12`):** Deep plum-black canvas that minimizes eye strain in dark environments.
- **Card & Elevated Surface (`#1F151C`):** Elevated plum-charcoal cards providing clear tonal separation from the base canvas.
- **Accessible Borders (`#352530`):** Subtle, high-clarity borders that define component boundaries without visual noise.
- **High-Contrast Text (`#F5EFF3`):** Soft, high-contrast off-white text ensuring effortless reading at night.

## Typography

This design system uses **Roboto** exclusively across all Android and Flutter views, ensuring native rendering performance, crisp hinting, and instant familiarity for drivers.

- **Hierarchy & Scannability:** Fare amounts, passenger pickup points, and primary action labels use bold weights (`600`–`700`) so critical information stands out immediately.
- **Mobile Scaling:** `headline-lg-mobile` (`28px`) replaces `headline-lg` (`36px`) on standard phone screens to prevent awkward wrapping on compact displays while preserving strong visual hierarchy.
- **Legibility for Ages 30–50:** Body copy defaults to `16px` (`body-lg`) for primary trip details and never drops below `12px` (`body-sm`) for secondary metadata.

## Layout & Spacing

The layout uses a **fluid grid** tailored for mobile-first Android and Flutter viewports, adapting cleanly to handlebar-mounted phones and larger tablet displays.

- **Mobile (< 600dp):** 4-column fluid grid with `16px` (`1rem`) outer margins and `16px` (`1rem`) gutters.
- **Tablet (600dp – 840dp):** 8-column fluid grid with `24px` (`1.5rem`) outer margins and `16px` gutters.
- **Desktop / In-Cab Display (> 840dp):** 12-column fluid grid with `32px` (`2rem`) outer margins and `24px` gutters.

### Touch Targets & Rhythm
- **48dp+ Minimum Touch Targets:** Every interactive element—buttons, list rows, toggles, and map controls—must maintain a minimum `48dp x 48dp` hit area, with at least `8px` (`space-sm`) of empty space between adjacent targets to prevent accidental taps.
- **Card & Section Rhythm:** Use `16px` (`space-md`) for internal card padding and `16px`–`24px` (`space-md` to `space-lg`) between stacked cards.

## Elevation & Depth

Visual hierarchy is achieved through **tonal surface separation** and **crisp, low-contrast outlines** rather than heavy drop shadows or translucent blurs.

- **Light Mode:** Cards (`#FFFFFF`) sit cleanly atop the warm off-white canvas (`#FBF9F6`), defined by a `1px` crisp border (`#ECE7EB`).
- **Dark Mode:** Elevated plum-charcoal cards (`#1F151C`) rise above the deep plum-black canvas (`#140D12`), framed by an accessible `1px` border (`#352530`).
- **Floating & Overlay Elements:** Bottom sheets, ride request modals, and floating action buttons may use a subtle, tight ambient shadow (`0 4px 12px rgba(20, 13, 18, 0.12)` in Light Mode) paired with a `1px` border to ensure clear separation over map views. Glassmorphism and backdrop blurs are strictly avoided.

## Shapes

The shape language is **practical and approachable**, using consistent rounded corners that feel modern without sacrificing screen real estate.

- **Controls & Inputs (`12px`):** Buttons, text fields, chips, and status badges use a `12px` corner radius for a firm, tactile appearance.
- **Cards & Containers (`16px`):** Trip cards, fare summaries, and modal sheets use a `16px` corner radius to frame grouped content cleanly.
- **Pills & Toggles:** Online/Offline status switches and circular icon buttons use full pill/circular rounding where appropriate.

## Components

All components are built for one-handed, high-glare, and low-light operation, using `48dp+` touch targets, `Roboto` typography, and subtle `150ms–200ms` ease-out state transitions.

### Buttons
- **Primary Button:** Solid Deep Plum (`#410332`) background with pure white text (`#FFFFFF`), `12px` corner radius, and a minimum height of `48dp` (`52dp`–`56dp` for primary ride actions).
- **Accent / Urgent Action Button:** Solid Vibrant Magenta (`#D4047F`) background with white text, reserved for critical driver actions such as **Accept Ride** or **Complete Trip**.
- **Secondary / Outlined Button:** Transparent fill with a `1px` border (`#ECE7EB` in Light Mode, `#352530` in Dark Mode) and high-contrast text.

### Cards
- **Standard Card:** `16px` corner radius, `16px` internal padding, `1px` border (`#ECE7EB` Light / `#352530` Dark), and solid surface fill (`#FFFFFF` Light / `#1F151C` Dark).
- **Ride Request Card:** Displays pickup/drop-off addresses in `title-lg`, estimated fare in `headline-md`, and full-width `52dp` action buttons at the base.

### Input Fields
- **Text & Number Inputs:** Minimum `48dp` height, `12px` corner radius, `1px` crisp border, and clear `label-md` floating or top-aligned labels. Focus state shifts the border to `2px` Vibrant Magenta (`#D4047F`).

### Chips & Status Badges
- **Route & Fare Chips:** `12px` corner radius with `8px` horizontal padding and `32dp`–`36dp` visual height (wrapped in a `48dp` touch target when interactive).

### Lists
- **Trip History & Earnings Rows:** Minimum `56dp` row height, `16px` horizontal padding, clear `1px` bottom dividers (`#ECE7EB` / `#352530`), left-aligned route details, and right-aligned fare amounts.

### Checkboxes & Radio Buttons
- **Selection Controls:** Standard Material `24dp` visual indicator centered within a mandatory `48dp x 48dp` touch target. Active state uses Vibrant Magenta (`#D4047F`).

### Driver-Specific Components
- **Online / Offline Toggle Bar:** Persistent top or bottom bar with a high-contrast `52dp` switch, immediately communicating driver availability without obscuring map controls.
- **Fare Summary Banner:** High-contrast card using `headline-lg-mobile` for total earnings, paired with concise, scannable breakdowns.