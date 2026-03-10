# CXDocs Project Memory

## Project Overview
- **Project**: CXDocs — Documentation repository for the Caviar Exchange (CXC) WebApp
- **Type**: B2B platform for trading caviar
- **Key characteristic**: Trust-based platform between participants
- **Verification**: Extensive verification process for participants (details TBD)
- **Architecture docs**: Based on arc42 template (12 chapters + Appendix für ergänzende Inhalte)
- **Repo strategy**: Monorepo — Dokumentation und Anwendungscode in einem gemeinsamen Repository (ADR-0003). Aktuell temporär separates Repo bis App-Repository erstellt wird.

## Domain Model & Roles
- **Actors** (Vererbungshierarchie): Explorer → Guest → Buyer → Seller; Business Admin (erbt von Guest, orthogonal); Admin (separate)
- **Business**: Organisatorische Entität (juristische Person), kein Akteur — Buyer/Seller handeln im Auftrag
- **Business-Verifizierungsstufen**: Nicht verifiziert → Buyer verifiziert → Seller verifiziert; Abgelehnt
- Ein Guest kann einem Business zugeordnet sein (muss aber nicht)
- **Implizite Rollenableitung**: Guest + zugeordnet zu Buyer-verifiziertem Business = Buyer; Seller-verifiziertes Business = Seller
- Kein manueller Rollenwechsel — Verifizierungsstufe des Business bestimmt Trading-Rechte aller zugeordneten Participants
- **Business Admin**: Erbt von Guest. Erster Guest der ein Business anlegt wird automatisch Business Admin. Trading-Rechte ergeben sich aus Business-Verifizierungslevel.
- **Seller** kann alles was **Buyer** kann + Sell Orders erstellen + Auktionen erstellen (hierarchisch)
- **Buyer** kann auf Auktionen bieten (F9, Stufe 2)
- Trades/Contracts werden zwischen Businesses geschlossen, nicht zwischen Usern
- Verifizierung erfolgt auf Business-Ebene (Verification Center)
- Payment und Logistik außerhalb der Plattform
- Match → manueller Deal Draft → Verhandlung (Offer/CounterOffer) → Bestätigung beider Parteien → verbindlicher Contract
- Während Verhandlung bleibt Order aktiv und für andere Participants sichtbar (Bieterverfahren möglich)
- Erst bei Bestätigung beider Parteien verschwindet die Order aus den Matches
- **TODO**: Deal Draft Zustandsautomat noch zu erarbeiten
- **Geklärt**: Guests mit Business-Zuordnung können Dokumente im Verification Center hochladen (Kapitel 1, 6)
- **Rollenmodell & Berechtigungsmatrix**: Querschnittskonzept, dokumentiert in Kapitel 8 (`[[rollenmodell]]`), nicht in Kapitel 1

## Qualitätsziele (Prio-Reihenfolge, bei allen Entscheidungen berücksichtigen!)
1. **Funktionale Korrektheit** — Matches/Contracts exakt nach Produktparametern
2. **Vertraulichkeit** — Marktdaten nur für verifizierte Participants
3. **Integrität** — Bestätigte Contracts unveränderbar
4. **Zuverlässigkeit** — Konsistenter Zustand nach Ausfällen
5. **Wartbarkeit** — Ein-Personen-Team muss Features effizient ergänzen können

## Architekturentscheidungen Backend
- **Modulith (Spring Modulith)**: Entschieden — ADR-0005. Sechs MVP-Module: Identity, Orders (inkl. Matching), Deals, Contracts, Fulfillment, Billing.
  Identity (ehem. Verification): Participant-Verwaltung, Business-Management, Verifizierung.
  Contracts als eigenständiges Modul herausgelöst aus Deals (Contract hat eigenen Lifecycle, mehrere Erzeugerpfade).
  Billing: BillingProfile (individueller Prozentsatz pro Business, Admin-konfigurierbar) + Invoice.
  In Stufe 2 kommt ein Auctions-Modul hinzu (F9). Matching als Domain Service in Orders integriert.
  `ApplicationModules.verify()` als Grenz-Enforcement. Inter-Modul-Kommunikation über explizite Public APIs.
- **Hexagonale Architektur**: Entschieden — ADR-0006. Interne Modulstruktur mit Primary/Secondary Ports.
  Primary Port = Modulith-API. Domain-Objekte dürfen pragmatisch `@Entity` tragen.
- **DDD taktische Patterns**: Entschieden — dokumentiert in Kapitel 8 (kein separates DD).
  Aggregates, Value Objects, Typed IDs, Domain Services. Keine Domain Events.
- **Aggregates pro Modul** (definiert in Kapitel 5, Level 2):
  - *Identity*: Participant (Aggregate), Business (Aggregate), VerificationDocument (VO)
  - *Orders*: SellOrder (Aggregate), BuyOrder (Aggregate), ProductParameters (Shared VO), Money (VO),
    Quantity (VO), PriceLogic (VO), MatchingService (Domain Service — Stufe 2)
  - *Deals*: Deal (Aggregate, mit initialPrice als eingefrorenem Preis), NegotiationEntry (VO)
  - *Contracts*: Contract (Aggregate), ContractSnapshot (VO — eingefrorene Konditionen+Business-Daten)
  - *Fulfillment*: Fulfillment (Aggregate — Stufe 3, Details TBD)
  - *Billing*: BillingProfile (Aggregate — Prozentsatz pro Business), Invoice (Aggregate — Gebühr pro Contract)
  - *Auctions* (Stufe 2, F9): Noch nicht ausmodelliert — wird mit Implementierung erarbeitet
- **DealSnapshot entfernt**: Kein vollständiger Snapshot im Deal. Nur `initialPrice` wird eingefroren.
  Während der Verhandlung liest Deals live aus Orders und Identity. ContractSnapshot ist der einzige
  vollständige, immutable Snapshot (bei Contract-Erstellung).
- **Modulabhängigkeiten**: Orders→Identity, Deals→Orders+Identity+Contracts, Fulfillment→Contracts,
  Billing→Contracts. Contracts hat KEINE direkte Abhängigkeit zu Identity (Daten kommen als Parameter).
- **CQRS**: Entschieden — DD-0004. Getrennte Command/Query-Pfade, Query bypassed Domain.
  Cross-Modul-Queries: 3-Stufen-Strategie (strikt → Batch → Reporting-Modul).
- **Bounded Contexts**: Noch offen — kann inkrementell ergänzt werden wenn der Schmerz entsteht.
  Modulith ist Grundlage; BC geht weiter (eigene Datenmodelle je Kontext).

## Zentrale Constraints (Kurzform, bei Entscheidungen beachten)
- **Team**: 1 Entwickler + 1 PO, kein Budget anfangs
- **Backend**: Spring Boot + Kotlin (Vorerfahrung, komplexe Domänenlogik)
- **Frontend-Split**: Zwei getrennte Anwendungen — Landing Page (Next.js, CDN) + Web App (Vite + React SPA), Subdomain-Routing (ADR-0004)
- **Frontend**: Landing Page: Next.js SSG (DD-0003); Web App: Vite + React SPA + TanStack Router + TanStack Query + Zustand + i18next (DD-0005); TypeScript Pflicht; kein Angular, kein Vue.js
- **APIs**: REST
- **i18n**: Von Anfang an vorsehen, MVP nur Englisch
- **SEO**: Nur LandingPage, nicht die App
- **Echtzeit**: Zustandsbehaftet, Echtzeit-Kanal nötig (WebSockets/SSE)
- **Kein E-Commerce-Framework** (Geschäftsmodell zu verschieden)
- **Open Source** bevorzugt (kein Lizenz-Budget)
- **Datenbank**: Noch offen (ACID-Anforderungen)
- **Infrastruktur**: Noch offen
- **Regulatorik**: Ungeklärt (Vermittlerrolle), DSGVO Pflicht
- **Nutzerzahlen**: J1=500, J2=1.500, J3=5.000 (noch zu validieren)
- **Plattformgebühr**: Prozentuale Transaktionsgebühr pro Trade (F5), gilt auch für Auktionen (F9). MVP rechnungsbasiert, langfristig Zahlungsdienst-Integration. Regulatorisch getrennt von Escrow.
- **Escrow**: Nicht im MVP, aber Architektur muss spätere Payment-Domäne ermöglichen (F8)
- **Auktionen (F9, Stufe 2)**: 5 Auktionstypen (Englisch, Holländisch, Erstpreis, Vickrey, Terminauktion). Seller erstellt, Buyer bietet. Minimumpreis, optionaler BuyOut, Zeitlimit. Auction → Contract direkt (kein Deal Draft). Eigenständiges Auctions-Modul.

## Decision Records
- **ADR** (Architecture Decision Record): High-impact, costly-to-reverse decisions affecting the architecture profile
- **DD** (Design Decision): Team-level decisions for consistency/maintainability, relatively easy to change
- Templates: `decisions/adr/ADR-0000-template.adoc` and `decisions/dd/DD-0000-template.adoc`
- Format: AsciiDoc, numbered sequentially (ADR-0001, DD-0001, etc.)
- Included in arc42 Chapter 9 via AsciiDoc `include::` directives

## Diagrams
- **UML diagrams**: PlantUML (`.puml` files in `diagrams/uml/`)
- **C4 architecture diagrams**: Structurizr DSL (`diagrams/c4/workspace.dsl`)
- `.puml` and `workspace.dsl` are the **Source of Truth**
- **Rendering**: On-the-fly via Kroki at build time (DD-0002) — keine SVG-Dateien im Repo
- **Lokal**: VS Code AsciiDoc Extension mit Kroki-Integration
- **CI**: GitHub Actions mit Kroki Service Container
- **Einbindung PlantUML** in AsciiDoc: `[plantuml,format=svg]` + `include::{diagrams-dir}/uml/datei.puml[]`
- **Einbindung Structurizr** in AsciiDoc: `[structurizr,view-key=VIEW_KEY,format=svg]` + `include::{diagrams-dir}/c4/workspace.dsl[]`
- **C4-Modell (workspace.dsl)**: Enthält Personen (Explorer, Participant, Admin), CX-System mit Containern (Landing Page, Web App, Backend, DB), externe Systeme, drei Views: `business_context` (System Context), `technical_context` (Container View), `backend_modules` (Component View — 6 Backend-Module)

## Documentation Format & Conventions
- **Format**: AsciiDoc (`.adoc`)
- **Master document**: `arc42/arc42.adoc` (includes all chapters)
- **Shared attributes**: `styles/attributes.adoc`
- **Rendering**: GitHub Actions builds HTML + PDF, published to `docs-rendered` branch
- **Language**: Documentation is in German
- **Line length**: 120 chars for `.adoc`/`.md`, 140 chars for `.puml`/`.dsl`
- **Indentation**: 2 spaces everywhere
- **Line endings**: LF

## Existing ADRs
- ADR-0001: Docs-as-Code (Accepted)
- ADR-0002: arc42 as documentation structure (Accepted)
- ADR-0003: Monorepo strategy — docs + app code in one repository (Accepted)
- ADR-0004: Frontend split — two separate apps (Landing Page + Web App) (Accepted)
- ADR-0005: Modulith mit Spring Modulith (Accepted)
- ADR-0006: Hexagonale Architektur als interne Modulstruktur (Accepted)

## Existing DDs
- DD-0001: PlantUML + Structurizr for diagram tooling (Accepted)
- DD-0002: Rendering & publication strategy — SVG + PDF via GitHub Actions (Accepted)
- DD-0003: Landing Page technology — Next.js SSG, CDN deployment, own DB for leads (Accepted)
- DD-0004: CQRS-Muster für Lesezugriffe (Accepted)
- DD-0005: Web App Technologie — Vite + React SPA, TanStack Router, TanStack Query, Zustand, i18next (Accepted)
- DD-0006: UI-Komponentenstrategie — shadcn/ui + Base UI + Tailwind CSS v4 (Accepted)

## arc42 Chapter Status
- 01 Introduction & Goals: Fertig (Intro, Ziele, 1.1 Anforderungsübersicht mit Use-Case-Diagramm + Akteurstabelle, 1.2 Qualitätsziele, 1.3 Stakeholder)
- 02 Architecture Constraints: Fertig (Technische, Organisatorische Randbedingungen, Konventionen)
- 03 System Scope & Context: Fertig (Fachlicher Kontext mit C4 System Context, Technischer Kontext mit C4 Container View, offene Entscheidungen dokumentiert)
- 04 Solution Strategy: In Arbeit (Qualitätsziel-Tabelle, Technologieentscheidungen inkl. Backend-Architektur
  (Modulith + Hexagonal + DDD + CQRS), Top-Level-Zerlegung, Escrow-Prinzipien, Organisatorische Entscheidungen,
  Release-Strategie mit MVP-Stufung)
- 05 Building Block View: In Arbeit (Einleitung + Level 1 fertig: 6 MVP-Backend-Module als White Box mit C4 Component View,
  Black-Box-Beschreibungen und Modul-Abhängigkeiten; Level 2 fertig: Aggregates/VOs/Domain Services pro Modul,
  übergreifendes ER-Diagramm (PlantUML). Contracts + Billing als eigenständige Module.)
- 06 Runtime View: In Arbeit (7 fachliche Prozesse beschrieben, technische Sicht ausstehend)
- 07 Deployment View: TODO
- 08 Cross-Cutting Concepts: In Arbeit (Rollenmodell + Berechtigungsmatrix fertig; DDD-Patterns, Zustandsmaschinen,
  CQRS, Teststrategie dokumentiert; Plattformgebühren + Fragenkatalog dokumentiert; DSGVO + Vertragsrecht TODO)
- 09 Architecture Decisions: Fortlaufend (enthält ADR-0001 bis ADR-0006, DD-0001 bis DD-0005)
- 10 Quality Requirements: TODO
- 11 Risks & Technical Debt: In Arbeit (Offene regulatorische Einordnung)
- 12 Glossary: Fortlaufend (Domänenbegriffe werden laufend ergänzt)

## arc42 Strukturprinzipien (aus Diskussion gelernt)
- **Kapitel 1** enthält: Kurzbeschreibung funktionaler Anforderungen (F1–F8), Use-Case-Diagramm, Akteurstabelle (kurz), Qualitätsziele, Stakeholder — kein Architekturkonzept
- **Kapitel 3** enthält: Fachlicher Kontext (C4 System Context — CX als Black Box) + Technischer Kontext (C4 Container View — Landing Page, Web App, Backend mit Protokollen). Beide Diagramme aus `workspace.dsl` via Structurizr/Kroki. Keine redundanten Tabellen wenn Infos bereits im Diagramm stehen.
- **Kapitel 8** enthält: Querschnittliche Konzepte wie Rollenmodell/Berechtigungslogik, DDD-Patterns, Zustandsmaschinen, CQRS, Teststrategie, DSGVO, Vertragsrecht
- Kein Inhalt doppelt pflegen — Single Source of Truth, Querverweise statt Duplikation

## Release-Strategie & Feature-Nummern
- **Prinzip**: "Design for the future, build for today" — volles Datenmodell ab erstem Backend-Deployment,
  vereinfachter UI-Pfad. Meilensteine unterscheiden sich im UI-Funktionsumfang, nicht im Datenbankschema.
- **Meilensteine**:
  - M1: Architektur & Anforderungen (Dokumentation, ADRs, Domänenmodell)
  - M2: Landing Page + Registrierung (Explorer → Guest)
  - M3: Web App mit Verification Center (Business-Verifizierung, lesender Marktzugriff)
  - M4: MVP — Trading-Features (F2–F5: Orders, Deals, Preishistorie, Plattformgebühren)
  - M5 ff.: Stufe 2 (F6 Matching, F9 Auktionen, Verhandlungs-UI, PSP), Stufe 3 (F7 Fulfillment, F8 Escrow)
- **MVP-Scope**: F1–F5 (über Meilensteine 2–4 ausgerollt)
- Dokumentiert in Kapitel 4 (`[[release-strategie]]`) und Kapitel 1 (Feature-Tabelle)

## Working Process
- Existing information from Canva boards and PowerPoint presentations needs to be merged
- Process: First draft chapters unbiased (from discussion), then reconcile with existing materials
- **Glossar-Regel**: Neue projektspezifische Fachbegriffe werden immer direkt in Kapitel 12 (Glossar) hinterlegt
