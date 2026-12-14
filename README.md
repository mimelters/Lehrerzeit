# Lehrerzeit

A Flutter time-tracking app for teachers — log working hours, track absences, and generate reports across iOS and Android.

## Features

- **Timer** — start/stop a running timer, assign entries to categories
- **Entries** — browse and manage time entries; log absence days
- **Reports** — weekly and monthly Soll/Ist comparisons with charts
- **Settings** — manage categories, set weekly target hours, configure NFC tokens
- **NFC** — tap an NFC tag to start/stop the timer
- **Exports** — share entries as CSV or iCal
- **Notifications** — Live Activity / timer notification while tracking
- **Siri Intents** — start and stop the timer via Siri or Shortcuts

## Tech Stack

| Layer | Technology |
|---|---|
| Framework | Flutter 3 / Dart |
| State management | Riverpod |
| Database | Drift (SQLite) |
| Navigation | go_router |
| Notifications | flutter_local_notifications |
| NFC | nfc_manager |

## Getting Started

```bash
# Install dependencies
flutter pub get

# Generate Drift database code
dart run build_runner build

# Run on a connected device or simulator
flutter run
```

## Project Structure

```
lib/
  core/          # Services: NFC, notifications, exports, public holidays
  data/          # Drift database, DAOs, models
  domain/        # Business logic
  ui/            # Screens: start, entries, reports, settings
  viewmodels/    # Riverpod providers / view models
  main.dart
```

## Requirements

- Flutter SDK ≥ 3.14 / Dart SDK ≥ 3.14
- iOS 16+ or Android API 21+
- For NFC features: a device with NFC hardware
