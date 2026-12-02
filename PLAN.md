# Akkumulator – Plan

coconutBattery-Alternative für macOS (nur Apple Silicon).

## Technologie-Entscheidung

Swift 6 + SwiftUI, macOS 15+, arm64 only. Begründung:
- Mac-Akku: IOKit (`AppleSmartBattery` + Pack/Cell-Kinder) – direkt aus Swift lesbar.
- iPhone/iPad: privates `MobileDevice.framework` (per `dlopen`), Dienst `com.apple.mobile.diagnostics_relay` → IORegistry `IOPMPowerSource`. Gleicher Weg wie coconutBattery, USB + WLAN.
- History: SwiftData; iCloud-Sync über SwiftData-CloudKit-Spiegelung (kein eigener Sync-Code).
- Charts: Swift Charts. Menüleiste: `MenuBarExtra`. Benachrichtigungen: UserNotifications.
- Kein App-Sandbox (MobileDevice ist privat) → Vertrieb per Developer ID, nicht App Store.

## Tasks

- [x] T1 Projekt-Setup: Xcode-Projekt (synchronisierte Ordner), arm64, macOS 15, Swift 6, kein Sandbox, Test-Target
- [x] T2 `BatteryInfo` + Parser für Mac- und iOS-IORegistry-Dicts (robust über macOS 14–27-Layouts), Tests
- [x] T3 Mac-Reader (IOKit, Live-Refresh)
- [x] T4 iOS/iPadOS-Reader (MobileDevice, Connect/Disconnect, USB + WLAN)
- [x] T5 History: SwiftData-Modell, Auto-Snapshot max. 1×/Tag/Gerät, manueller Snapshot, Löschen
- [x] T6 iCloud-Sync: CloudKit-Spiegelung, Schalter in Einstellungen, Erkennung fehlendes Entitlement
- [x] T7 Hauptfenster: Geräteliste, Übersicht (Ladung, Gesundheit, Zyklen, Temperatur, Leistung), Detailtabellen inkl. Zellen, Rohdaten
- [x] T8 History-UI: Chart (Kapazität/Zyklen über Zeit), sortierbare Tabelle, CSV-Export
- [x] T9 Menüleiste mit Mac- und iOS-Werten
- [x] T10 Benachrichtigungen bei Unterschreiten von Schwellwerten (Mac / iOS)
- [x] T11 Build + Tests verifizieren, README
- [x] T12 coconutBattery-Import (.ccba), Geräte-ID = Seriennummer
- [x] T13 Herstellungsdatum aus Akku-Seriennummer (Reverse Engineering coconutBattery 4.4)

## Bewusst weggelassen
- SSD-Infos, HTML-Druckvorlagen, „coconutBattery Online" – nicht akkubezogen bzw. eigener Server nötig.
- Intel-Macs.

## Runde 2 – Lücken gegenüber der Konkurrenz (Stand 02.12.2026)

Verglichen: coconutBattery (Plus), Mac 4 Breakfast, iStat Menus, Juicy, AlDente, BatFi, Battery Toolkit, batt, Battery Monitor.
F1–F8 lesen nur. Ladesteuerung (F9) kommt als eigene Phase mit privilegiertem Helper.

Reihenfolge nach Aufwand/Nutzen:

- [x] F1 Restzeit / Zeit bis voll (`AvgTimeToEmpty`/`AvgTimeToFull`, Fallback aus Leistung und Kapazität) in Übersicht, Details, Menüleiste
- [x] F2 Warum lädt er nicht? `ChargerData.NotChargingReason`/`SlowChargingReason` lesbar anzeigen (z. B. Ladelimit von macOS 26.4, Temperatur)
- [x] F3 Weitere Benachrichtigungen: „voll“ bzw. „Ziel-% erreicht, abstecken“, Überhitzung (Schwelle in °C)
- [x] F4 Menüleisten-Text wählbar: %, Restzeit, Watt, Temperatur
- [x] F5 Live-Diagramm der laufenden Sitzung (Ladung, Leistung, Temperatur der letzten ~2 h, nur im Speicher)
- [ ] F6 Gesundheitsprognose: lineare Regression über die History → voraussichtliches Datum für 80 %
- [ ] F7 Shortcuts (App Intents): Ladung, Gesundheit, Zyklen von Mac/Geräten abfragen
- [ ] F8 Akku-Bericht als PDF/PNG (`ImageRenderer`) zum Teilen, z. B. beim Gebrauchtverkauf

### Phase F9 – Ladesteuerung (privilegierter Helper)
- [ ] F9a Root-Daemon per `SMAppService.daemon`, XPC-Schnittstelle, nur Apple Silicon; SMC-Schlüssel `CHTE`/`CH0B`/`CH0C` (Laden aus), `CHIE`/`CH0I` (Adapter aus) je nach Firmware
- [ ] F9b Ladelimit (Obergrenze) + Untergrenze (Sailing), Konflikt mit macOS-eigenem Limit (26.4) erkennen und darauf hinweisen
- [ ] F9c Einmal auf 100 % laden, Entladen am Netz, Hitzeschutz (Laden pausieren ab X °C)
- [ ] F9d Zuverlässigkeit: Limit im Schlaf halten (Sleep-Assertion/Wake), Helper sauber deinstallieren, Laden bei Beenden wieder freigeben

### Vertrieb
- [ ] R1 DMG aufwerten: Fenster mit Hintergrundbild und Pfeil „in Programme ziehen“, feste Icon-Positionen (DMG selbst gibt es schon via `scripts/release.sh`, signiert + notarisiert)
- [ ] R2 Homebrew: eigener Tap `fwilldev/homebrew-tap` mit Cask `akkumulator` (`auto_updates true` wegen Sparkle, `depends_on arch: :arm64`, `macos: ">= :sequoia"`, `zap` für Application Support/Prefs). Offizielles `homebrew/cask` erst ab genug Bekanntheit (Selbsteinreichung braucht ~75 Sterne, aktuell 4)
- [ ] R3 `release.sh` aktualisiert den Cask automatisch (Version + sha256, Commit + Push in den Tap); README: `brew install --cask fwilldev/tap/akkumulator`

## Bewusst weggelassen (Runde 2)
- Ladesitzungs-Log, Energie pro App, Widgets: von Fabian gestrichen (02.12.2026).
- CLI, Lüfter, SSD-Statistik, Themes: nicht akkubezogen oder kaum gefragt.
