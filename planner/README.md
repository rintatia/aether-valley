# Little Things Planner PWA

A browser-first pastel planner prototype. No administrator installation is required: upload this folder to a static web host (for example Cloudflare Pages) and open the URL in Chrome or Edge.

## Included
- Monthly calendar with automatic today highlight.
- Daily checklist inside each date cell; completed tasks are crossed out.
- Monthly and weekly task lists.
- Month-specific sticky notes.
- Basic rich-text formatting, image attachments and sticker prompts.
- Local autosave and JSON backup/restore.
- Offline app shell after the first successful visit (service worker).
- Indonesian national holidays and collective leave for 2026 and 2027.

## Install without admin rights or commands
See **PANDUAN-INSTALL.md** (Indonesian, step by step).
In short: upload the files in this folder to GitHub Pages (web upload) or drag the folder onto Netlify Drop to get an https link, open the link in Edge or Chrome on the office PC, then click **⬇ Install app**. Installing a web app is per-user, so it needs no administrator rights.

Opening `index.html` directly (double-click) also works, but browsers only offer Install for https pages, so the app shows a note explaining this.

## Deploy
Static files only, no build step; the output directory is the project root.
- GitHub Pages: `.nojekyll` is included.
- Netlify / Cloudflare Pages: `_headers` keeps `sw.js` and `index.html` uncached so updates arrive promptly.

## Important limitations of this first prototype
- Data is saved in the browser's local storage on this computer/profile. It does not yet sync across devices or users.
- Export a JSON backup regularly, especially on a managed office computer or shared browser profile.
- Image uploads are compressed and stored with planner data; browser storage limits apply.
- Google Calendar and Outlook integration are not connected yet. Those require account authorization and a backend/OAuth setup.
- Holiday dates for 2026 and 2027 are based on the Indonesian government joint ministerial decisions. Check official updates for later years.
- For reliable use, deploy over HTTPS. A browser may block service workers or offline support on plain file:// URLs.


## Desktop appearance update
The area outside the calendar and sticky-note cards is now transparent in the page styling, while the cards use lightly translucent pastel surfaces and soft blur. Note: browser-installed PWA windows are still hosted in a normal operating-system window; web apps cannot force the desktop window itself to become genuinely transparent. This update makes the page canvas visually light and lets the planner cards stand out.


## v0.3 compact layout
Weekly and Monthly lists are denser, and the Notes panel is a compact sticky-note column on wide desktop screens. At narrower widths, panels reflow into two columns or a single column for readability.


## Flexible desktop layout (final update)
- The planner fills the available browser/app window and adapts as the window is resized.
- Calendar columns and task panels reflow based on available width.
- On desktop, the Weekly, Monthly, and Notes panels have native resize handles at their lower-right corners; drag a corner to resize a panel.
- On narrower screens, panels stack and use vertical resizing where practical; on phones the layout returns to a single-column touch-friendly view.
- Window maximize/restore/resize is controlled by the browser or installed PWA window.


## v0.4 install-ready update
- In-app **⬇ Install app** button (shown when the browser allows install) and a **? Cara install** guide for Edge and Chrome.
- Note shown when opened from a file or a non-https address, explaining how to get an installable link.
- Service worker v4: pages load network-first (updates apply on next open), app files refresh in the background, Google Fonts are kept for offline use.
- Manifest: maskable icon, install screenshots (richer install dialog), language, categories, Today shortcut.
- Asks the browser for persistent storage so planner data is less likely to be cleared.
- Verified with Chromium: no installability errors.
