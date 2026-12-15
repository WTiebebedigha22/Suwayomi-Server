# Manga_kan architecture

## Product decision

Manga_kan is a Flutter-first application targeting Android, iOS, Windows, macOS and Linux from a shared codebase.

## Components

- **Flutter client** (`client/flutter`): presentation, navigation, user preferences, reader experience, local caching and platform integrations.
- **Suwayomi-derived server** (existing repository): compatible source execution, server-side catalog operations, downloads and server APIs.
- **Integration layer** (to be implemented): typed API client, connection/authentication management, domain repositories, pagination, error mapping and sync orchestration.

## Platform strategy

Use adaptive presentation rather than separate platform implementations:
- Compact layouts use bottom navigation and touch-first controls.
- Wide layouts use a persistent sidebar/navigation rail, keyboard-friendly controls and larger content grids.
- Reader gestures and keyboard shortcuts should be platform-aware.
- File access, notifications, background tasks and secure credential storage must be implemented behind platform services.

## Current implementation boundary

The initial Flutter shell provides:
- Dark-first Manga_kan design tokens and temporary app mark.
- Responsive navigation for Discover, Library, Sources, Downloads and Settings.
- Persistent server URL preference.
- A basic server reachability check against `/api/v1/settings`.

The following are not yet implemented: full server API integration, extension management, catalogue search, manga details, chapter pagination, reading engine, offline download manager, authentication/session storage, sync, and production packaging/signing.

## Licensing

The existing server repository is MPL-2.0. Preserve all upstream notices and comply with MPL-2.0 for covered server files and modifications. The Flutter client is a separate directory and should receive an explicit license decision before distribution; do not assume the server license automatically settles every dependency or distribution question. Review Flutter package licenses and all extension/source terms before release.
