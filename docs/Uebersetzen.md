# Kinetic übersetzen

Alle Texte der App stehen in `Resources/Localizable.xcstrings`. Quellsprache ist Deutsch; der Schlüssel ist der
deutsche Text. Der Katalog lässt sich in Xcode bequem bearbeiten (Datei öffnen, Sprache links wählen).

## Neue oder geänderte Texte

1. Im Quelltext Texte für die Oberfläche so schreiben, dass Swift sie findet:
   in SwiftUI direkt als Literal (`Text("…")`, `Button("…")`), sonst `String(localized: "…")`.
   Keine Sätze aus Bausteinen zusammensetzen – lieber ganze Sätze, gern mit Platzhaltern („Verbunden: \(name)“).
2. `Scripts/update-strings.sh` – holt neue Texte in den Katalog („new“), entfernte werden „stale“.
3. Übersetzen (Xcode oder direkt im JSON), Status auf „translated“.
4. `Scripts/build-app.sh` – die Übersetzungen landen als `<Sprache>.lproj` in der App.

## Sprachen

Deutsch (Quelle), Englisch und alle Sprachen des App Stores sowie alle EU-Amtssprachen:
ar, bg, ca, cs, da, el, en, es, et, fi, fr, ga, he, hi, hr, hu, id, it, ja, ko, lt, lv, ms, mt, nb, nl, pl,
pt-BR, pt-PT, ro, ru, sk, sl, sv, th, tr, uk, vi, zh-Hans, zh-Hant.

Die Übersetzungen außer Deutsch und Englisch sind maschinell erstellt und noch nicht von Muttersprachlern
geprüft. Verbesserungen sind sehr willkommen – siehe [CONTRIBUTING.md](../CONTRIBUTING.md).

## Regeln

- Platzhalter (`%@`, `%lld`, `%1$@`) unverändert übernehmen.
- Produktnamen nicht übersetzen: Kinetic, SpaceMouse, 3Dconnexion, Miro, Goodnotes, Kandinsky, Bauhaus.
- macOS-Begriffe (Systemeinstellungen, Bedienungshilfen, Eingabeüberwachung …) so, wie Apple sie in der jeweiligen
  Sprache nennt.
- App-Store-Texte: `AppStore/metadata/<Code>.json`, Längengrenzen beachten (Name und Untertitel 30, Werbetext 170,
  Stichwörter 100 Zeichen).
