# Little Things Planner — Cute Journal Icon Pack

A coordinated set of 40 lightweight SVG icons for a cute, pastel journal / planner interface.

## Style
- Delicate rounded outline artwork
- Transparent SVG backgrounds
- `currentColor` strokes, so Claude Code can theme icons through CSS
- 48 × 48 viewBox; scales cleanly to sidebar, toolbar, buttons, and small labels

## Contents
- `icons/` — individual SVG files
- `icons.css` — optional sizing and palette helper

## Suggested palette
- Lavender: `#8F789F`
- Dusty rose: `#C98FA8`
- Muted plum: `#66566F`
- Soft lilac: `#B9A6C4`

## Use in HTML
```html
<img class="ltp-icon" src="/icons/calendar.svg" alt="" />
```

For CSS-mask / inline-SVG usage, load the SVG file or inline its contents. Since the SVG uses
`currentColor`, inline SVG inherits the text color. External `<img>` SVGs do not inherit CSS
`color`; use them as-is or use CSS masks if you need runtime recoloring.

## Integration note for Claude Code
Copy `icons/` into the app's public asset directory (for example `public/icons/`), then replace
existing emoji / generic icons with the matching SVGs. Preserve all existing event handlers,
labels, accessibility text, and app logic. Do not replace working UI components with a static image.
