# Ziele

Eine kleine iPhone-App für Ziele im 12-Wochen-Rhythmus. Entstanden ist sie, weil Notion und Zettel für diese Methode auf Dauer zu umständlich waren. Seit Oktober 2026 ist die App im täglichen Einsatz.

<p>
  <img src="bilder/heute.png" width="200" alt="Heute">
  <img src="bilder/ziele.png" width="200" alt="Ziele">
  <img src="bilder/taktiken.png" width="200" alt="Taktiken">
  <img src="bilder/karte.png" width="200" alt="Wochenkarte">
</p>

## Was die App macht

Man schreibt eine Vision auf und wählt höchstens drei Ziele für zwölf Wochen. Jedes Ziel bekommt eine Kennzahl und ein paar Taktiken, also Dinge, die man regelmäßig tut. Morgens plant man den Tag, abends hakt man ab. Aus den Haken entsteht ein Wochenscore, und die Woche lässt sich als Bild für die Instagram-Story teilen.

Die App erinnert morgens ans Planen und abends ans Abhaken. Sonntags kommt die Planung der nächsten Woche dran.

Beim Einrichten schlägt Apples KI direkt auf dem Gerät passende Ziele vor (Foundation Models). Ohne Apple Intelligence zeigt die App eine feste Liste.

## Technik

SwiftUI und SwiftData für iOS 26. Die Logik für Wochen, Scores und Erinnerungen steckt im Swift-Paket `Packages/ZieleCore` und ist mit Tests abgedeckt. Das Xcode-Projekt entsteht mit XcodeGen aus `project.yml`. Programmiert wurde sie mit Claude Code.

## Starten

```bash
brew install xcodegen
xcodegen
open Ziele.xcodeproj
```

Die Tests laufen ohne Simulator:

```bash
swift test --package-path Packages/ZieleCore
```

Wer es genauer wissen will, findet die ganze Beschreibung in `docs/SPEC.md`.
