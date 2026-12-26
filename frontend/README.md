# AURA FIT AI: the website

The landing page, plus the three pages Google Play and Google sign-in need: `/privacy/`, `/terms/` and `/delete-account/`. It's built as plain files (`out/`) and published to GitHub Pages by `.github/workflows/website.yml`.

```bash
npm ci
npm run dev            # http://localhost:3000
npm run lint
npm run build          # writes out/
npm run check:pages    # the three pages exist and every page links them
```

The contact address on the pages comes from `NEXT_PUBLIC_CONTACT_EMAIL`, which the deploy job sets from the `CONTACT_EMAIL` repository variable. Without it, builds show a placeholder, and the deploy job doesn't run. Facts the pages share (the contact address, when the policies last changed) live in `src/lib/site.ts`.

**Still to do:** the landing page has the look from before Josh and Jeet: black and orange, with stock photos and the first food count (406; it's 875 now). The app's colours are in `app/lib/core/theme/aura_colors.dart`, and pictures of it in `docs/pictures/`.

The privacy policy describes what the app actually does. When the app starts keeping something new, or sends data somewhere new, update it in the same pull request, along with [What leaves the phone](../docs/data-map.md). A test in the app looks for the words here.

After a tag or a `{value}`, write `{" "}` if the text behind it runs over more than one line and has an `&apos;` or the like in it: this Next.js drops the space otherwise. `npm run check:pages` finds words that are stuck together.
