# Manga_kan (漫画館)

**A home for every story.**

Manga_kan is an independent manga-reading product being developed from this repository's Suwayomi-Server codebase. The product name and visual identity are ours; this repository remains an upstream-derived server component until the product architecture is split into clearly maintained components.

## Product direction

Build a polished, dependable reading experience for manga, manhwa, manhua, and webtoons, with:

- A personal library with categories, favourites, and reading status.
- Chapter discovery, progress tracking, and automatic library updates.
- Online reading and offline chapter downloads.
- A configurable reader (reading direction, fit mode, gestures, and page navigation).
- Search and browsing across compatible content sources.
- Backup and restore, with clear ownership of user data.
- Optional reading statistics and supported tracker integrations.
- A responsive, accessible interface with dark-first styling.

## Architecture

This repository is the **server foundation**, not by itself the complete Tachiyomi-style Android client. Keep the server's existing APIs, extension compatibility, download pipeline, and storage behaviour stable while the independent Manga_kan client is designed and implemented as a separate application component.

Planned product layers:

1. **Manga_kan Server** — this Suwayomi-derived backend, responsible for source execution, catalog/search, library data, downloads, and server APIs.
2. **Manga_kan Reader** — the first-party reader/client experience, with its own navigation, library, discovery, reader UI, and settings.
3. **Manga_kan identity** — app icon, wordmark, colors, typography, onboarding, and product copy. The final logo will be supplied separately and should replace any temporary artwork.

Do not imply that a feature is implemented merely because it appears in this roadmap.

## Initial design system

- Product name: **Manga_kan**
- Japanese display name: **漫画館**
- Tagline: **A home for every story.**
- Palette direction: midnight black, deep violet, and restrained lavender accents.
- Logo: pending owner-supplied asset; use a neutral placeholder until it is provided.
- Design goal: distinctive, calm, premium, readable, and fast—not a direct copy of another reader's interface.

## Development principles

- Preserve upstream copyright notices, license files, and required attribution.
- Review the upstream license and dependency licenses before redistribution, renaming, or changing package identifiers.
- Keep upstream-derived changes isolated and document their origin.
- Prefer small, reviewable changes with automated tests and CI checks.
- Never bundle copyrighted manga or bypass publisher/source access controls. Users are responsible for complying with applicable laws and each source's terms.
- Protect library, account, and reading-history data; make backup and deletion behaviour explicit.

## Delivery phases

### Phase 1 — Foundation
- Establish Manga_kan product documentation and a clean development branch.
- Audit the inherited server, license obligations, APIs, frontend assets, and CI.
- Define the client/server boundary and baseline test/build commands.

### Phase 2 — Product shell
- Implement the Manga_kan client shell: navigation, onboarding, connection setup, library, and settings.
- Establish design tokens and replace temporary branding when the final logo is supplied.

### Phase 3 — Reading and discovery
- Build source discovery/search, manga details, chapter lists, reading progress, and the reader.
- Add offline downloads and robust error/loading/empty states.

### Phase 4 — Quality and release
- Add backup/restore, accessibility, performance work, regression tests, and release automation.
- Produce signed/testable builds only after CI and platform requirements are satisfied.

## Current status

This document records the agreed product direction. It is not a claim that the client, branding assets, or roadmap features have already been implemented.
