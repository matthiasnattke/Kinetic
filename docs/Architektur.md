# Architektur

```
USB-Display ──HID-Reports──▶ HIDTouchService ──TouchReport──▶ FrameAssembler ──Kontakte──▶ GestureEngine
                                (IOHIDManager)                  (Hybrid-Frames)              (Standard / Zeichnen)
                                                                                                   │
                       macOS ◀──CGEvent── EventPoster ◀──GestureOutput + ScreenMapping ───────────┘
```

## Warum keine Driver Extension

Herstellertreiber bringen oft eine DriverKit-Erweiterung mit, die das USB-Gerät belegt und die Daten selbst liest.
Für ein Standard-Digitizer-Gerät ist das nicht nötig: Ohne solche Erweiterung bindet macOS das Display an seinen
eigenen HID-Treiber, und eine normale App kann es mit `IOHIDManager` öffnen. Vorteile:

- keine Sonderfreigabe von Apple (DriverKit-Entitlements), keine Systemerweiterung
- Installation = App kopieren; Entfernen = App löschen
- Fehler führen höchstens zum Absturz der App, nie des Systems

Die App öffnet das Gerät exklusiv (`kIOHIDOptionsTypeSeizeDevice`), damit macOS es nicht zusätzlich
als einfache Maus benutzt. Gelingt das nicht, läuft sie nicht exklusiv weiter und zeigt das an.

## Gerätemodus

Displays nach Microsofts „Precision Touch“-Vorgabe haben einen Feature-Report „Device Mode“
(0 = Maus, 1 = Single-Input, 2 = Multi-Input). Manche starten im Maus-Modus, bis der Rechner
umschaltet. Kinetic setzt beim Verbinden Modus 2.

## Reports

`HIDDescriptor` zerlegt den Report-Descriptor in Felder mit Bit-Position. `TouchReportLayout`
sucht darin die Touchscreen-Collection und ihre Finger-Slots. Viele Displays melden mehr Finger,
als in einen Report passen, und verteilen einen Frame auf mehrere Reports („Hybrid“): der erste trägt
die Gesamtzahl, Folge-Reports 0. `FrameAssembler` setzt das wieder zusammen.

## Gesten

`GestureEngine` ist ein Zustandsautomat, der nur Kontakte und Zeitstempel bekommt. `tick(at:)` treibt
Zeitabhängiges (Halten → Rechtsklick, Scroll-Schwung). Die App ruft es alle 8 ms auf.

| Zustand | Bedeutung |
|---|---|
| `pending` | ein Finger liegt, noch offen: Klick, Ziehen oder Halten |
| `dragging` | Ziehen mit gedrückter Taste |
| `holdFired` | Rechtsklick durch Halten ausgelöst, warten aufs Loslassen |
| `twoFinger` | zwei Finger: Tippen (Rechtsklick) oder Scrollen |
| `drawing` | Zeichenmodus, Taste gedrückt |
| `waitAllUp` | Rest einer Geste, warten bis alle Finger weg sind |

Im Standardmodus geht die Taste erst nach dem Losziehen herunter, dann aber am Aufsetzpunkt –
so beginnt eine Markierung genau dort, wo der Finger hinzeigte. Im Zeichenmodus geht sie sofort herunter.

## Ereignisse

- Maus: `CGEvent` mit Klickzähler (Doppelklick) und Druck
- Zeichnen: zusätzlich Untertyp „Tablet Point“ mit Druck – Browser liefern dann Pointer Events mit
  `pointerType: "pen"`
- Scrollen: Pixel-Scrollereignisse mit Scroll-Phase (Beginn/Änderung/Ende) und eigener Schwungphase,
  so wie ein Trackpad sie erzeugt – Apps zeigen dann Gummiband und Schwung wie gewohnt

## Zoomen und Drehen

macOS hat keine öffentliche Schnittstelle, um Trackpad-Gesten zu erzeugen. Kinetic erzeugt Gesten-Ereignisse
(`NSEventTypeMagnify`/`NSEventTypeRotate`) mit Phase über `CGEvent`-Felder, wie sie ein Trackpad liefert.
`GestureEngine` entscheidet bei zwei Fingern einmal, ob gescrollt, gezoomt oder gedreht wird, und bleibt dabei,
bis die Finger abheben.

## Stift, Hand und Werkzeuge

`ContactKind` ordnet jeden Kontakt nach seiner Breite ein: feines Ende, breites Ende, Finger, flache Hand.
Die Schwellen stehen im Modellprofil. Jedes Stiftende hat eine `PenFunction` (schreiben, radieren, bedienen).
`ToolSwitcher` schaltet in Miro und Goodnotes per Tastenkürzel zwischen Stift und Radiergummi.

## Modellprofile und Kalibrierung

- `DeviceProfile` (JSON in `Profiles/`, Format in [Profiles/README.md](../Profiles/README.md)): Kontaktbreiten,
  Zeiten, Standardbelegung und Grundkalibrierung eines Modells. `problems` prüft jedes Profil auf Plausibilität,
  bevor es übernommen wird.
- `BoardIdentity`: Fingerabdruck einer einzelnen Tafel aus Modell, USB-Anschluss und Bildschirmkennung (EDID),
  weil der Controller keine Seriennummer meldet.
- `CalibrationBook`: Kalibrierung pro Tafel. Reihenfolge: genau diese Tafel → gleicher Bildschirm an anderem
  Anschluss → Grundkalibrierung des Modells → keine.

## Andere Treiber

`ForeignDriver` (Kern) und `ForeignDriverCheck` (App) sehen nach, ob die Treibererweiterung eines bekannten
Fremdtreibers aktiv ist (`systemextensionsctl list`) oder seine Hilfsprogramme laufen (`proc_pidpath`). Nur dann
zeigt die App eine neutrale Anleitung zum Ausschalten. In der Sandbox (App Store) schlagen beide Abfragen still fehl.

## SpaceMouse

```
3Dconnexion-Treiber ──ConnexionDeviceState──┐
                                             ├──▶ SpaceMouseService ──State──▶ SpaceMouseMapper ──GestureOutput──▶ EventPoster
HID (ohne Treiber) ──Achsen/Tasten──────────┘                                  (Nullabgleich, eine Geste)
```

- Mit installiertem Treiber lädt Kinetic dessen Client-Framework zur Laufzeit (`dlopen`) und meldet sich systemweit
  an – aber nur, solange kein 3D-Programm vorne ist. Dafür braucht die App die Berechtigung
  `com.apple.security.cs.disable-library-validation` (nur in der Version außerhalb des App Stores).
- Ohne Treiber liest Kinetic die Achsen (X, Y, Z, Rx, Ry, Rz) und Tasten per `IOHIDManager`.
- `SpaceMouseMapper` gleicht einen gewanderten Nullpunkt ab (Werte ~2 s fast unverändert = Ruhelage) und wählt
  wie auf der Tafel immer nur eine Geste: Schieben = Scrollen, Hochziehen/Drücken = Zoomen, Drehen = Drehen.
- Ist ein Übungsfeld offen und Kinetic vorne, gehen Bewegungen und Tasten nur dorthin.

## Übersetzungen

Alle Texte stehen im String-Katalog `Resources/Localizable.xcstrings` (Quellsprache Deutsch).
`Scripts/update-strings.sh` holt neue Texte aus dem Quelltext, die Build-Skripte kompilieren den Katalog zu
`<Sprache>.lproj`. Ablauf: [Uebersetzen.md](Uebersetzen.md).

## Sandbox (Mac App Store)

`Resources/Kinetic-AppStore.entitlements`: Sandbox, USB-Geräte, vom Nutzer gewählte Dateien. Erprobt: Tafel wird
exklusiv übernommen, Erlaubnisse und Kalibrierung bleiben. Nicht verfügbar: 3Dconnexion-Treiber (Framework und
Mach-Dienste sind gesperrt) und die Erkennung fremder Treiber.

## Noch offen

- Display-Zuordnung bei mehreren Touch-Bildschirmen wählbar
- Profile pro App (z. B. Zeichnen automatisch in Miro)
- Weitere Modellprofile

## Barrierefreiheit

- Apples Szene `AssistiveAccess` wirkt nur auf iOS und iPadOS, deshalb hat Kinetic einen eigenen einfachen Modus
  (`SimpleView` in `Accessibility.swift`). „Touch aus“ gibt es dort nur im Menü: An der Tafel käme man sonst nicht
  mehr zurück.
- `GestureConfig.touchStyle` wählt, was Finger tun: `trackpad`, `simple` (tippen, blättern) oder `explore` (Zeiger
  bewegen, Doppeltippen klickt). Der Stift ist davon nicht betroffen.
- `TouchController.applyAccess()` baut die Werte immer neu auf: Modellprofil, Stiftbelegung, dann Bedienungshilfen.
  Ein geteiltes Profil enthält deshalb nie die Bedienungshilfen.
- Schriften nur über `Bauhaus.text/heading/display` (Schriftgröße), Erläuterungen in `Bauhaus.soft`, rote Schrift
  in `Bauhaus.redText`, Großbuchstaben über `Caps` (sonst buchstabiert VoiceOver), Animationen über `MotionTimeline`.

## Kontakt & Feedback

`FeedbackView` zeigt Wort für Wort, was in der Mail steht, und öffnet dann einen `mailto:`-Link. Kinetic verschickt
nichts selbst. Der Betreff beginnt in jeder Sprache mit `[KI Problem]`, `[KI Idee]` oder `[KI Frage]`, damit sich das
Postfach sortieren lässt. Aufbau und Regeln sind in allen Apps gleich.

- `SupportEvent` (KineticCore) ist die feste Liste dessen, was ins Protokoll darf. Neue Einträge nur dort; freie Texte
  gibt es absichtlich nicht. Die Ausgaben von `Diag` gehören nicht hinein, sie enthalten Berührungspunkte.
- `SupportLog` bereinigt beim Schreiben und hält 24 Stunden bzw. 200 Zeilen in
  `Caches/de.nattke.Kinetic/support-log.json`; die letzten 40 gehen in die Mail.
- Angaben und Protokoll sind deutsch, wenn Kinetic auf Deutsch läuft, sonst englisch (`SupportLanguage`). Im Protokoll
  steht jeder Eintrag in beiden Fassungen, damit ein Sprachwechsel nichts mischt.
- `SupportReport` sind die Angaben darüber. Einstellungen der Barrierefreiheit fehlen bewusst, weil sie etwas über die
  Person verraten könnten.
- Startoption `-openFeedback YES` öffnet die Seite direkt.
