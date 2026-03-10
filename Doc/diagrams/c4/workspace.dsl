workspace "Caviar Exchange" "C4-Modell fuer die Caviar Exchange Plattform" {

  model {
    // === Personen (Akteure) ===
    explorer = person "Explorer" "Anonymer Besucher der Landing Page. Kann sich registrieren und Lead-Daten hinterlassen."
    participant = person "Participant" "Verifizierter Nutzer der Web App (Guest, Buyer, Seller, Business Admin). Handelt im Auftrag eines Business."
    admin = person "Admin" "Plattform-Administrator. Prueft Verifizierungsantraege und verwaltet Teilnehmer."

    // === Zentrales System ===
    cx = softwareSystem "Caviar Exchange" "B2B-Handelsplattform fuer Kaviar. Ermoeglicht Verifizierung, Order-Management, Matching und Contract-Abschluss." {
      landingPage = container "Landing Page" "Oeffentliche Website fuer Marketing und Lead-Erfassung. Statisch generiert." "Next.js SSG"
      webApp = container "Web App" "Geschuetzte Anwendung fuer Handel, Verifizierung und Business-Verwaltung." "React / TypeScript"
      backend = container "Backend" "Serverseitige Geschaeftslogik: Order-Management, Matching, Contracts, Verifizierung." "Spring Boot / Kotlin" {
        identityModule = component "Identity" "Participant-Verwaltung, Business-Management, Verifizierung (KYB/KYC), Dokumentenverwaltung im Verification Center." "Spring Modulith Module"
        ordersModule = component "Orders" "Erstellung und Verwaltung von Buy/Sell Orders. Matching-Algorithmus fuer kompatible Gegenorders." "Spring Modulith Module"
        dealsModule = component "Deals" "Deal Draft, Verhandlung (Offer/CounterOffer), Bestaetigung. Delegiert Contract-Erzeugung an Contracts-Modul." "Spring Modulith Module"
        contractsModule = component "Contracts" "Verwaltung verbindlicher Vertraege zwischen Businesses. Entsteht aus Deals, kuenftig auch aus Auktionen (F9)." "Spring Modulith Module"
        fulfillmentModule = component "Fulfillment" "Lieferung, Abnahme, Dispute-Handling." "Spring Modulith Module"
        billingModule = component "Billing" "Gebuehrenberechnung, BillingProfile (individueller Prozentsatz pro Business), Rechnungserstellung. MVP rechnungsbasiert, spaeter PSP-Anbindung." "Spring Modulith Module"
      }
      mainDb = container "Datenbank" "Persistenz fuer Nutzer, Businesses, Orders, Contracts und Verifizierungsdaten." "" "Database"
    }

    // === Externe Systeme (MVP) ===
    emailService = softwareSystem "E-Mail-Service" "Transaktionaler E-Mail-Versand (z.B. Resend, SendGrid). Versendet Statusbenachrichtigungen und Systemhinweise." "External"
    newsletterService = softwareSystem "Newsletter-Dienst" "E-Mail-Versand fuer Newsletter an gesammelte Leads (Phase 1, Landing Page)." "External"
    cdn = softwareSystem "CDN / Hosting" "Content Delivery Network fuer die statisch generierte Landing Page (z.B. Vercel, Cloudflare Pages)." "External"
    leadDb = softwareSystem "Lead-Datenbank" "Managed Database fuer Lead-Daten der Landing Page (z.B. Vercel Postgres, Supabase, Neon). Getrennt von der Haupt-DB." "External"

    // === Externe Systeme (Zukunft, nicht MVP) ===
    psp = softwareSystem "Payment Service Provider" "Lizenzierter Zahlungsdienstleister (z.B. Stripe, PayPal) fuer den automatisierten Einzug der Plattformgebuehr (F6, Stufe 2). CX verarbeitet keine Kartendaten." "External"
    escrow = softwareSystem "Escrow Service" "Treuhaenderische Zahlungsabwicklung zwischen Buyer und Seller (F5). Erfordert BaFin-Lizenz oder lizenzierten Partner. Regulatorisch getrennt von Plattformgebuehr." "External"

    // === Beziehungen: Business Context (fachlich) ===
    explorer -> cx "Besucht Landing Page, registriert sich, hinterlaesst Lead-Daten"
    participant -> cx "Erstellt Orders, laedt Dokumente hoch, bestaetigt Deals, verwaltet Business"
    admin -> cx "Prueft Verifizierungsantraege, verwaltet Teilnehmer und Businesses"
    cx -> emailService "Versendet transaktionale Benachrichtigungen"
    cx -> newsletterService "Versendet Newsletter an Leads"
    cx -> cdn "Liefert statische Landing Page aus"
    cx -> leadDb "Speichert und liest Lead-Daten"
    cx -> psp "Kuenftig: Automatisierter Gebuehreneinzug (F6, Stufe 2)"
    cx -> escrow "Kuenftig: Treuhaenderische Zahlungsabwicklung (F5)"

    // === Beziehungen: Technical Context (Container-Ebene) ===
    explorer -> landingPage "Besucht Landing Page, fuellt Kontaktformular aus" "HTTPS"
    participant -> webApp "Nutzt Handelsfunktionen und Verifizierung" "HTTPS"
    admin -> webApp "Administriert Plattform" "HTTPS"

    webApp -> backend "API-Aufrufe" "REST / HTTPS"
    backend -> webApp "Echtzeit-Benachrichtigungen" "WebSockets / SSE"
    backend -> mainDb "Liest und schreibt Geschaeftsdaten" "SQL / JDBC"
    backend -> emailService "Versendet transaktionale E-Mails" "REST API"

    landingPage -> leadDb "Speichert Lead-Daten" "SQL (Serverless Function)"
    landingPage -> newsletterService "Versendet Newsletter" "REST API (Serverless Function)"
    cdn -> landingPage "Liefert statische Assets aus" "HTTPS"

    backend -> psp "Kuenftig: Gebuehreneinzug" "REST API / Webhooks"
    backend -> escrow "Kuenftig: Treuhandabwicklung" "TBD"

    // === Beziehungen: Component-Ebene (Backend-Module) ===
    ordersModule -> identityModule "Prueft Verifizierungsstatus des Business"
    dealsModule -> ordersModule "Liest Order-Daten, aendert Order-Status bei Bestaetigung"
    dealsModule -> identityModule "Liest Business-Daten fuer Anzeige und Contract-Erzeugung"
    dealsModule -> contractsModule "Erzeugt Contract bei Deal-Bestaetigung"
    fulfillmentModule -> contractsModule "Liest Contract-Daten"
    billingModule -> contractsModule "Liest Contract-Daten fuer Gebuehrenberechnung"

    identityModule -> mainDb "Liest und schreibt Verifizierungsdaten" "SQL / JDBC"
    ordersModule -> mainDb "Liest und schreibt Order-Daten" "SQL / JDBC"
    dealsModule -> mainDb "Liest und schreibt Deal-Daten" "SQL / JDBC"
    contractsModule -> mainDb "Liest und schreibt Contract-Daten" "SQL / JDBC"
    fulfillmentModule -> mainDb "Liest und schreibt Fulfillment-Daten" "SQL / JDBC"
    billingModule -> mainDb "Liest und schreibt Billing-Daten" "SQL / JDBC"

    identityModule -> emailService "Versendet Verifizierungsbenachrichtigungen" "REST API"
    dealsModule -> emailService "Versendet Deal-Benachrichtigungen" "REST API"
  }

  views {
    // Fachlicher Kontext: CX als Black Box
    systemContext cx "business_context" "Fachlicher Kontext — Caviar Exchange als Black Box mit externen Kommunikationspartnern" {
      include *
      autolayout lr
    }

    // Technischer Kontext: Container mit Protokollen
    container cx "technical_context" "Technischer Kontext — Interne Struktur mit technischen Kanaelen und Protokollen" {
      include *
      autolayout lr
    }

    // Building Block View Level 1: Backend-Module
    component backend "backend_modules" "Building Block View Level 1 — Backend-Module und ihre Abhaengigkeiten" {
      include *
      autolayout lr
    }

    styles {
      element "Software System" {
        shape roundedbox
        background "#438DD5"
        color "#ffffff"
      }
      element "Container" {
        shape roundedbox
        background "#438DD5"
        color "#ffffff"
      }
      element "Database" {
        shape cylinder
        background "#438DD5"
        color "#ffffff"
      }
      element "Person" {
        shape person
        background "#08427B"
        color "#ffffff"
      }
      element "External" {
        background "#999999"
        color "#ffffff"
      }
    }
  }
}
