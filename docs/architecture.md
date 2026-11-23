# LehrerZeit — Architecture

Flutter time-tracking app for teachers. Layered architecture with Riverpod for
state/DI, Drift (SQLite) for persistence, and go_router for navigation.

> **Previewing the diagrams.** You have the **Mermaid Chart** extension
> (`mermaidchart.vscode-mermaid-chart`) installed — a **Preview Diagram**
> CodeLens appears above each ` ```mermaid ` block; click it to render.
> (Tip: for inline rendering inside the normal Markdown preview via `Cmd+K V`,
> also install `bierner.markdown-mermaid`.)

## Layered overview

```mermaid
flowchart TB
    subgraph App["App entry"]
        main["main.dart<br/>ProviderScope + MaterialApp.router"]
        theme["core/theme.dart"]
        router["core/router.dart<br/>GoRouter (StatefulShellRoute)"]
    end

    subgraph UI["UI layer — lib/ui"]
        shell["AppShell<br/>(indexed stack + nav bar)"]
        start["StartScreen<br/>+ CategoryPickerSheet"]
        entries["EntriesScreen<br/>+ ManualEntrySheet"]
        reports["ReportsScreen"]
        settings["SettingsScreen<br/>+ CategoryEditorSheet"]
    end

    subgraph VM["ViewModels / Providers — lib/viewmodels"]
        timerVM["timerProvider<br/>TimerViewModel (Notifier)"]
        entryVM["entriesProvider (Stream)<br/>manualEntryProvider"]
        catVM["category_viewmodel"]
        reportVM["report_viewmodel"]
    end

    subgraph Data["Data layer — lib/data"]
        db["dbProvider → AppDatabase<br/>(@DriftDatabase)"]
        entryDao["EntryDao"]
        catDao["CategoryDao"]
        settingsDao["SettingsDao"]
        tables[("Tables:<br/>Categories · TimeEntries · AppSettings")]
    end

    sqlite[("SQLite file<br/>'lehrerzeit' via drift_flutter")]

    main --> router
    main --> theme
    router --> shell
    shell --> start & entries & reports & settings

    start --> timerVM
    start --> catVM
    entries --> entryVM
    entries --> catVM
    reports --> reportVM
    settings --> catVM
    settings --> settingsDao

    timerVM --> db
    entryVM --> db
    catVM --> db
    reportVM --> db

    db --> entryDao & catDao & settingsDao
    entryDao & catDao & settingsDao --> tables
    db --> sqlite
```

## Riverpod dependency wiring

```mermaid
flowchart LR
    dbProvider["dbProvider<br/>Provider&lt;AppDatabase&gt;"]

    timerProvider["timerProvider<br/>NotifierProvider"]
    entriesProvider["entriesProvider<br/>StreamProvider&lt;List&lt;EntryWithCategory&gt;&gt;"]
    manualEntryProvider["manualEntryProvider<br/>Provider&lt;ManualEntryController&gt;"]

    timerProvider -->|ref.read| dbProvider
    entriesProvider -->|ref.watch| dbProvider
    manualEntryProvider -->|ref.read| dbProvider

    dbProvider --> AppDatabase
    AppDatabase --> entryDao["entryDao"] & categoryDao["categoryDao"] & settingsDao["settingsDao"]
```

## Data model (Drift schema)

```mermaid
erDiagram
    CATEGORIES ||--o{ TIME_ENTRIES : "categorizes"

    CATEGORIES {
        int id PK
        string name
        int colorValue
        string iconName
        int sortOrder
        bool isDefault
    }

    TIME_ENTRIES {
        int id PK
        int categoryId FK
        datetime startTime
        datetime endTime
        int durationSeconds
        string note
        string entryType "auto | manual"
        bool isRunning
    }

    APP_SETTINGS {
        string key PK
        string value
    }
```

## Timer start/stop flow

```mermaid
sequenceDiagram
    actor U as Teacher
    participant S as StartScreen
    participant VM as TimerViewModel
    participant D as EntryDao
    participant DB as SQLite

    U->>S: tap category chip
    S->>VM: start(category)
    VM->>VM: stop() any running entry
    VM->>D: insertEntry(isRunning: true, type: auto)
    D->>DB: INSERT
    VM->>VM: _startTicker() — 1s elapsed updates
    VM-->>S: TimerState(isRunning: true)

    U->>S: tap stop
    S->>VM: stop()
    VM->>D: updateEntry(endTime, durationSeconds, isRunning: false)
    D->>DB: UPDATE
    VM-->>S: TimerState() (idle)
```
