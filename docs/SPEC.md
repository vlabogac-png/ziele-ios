# Ziele App – Spezifikation

Stand: 14.10.2026 · Status: Entscheidungen getroffen (SwiftUI), bereit für Phase 1

---

## 1. Konzept

### Problem
Tagesplaner und Habit-Tracker existieren getrennt. Tagesaufgaben hängen nicht an den großen Zielen.

### Lösung
Eine Kette, in der jede Ebene auf der nächsthöheren aufbaut:

```
Vision (Warum?)
  └─ 12-Wochen-Zyklus: 1–3 Ziele (Lag, messbar)
       └─ Taktiken je Ziel (Lead, steuerbar, mit Wochen-Zuordnung)
            └─ Woche: Taktiken der Woche + Score
                 └─ Tag: 1 Hauptziel + 2 Ziele + 3–4 To-dos
```

### Prinzipien aus dem 12-Week-Year
1. **12 Wochen = ein „Jahr“.** Kurzer Horizont erzeugt Dringlichkeit. Keine Jahres-, Quartals- oder Monatsebene.
2. **Vision** oben: langfristig + 3 Jahre. Emotionaler Anker, keine Zahlen nötig.
3. **Lag vs. Lead:** Ziele sind Ergebnisse (76 kg, 90 Posts) = Lag. Taktiken sind Handlungen (3× Gym/Woche) = Lead. Gesteuert und gemessen wird primär Lead.
4. **Execution Score:** pro Woche = erledigte Taktik-Instanzen ÷ geplante Taktik-Instanzen. **≥ 85 % = Woche gewonnen.**
5. **Wöchentlicher Rhythmus:** Score → Review → nächste Woche planen.
6. **Woche 13:** Pause, Review, Feiern, nächsten Zyklus planen.
7. **Zeitblöcke (optional):** 1 Strategieblock/Woche (~3 h), Pufferblöcke, 1 Breakout-Block.

### Zeiträume
- Ein Zyklus startet an dem Tag, an dem der Nutzer beginnt (nicht am Kalenderquartal).
- Zyklus = 12 Wochen + Woche 13. Wochen zählen ab Startdatum (W1 = Starttag + 6 Tage).

---

## 2. Screens (Zielbild)

Navigation: Tab-Leiste mit 4 Tabs: **Heute · Ziele · Taktiken · Review**
(offene Entscheidung, siehe §6: Tab 3 = „Habits/Taktiken“ oder „Score“)

| # | Screen | Zweck | Inhalt |
|---|---|---|---|
| 0 | Onboarding | Ersten Zyklus anlegen | Vision (Freitext) → 1–3 Ziele (Titel, Einheit, Startwert, Zielwert) → Taktiken je Ziel (Titel, Typ, Häufigkeit, Wochen). Später mit KI-Unterstützung. |
| 1 | Tag planen (morgens) | Tag aus der Woche ableiten | Oben: „Blick auf die Woche“ (Taktiken der Woche + aktueller Score). Darunter: **Hauptziel (muss)**, **2 Ziele (sollte)**, **3–4 To-dos**. Hauptziel/Ziele optional aus Taktiken wählbar (Picker) oder frei. Button „Tag starten“. |
| 2 | Heute | Tag abarbeiten | Datum, Tag x/84, Fortschrittsbalken, Hauptziel-Karte, Ziele, To-dos, **Taktiken heute** (abhaken / Wert eintragen, z. B. Protein 96/140 g). Button „Abend reflektieren“. |
| 3 | Abendreflexion | Tag abschließen | Kurzbilanz (Hauptziel ✓, x/6 erledigt, Taktiken x/y). 4 Felder: **Was war gut? · Dankbar für · Optimieren · Notiz für morgen**. Offene Ziele „auf morgen schieben“. Notiz erscheint morgen in Tag planen. |
| 4 | Ziele (Zyklus) | Überblick | Vision oben. 1–3 Ziele mit Lag-Fortschritt (Zahl + Balken). **Score-Verlauf W1–W12** (Balken, 85 %-Linie). Aktuelle Woche hervorgehoben. |
| 5 | Wochenreview | Woche bewerten | **Score in %** groß, Verlauf, Taktiken der Woche mit Erfüllung, Tage geplant x/7. 2–3 Fragen: Was lief gut? Was hat gebremst? Was nehme ich mit? → „Woche planen“. Link „Als Karte teilen“. |
| 6 | Woche planen | Woche aus Zyklus ableiten | Oben: „Blick auf den Zyklus“ (Ziele + Lag-Stand). Taktiken der Woche (aus Zyklusplan vorbelegt) prüfen/anpassen, optional Tagen zuordnen. Optional Zeitblöcke. Button „Woche starten“. |
| 7 | Taktiken (ehem. Habits) | Lead-Tracking | Wochenraster (Mo–So) je Taktik, Serien, Wert-Taktiken mit Mini-Verlauf. Neue Taktik hinzufügen (schrittweise, nicht alles auf einmal). |
| 8 | Woche 13 | Zyklus abschließen | Zyklus-Score Ø, Lag-Ergebnisse vs. Ziel, Reflexion, „Neuen Zyklus planen“. |
| 9 | Share-Karte 9:16 | Social Media | „Woche 3 / 12 · Score 87 %“, Ziele, Taktik-Raster, Handle. Export als Bild. |

Mockups 1–3, 4–7, 9 existieren als HTML (`design/screens/`). 0 und 8 fehlen noch.

### Flows
- **Täglich:** Tag planen → Heute → Abendreflexion
- **Wöchentlich:** Wochenreview → Woche planen → Tag planen
- **Zyklus:** Onboarding → 12 Wochen → Woche 13 → neuer Zyklus

---

## 3. Datenmodell (Vorschlag)

```ts
type ID = string;
type ISODate = string; // "2026-10-14"

interface Vision { id: ID; longTerm: string; threeYear?: string; updatedAt: string }

interface Cycle {
  id: ID;
  startDate: ISODate;          // Tag 1 von W1
  status: 'active' | 'week13' | 'done';
}

interface Goal {                // Lag
  id: ID; cycleId: ID; order: 1 | 2 | 3;
  title: string;                // "90 Posts"
  unit?: string;                // "Posts", "kg"
  startValue?: number; targetValue?: number; currentValue?: number;
}

interface Tactic {              // Lead
  id: ID; goalId: ID;
  title: string;                // "Gym Ganzkörper"
  kind: 'once' | 'daily' | 'weekly';
  timesPerWeek?: number;        // weekly: 3
  weeks: number[];              // 1..12
  valueTarget?: number; valueUnit?: string; // Protein: 140 g
  active: boolean;              // schrittweise freischalten
}

interface TacticLog { tacticId: ID; date: ISODate; done: boolean; value?: number }

interface DayPlan {
  date: ISODate;
  main: PlanItem;               // Hauptziel (muss)
  secondary: PlanItem[];        // max 2 (sollte)
  todos: { text: string; done: boolean }[]; // max 4
}
interface PlanItem { text: string; tacticId?: ID; done: boolean }

interface DayReflection { date: ISODate; good: string; grateful: string; improve: string; noteForTomorrow: string }

interface WeekReview { cycleId: ID; week: number; wentWell: string; blocked: string; takeaway: string }
```

### Score-Berechnung
- Geplante Instanzen pro Woche: `daily` = 7, `weekly` = timesPerWeek, `once` = 1 (nur in zugeordneter Woche).
- Erledigt: Logs mit `done = true` (Wert-Taktik: done, wenn `value >= valueTarget`).
- `score = erledigt / geplant`, gerundet auf ganze %. Ziel ≥ 85 %.
- Zusätzlich anzeigen: „Tage geplant“ und „Hauptziele erledigt“ (nicht im Score).

---

## 4. Tech-Stack (bestätigt 14.10.2026)
- **SwiftUI nativ**, nur iPhone, iOS 18+ (vom Nutzer gewählt statt Expo)
- Lokale Daten: **SwiftData**. Modelle von Anfang an CloudKit-tauglich (alle Felder optional oder mit Default, keine Unique-Constraints), damit iCloud-Sync und Backup später nur ein Schalter sind
- Benachrichtigungen: lokal über `UserNotifications`, kein Server
- Share-Karte: `ImageRenderer`
- Später: iCloud-Sync über CloudKit (braucht bezahlten Apple-Developer-Account). KI braucht weiterhin einen Proxy (z. B. Supabase Edge Function), API-Key nie in der App

---

## 5. Roadmap
| Phase | Inhalt |
|---|---|
| 1 ✓ | Projekt-Setup, Design-Tokens, Tab-Navigation, Tag planen / Heute / Abendreflexion mit lokalen Daten, Benachrichtigungen morgens + abends, Tage der Woche nachtragen — **fertig 14.10.2026** (Abweichungen siehe unten) |
| 2 ✓ | Zyklus, Vision, Ziele mit Kennzahlen, Taktiken (laufend hinzufügen/pausieren), Score pro Taktik und gesamt, Taktiken- und Ziele-Tab, Onboarding mit KI auf dem iPhone — **fertig 15.10.2026** |
| 3 ✓ | Wochenreview, Woche planen (3 Hauptziele + weitere Ziele), Wochenziele in Tag planen/Heute, Erinnerung „Wochenplanung“, Woche 13 (Rückblick + neuen Zyklus planen), Hinweise „Zeit für eine neue Gewohnheit?“ / „Weniger ist mehr“ — **fertig 15.10.2026** |
| 4 ✓ | Share-Karte als Bild exportieren (9:16, Hell/Dunkel, Handle, Teilen-Menü), Dark Mode final — **fertig 15.10.2026** |
| 4b ✓ | Onboarding neu, Start an jedem Tag, Abhaken mit Haptik/Ton — **fertig 16.10.2026** |
| 5 | Accounts, Sync, KI-Onboarding (Vision → Ziele → Taktiken) |

### Phase 1: Abweichungen und Entscheidungen beim Bauen
- Look nach Mockups: H1 ist der Tag („Mittwoch“ / „Mi, 14.10.“), Breadcrumb endet im Screen-Namen; Hauptziel-Karte mit Rahmen; „Abend reflektieren“ als Rahmen-Button.
- Woche in Phase 1 = Mo–So; ab Phase 2 ab Zyklusstart (Code nimmt bereits einen Anker).
- Gestartete Tage bleiben über „Plan bearbeiten“ änderbar. Gestern lässt sich auch über die Wochengrenze hinweg noch abschließen.
- Übertrag: jeder offene Eintrag einzeln wählbar (Standard: alle). Erneutes Öffnen der Reflexion behält die frühere Auswahl. Wird ein früherer Tag abgeschlossen, landen offene Einträge im heutigen Tag.
- Erinnerungen werden 30 Tage im Voraus geplant (60 von 64 iOS-Plätzen), damit sie auch nach einer Pause weiterkommen. *(Ab Phase 3: 28 Tage + 4 × Wochenplanung = 60.)*
- Abendreflexion zeigt 2 statt 3 Kacheln (Habits kommt mit Taktiken in Phase 2).
- Bundle-ID `de.vladik.ziele`, App-Name „Ziele“ (vor App-Store-Start änderbar).

### KI-Onboarding (Phase 5)
Geführte Karten statt freiem Chat: Vision → 3–5 Rückfragen (Antwort-Chips) → KI schlägt 1–3 Ziele (JSON: title, unit, start, target) + Taktiken vor → Nutzer bestätigt/editiert. Backend-Proxy mit Login-Pflicht und Nachrichtenlimit. Gesundheitsbezogene Ziele = sensible Daten → Einwilligung einholen, Minimal-Daten senden. Manuelle Zielsetzung bleibt immer möglich.

---

## 6. Entscheidungen (14.10.2026)
1. Tab 3 = **Taktiken-Tab** (Raster). Score steht in Ziele und Review. *(Claudes Entscheidung, änderbar)*
2. Tech-Stack: **SwiftUI** *(Nutzer)*
3. Zeitblöcke: **später** *(Claudes Entscheidung)*
4. Accountability-Partner: **später** *(Claudes Entscheidung)*
5. Zielgruppe: **zuerst der Nutzer selbst**, eventuell später App Store. Kein Account, keine Bezahlschranke, kein Onboarding für Fremde, bis das entschieden ist. Erfolg = ein ganzer Zyklus inkl. Woche 13 mit der App, ohne Rückfall auf Notion/Zettel. *(Nutzer)*

---

## 7. Anforderungen aus der Markt-Recherche (14.10.2026)
Echte 12-Week-Year-Apps (Twelve, 12WKS, Anygoal, Achieve) haben keinen Tagesteil. Die Kette Vision → Tag mit Abendreflexion ist der Unterschied. Häufigste Abbruchgründe bei Habit- und Ziel-Apps und was wir dagegen tun:

| Abbruchgrund | Unsere Antwort |
|---|---|
| Benachrichtigungen kommen nicht, falsch oder lassen sich nur alle abschalten | **Tägliche Benachrichtigungen sind Pflicht** *(Nutzer)*: Tag planen (morgens), Abendreflexion (abends), Wochenreview (Sonntag). Jede einzeln an/aus mit eigener Uhrzeit. Keine weiteren Benachrichtigungen. Fällt weg, wenn der Schritt schon erledigt ist |
| Vergessenes Abhaken lässt sich nicht nachtragen | Tage der laufenden Woche bleiben editierbar (Plan, Erledigt-Status, Taktik-Logs) |
| Verlorene Serie oder schlechter Score führt zum Aufgeben | Keine Strafen. Bei Score < 65 % zwei Wochen in Folge schlägt Woche planen vor, Taktiken zu reduzieren |
| Zu viele Habits auf einmal | Taktiken schrittweise freischalten (`active`), Hinweis ab mehr als 6 aktiven Taktiken |
| Zu viel Planen, zu wenig Tun | Tag planen in unter 1 Minute, Vorbelegung aus Woche und Notiz von gestern |
| Datenverlust beim Handywechsel | CloudKit-taugliche Modelle ab Phase 1, bis Sync kommt: JSON-Export in den Einstellungen |
