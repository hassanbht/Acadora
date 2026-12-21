# Acadora – Academy OS

**Eine modulare, mandantenfähige Plattform für die Verwaltung, Organisation und finanzielle Abwicklung von Bildungsakademien für Kinder und Jugendliche.**

Acadora vereint akademische Abläufe, Benutzer- und Rollenverwaltung sowie Finanzprozesse in einer gemeinsamen Plattform. Das System ist insbesondere auf spezialisierte Bildungseinrichtungen ausgerichtet und berücksichtigt die fachlichen und betrieblichen Anforderungen des iranischen Marktes.

Die Lösung wird als **Modular Monolith** mit **Domain-Driven Design (DDD)** und **Vertical-Slice-orientierter Struktur** umgesetzt. Sie besteht aus einem Backend auf Basis von ASP.NET Core und einer Flutter-Anwendung mit unterschiedlichen Benutzeroberflächen für Eltern, Lernende, Lehrkräfte, Mitarbeitende und Kiosk-Szenarien.

> **Projektüberblick:** Der Repository-Stand ist als „Golden Master Release v1.0.0“ dokumentiert. Die folgenden Abschnitte beschreiben die Architektur und Funktionen, die im Repository dokumentiert sind.

---

## Inhaltsverzeichnis

- [Funktionen im Überblick](#funktionen-im-überblick)
- [Architektur](#architektur)
- [Technologie-Stack](#technologie-stack)
- [Sicherheits- und Datenintegritätsprinzipien](#sicherheits--und-datenintegritätsprinzipien)
- [Repository-Struktur](#repository-struktur)
- [Lokaler Start](#lokaler-start)
- [Tests und Qualitätssicherung](#tests-und-qualitätssicherung)
- [Deployment und Betrieb](#deployment-und-betrieb)
- [Projektstatus und Hinweise](#projektstatus-und-hinweise)

## Funktionen im Überblick

### Akademische Verwaltung

- Verwaltung von Kurskatalogen und Bildungsangeboten
- Verwaltung von Klassen und Unterrichtseinheiten
- Anwesenheitserfassung
- Gamification-Funktionen
- Verwaltung von Zertifikaten und Bildungsnachweisen

### Benutzer und Organisation

- Verwaltung von Personen, Benutzern und Rollen
- Rollen- und Berechtigungskonzepte für unterschiedliche Benutzergruppen
- Mandantentrennung für unabhängige Bildungseinrichtungen
- Separate Nutzungserlebnisse für Eltern, Lernende, Lehrkräfte, Mitarbeitende und Kiosk-Terminals

### Finanzverwaltung

- Rechnungen und Ratenzahlungen
- Zahlungs- und Transaktionsverwaltung
- Verwaltung von Scheckinformationen nach den Anforderungen des iranischen Marktes
- Abrechnung und Vergütung von Lehrkräften
- Nachvollziehbare, append-only geführte Finanz-Ledger

### Mobile Anwendung und Offline-Szenarien

- Flutter-Anwendung mit rollenabhängigen Oberflächen
- Unterstützung von Offline-Synchronisation
- Explizite Konfliktbehandlung bei finanziell relevanten Daten: Finanzdaten werden bei Synchronisationskonflikten nicht automatisch zusammengeführt; die Klärung wird einem Benutzer überlassen.

---

## Architektur

Acadora verwendet eine **Modular-Monolith-Architektur**. Fachliche Bereiche sind in eigenständige Module gegliedert, laufen jedoch innerhalb einer gemeinsamen Backend-Anwendung. DDD und eine Vertical-Slice-orientierte Organisation unterstützen die fachliche Trennung und Wartbarkeit.

### Backend-Module

| Modul / Komponente | Verantwortungsbereich |
|---|---|
| `Acadora.SharedKernel` | Gemeinsame Basistypen und Konzepte, unter anderem `Money`, `Result<T>` und `IClock` |
| `Acadora.Modules.Core` | Personen, Benutzer, Rollen, Authentifizierung und RLS-Schutzmechanismen |
| `Acadora.Modules.Academic` | Kurse, Klassen, Anwesenheit, Gamification und Zertifikate |
| `Acadora.Modules.Finance` | Rechnungen, Raten, Schecks, Lehrkräftevergütung und Finanz-Ledger |
| `Acadora.Infrastructure` | Entity-Framework-Core-Konfiguration, Outbox-Verarbeitung, Backups und weitere Infrastrukturaufgaben |
| `Acadora.Api` | ASP.NET-Core-Minimal-API-Endpunkte, Validierung und Health Checks |

### Mobile Anwendung

Die Flutter-Anwendung liegt unter `src/mobile/acadora_mobile`. Sie stellt unterschiedliche Oberflächen und Abläufe für die jeweiligen Benutzergruppen bereit:

- Eltern
- Lernende
- Lehrkräfte
- Mitarbeitende
- Kiosk-Terminals

### Daten- und Integrationsarchitektur

- **PostgreSQL** ist die relationale Datenbank.
- **Entity Framework Core** übernimmt Mapping und Datenzugriff.
- **Row-Level Security (RLS)** in PostgreSQL wird durch mandantenbezogene Filter in der Anwendung ergänzt.
- Eine **Outbox-Verarbeitung** unterstützt die zuverlässige Weitergabe von Anwendungsereignissen.
- **Redis** wird als Infrastrukturkomponente im Deployment-Stack verwendet.

---

## Technologie-Stack

| Bereich | Technologien |
|---|---|
| Backend | C#, .NET 10, ASP.NET Core Minimal APIs |
| Architektur | Modular Monolith, DDD, Vertical Slice, Shared Kernel |
| Datenzugriff | Entity Framework Core |
| Datenbank | PostgreSQL 16, SQL und Row-Level Security |
| Cache / Infrastruktur | Redis 7 |
| Mobile | Flutter und Dart |
| Validierung | FluentValidation |
| Containerisierung | Docker und Docker Compose |
| CI | GitHub Actions |
| Tests | .NET-Tests, Testcontainers mit PostgreSQL sowie Flutter-Tests |
| Sicherheit | JWT-basierte Authentifizierung, RLS, Secret-Konfiguration und Secret-Scanning |

---

## Sicherheits- und Datenintegritätsprinzipien

Ein wesentlicher Schwerpunkt von Acadora liegt auf Mandantentrennung, Datenschutz und korrekter Verarbeitung finanzieller Daten.

1. **Mandantentrennung:** Datenzugriffe müssen einem `tenant_id` zugeordnet sein. PostgreSQL RLS und globale EF-Core-Query-Filter bilden dafür mehrere Schutzebenen.
2. **Präzise Geldbeträge:** Geldwerte werden als `numeric(18,0)` in Rial gespeichert und über das Value Object `Money` behandelt. Gleitkomma-Datentypen werden für Geldbeträge vermieden.
3. **Einheitliche Zeitbasis:** Zeitstempel werden in UTC (`timestamptz`) gespeichert. Die Darstellung des persischen Kalenders erfolgt ausschließlich in der Presentation-Schicht; eine injizierbare `IClock`-Abstraktion unterstützt die Zeitsteuerung.
4. **Soft Delete und Auditierbarkeit:** Datensätze werden logisch gelöscht und über `deleted_at_utc` sowie Audit-Informationen nachvollziehbar gehalten.
5. **Append-only-Finanz-Ledger:** Finanzielle Ledger werden nicht nachträglich überschrieben. Korrekturen erfolgen über Gegen- bzw. Ausgleichsbuchungen.
6. **Kontrollierte Finanzereignisse:** Eine Abbuchung für eine Unterrichtseinheit ist an das Ereignis `session.finalized` und die Bestätigung durch die Lehrkraft gebunden.
7. **Sichere Offline-Synchronisation:** Finanzielle Daten werden bei Synchronisationskonflikten nicht automatisch zusammengeführt.
8. **Idempotente Finanzoperationen:** Finanzielle POST-Anfragen verwenden einen `Idempotency-Key`, um doppelte Buchungen zu verhindern.
9. **Datenschutz in Logs:** Sensible Angaben wie OTPs, Tokens, nationale Identifikationsnummern und Kartennummern werden in Logs maskiert.
10. **Dokumentations- und Testdisziplin:** Technische Dokumentation, Sicherheitsregeln und automatisierte Tests werden gemeinsam gepflegt.

---

## Repository-Struktur

```text
Acadora/
├── .github/
│   └── workflows/
│       └── ci.yml                 # CI für .NET, Flutter und Secret-Scanning
├── db/
│   └── schema.sql                 # PostgreSQL-DDL und RLS-bezogene Definitionen
├── docs/                          # Deployment- und Betriebsdokumentation
├── src/
│   ├── backend/
│   │   ├── Acadora.SharedKernel/
│   │   ├── Acadora.Modules.Core/
│   │   ├── Acadora.Modules.Academic/
│   │   ├── Acadora.Modules.Finance/
│   │   ├── Acadora.Infrastructure/
│   │   └── Acadora.Api/
│   └── mobile/
│       └── acadora_mobile/         # Flutter-Anwendung
├── tests/
│   └── backend/                   # Domain- und API-/Integrationstests
├── docker-compose.yml
└── README.md
```

---

## Lokaler Start

### Voraussetzungen

- Docker Desktop oder Docker Engine mit Docker Compose
- Git
- Für die lokale Entwicklung ohne Container zusätzlich das passende .NET SDK und das Flutter SDK

### 1. Repository klonen

```bash
git clone https://github.com/hassanbht/Acadora.git
cd Acadora
```

### 2. Umgebungsvariablen konfigurieren

Die Vorlage `.env.example` dient als Ausgangspunkt für die Umgebungs-Konfiguration:

```bash
cp .env.example .env
```

Trage die für deine Umgebung erforderlichen Werte ein. Verwende eigene, ausreichend starke Secrets und übernimm niemals echte Zugangsdaten in das Repository. Die Datei `.env` darf nicht committet oder weitergegeben werden.

Beachte insbesondere die Hinweise in [`docs/deployment-environments.md`](docs/deployment-environments.md). Die erforderliche Konfiguration unterscheidet sich zwischen Development, Testing, Staging und Production.

### 3. Dienste starten

```bash
docker compose up -d --build
```

Die Anwendung stellt laut Repository-Dokumentation den API-Dienst lokal auf Port `8080` bereit.

### 4. Health Checks prüfen

```bash
curl http://localhost:8080/healthz/live
curl http://localhost:8080/healthz/ready
curl http://localhost:8080/healthz/outbox
```

- `/healthz/live` prüft, ob der API-Prozess läuft.
- `/healthz/ready` prüft die Betriebsbereitschaft, einschließlich Datenbank- und Migrationsstatus.
- `/healthz/outbox` liefert den Zustand der Outbox-Verarbeitung.

> **Hinweis:** Ein erfolgreicher Container-Start allein bedeutet nicht, dass die Umgebung vollständig konfiguriert oder produktionsbereit ist. Bitte beachte die Deployment- und Betriebsdokumentation.

---

## Tests und Qualitätssicherung

Das Repository enthält getrennte Testbereiche für Domain-Logik, API-/Integrationstests und die Flutter-Anwendung.

### Backend-Tests

Vom Repository-Root aus:

```bash
dotnet test ./tests/backend/Acadora.Domain.Tests -c Release
dotnet test ./tests/backend/Acadora.Api.Tests -c Release
```

Die API-Integrationstests umfassen Testcontainers-Szenarien mit PostgreSQL 16. Dafür muss Docker verfügbar und gestartet sein.

### Flutter-Analyse und Tests

```bash
cd src/mobile/acadora_mobile
flutter pub get
flutter analyze
flutter test
```

### CI-Pipeline

Der GitHub-Actions-Workflow führt unter anderem folgende Prüfungen aus:

- Restore und Build des .NET-Backends
- Domain- sowie API-/Integrationstests mit PostgreSQL-Testumgebung
- Erstellung eines idempotenten, überprüfbaren Datenbank-Migrationsskripts
- Flutter Static Analysis und Tests
- Secret-Scanning mit Gitleaks
- Erstellung eines versionierten API-Container-Images und von Build-Artefakten

Die CI-Pipeline führt **keinen automatischen Production-Deploy** aus. Staging- und Production-Deployments sind separate, manuell freizugebende Betriebsschritte.

---

## Deployment und Betrieb

Die Betriebsdokumentation beschreibt einen kontrollierten Ablauf für Staging und Production. Dazu gehören insbesondere:

1. erfolgreicher CI-Lauf für den freigegebenen Commit,
2. Datenbank-Backup und Prüfung der Wiederherstellbarkeit,
3. explizite Ausführung der Datenbankmigrationen,
4. Deployment des API-Images,
5. Überprüfung der Health Checks und Release-Metadaten.

Weiterführende Dokumentation:

- [Deployment-Umgebungen](docs/deployment-environments.md)
- [Operations Runbook](docs/operations-runbook.md)
- [Production Readiness](docs/PRODUCTION-READINESS.md)
- [CI-Workflow](.github/workflows/ci.yml)
- [PostgreSQL-Schema](db/schema.sql)

---

## Projektstatus und Hinweise

Acadora ist ein umfangreiches Softwareprojekt mit mehreren fachlichen Modulen, einer Flutter-Anwendung, automatisierten Tests und dokumentierten Betriebsabläufen. Die genauen Testresultate und der aktuelle Zustand der CI-Pipeline sind im [GitHub-Actions-Bereich](https://github.com/hassanbht/Acadora/actions) einsehbar.

Die Anwendung ist auf die Anforderungen des iranischen Marktes ausgerichtet. Dazu gehören unter anderem die Verarbeitung von Geldbeträgen in Rial und die Unterstützung des persischen Kalenders.

---

## Kontakt und Repository

**Repository:** [github.com/hassanbht/Acadora](https://github.com/hassanbht/Acadora)

> **Lizenzhinweis:** Ergänze eine `LICENSE`-Datei, wenn das Projekt ausdrücklich unter einer Open-Source-Lizenz veröffentlicht werden soll. Ohne eine eindeutig veröffentlichte Lizenz sollten Dritte nicht davon ausgehen, dass sie den Quellcode frei weiterverwenden dürfen.
