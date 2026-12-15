# Manga_kan Flutter client

The first-party cross-platform client for Manga_kan (漫画館).

## Supported targets

- Android
- iOS
- Windows
- macOS
- Linux

The client uses one Flutter codebase with adaptive navigation: a bottom navigation bar on compact screens and a persistent navigation rail/sidebar on wider screens.

## Local development

Install the Flutter SDK with the platform toolchains required by your operating system, then:

```bash
cd client/flutter
flutter pub get
flutter analyze
flutter test
```

Generate platform runner projects when setting up a fresh checkout:

```bash
flutter create --platforms=android,ios,windows,macos,linux --project-name=manga_kan --org=app.mangakan .
```

## Server connection

Open Settings and enter the base URL of a reachable Suwayomi server. The initial connection check calls `/api/v1/settings`. The full API adapter, authentication handling, source browsing, library synchronisation and chapter reader are subsequent integration work; the current shell deliberately does not pretend those features are complete.

For remote use, prefer HTTPS and a trusted network. Do not expose an unauthenticated server directly to the public internet.

## Branding

The app currently uses a temporary Material icon. Replace it with the final owner-provided Manga_kan logo when available.
