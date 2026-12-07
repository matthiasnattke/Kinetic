# Architektur

```
USB-Display ──HID-Reports──▶ HIDTouchService ──TouchReport──▶ FrameAssembler ──Kontakte──▶ GestureEngine
                                (IOHIDManager)                  (Hybrid-Frames)              (Standard / Zeichnen)
                                                                                                   │
                       macOS ◀──CGEvent── EventPoster ◀──GestureOutput + ScreenMapping ───────────┘
```

## Warum keine Driver Extension

UPDD bringt eine DriverKit-Erweiterung mit, die das USB-Gerät belegt und die Daten selbst liest.
Für ein Standard-Digitizer-Gerät ist das nicht nötig: Ohne UPDD bindet macOS das Display an seinen
eigenen HID-Treiber, und eine normale App kann es mit `IOHIDManager` öffnen. Vorteile:

- keine Sonderfreigabe von Apple (DriverKit-Entitlements), keine Systemerweiterung
- Installation = App kopieren; Entfernen = App löschen
- Fehler führen höchstens zum Absturz der App, nie des Systems

Die App öffnet das Gerät exklusiv (`kIOHIDOptionsTypeSeizeDevice`), damit macOS es nicht zusätzlich
als einfache Maus benutzt. Gelingt das nicht, läuft sie nicht exklusiv weiter und zeigt das an.

## Gerätemodus

Displays nach Microsofts „Precision Touch“-Vorgabe haben einen Feature-Report „Device Mode“
(0 = Maus, 1 = Single-Input, 2 = Multi-Input). Manche starten im Maus-Modus, bis der Rechner
umschaltet. TouchBridge setzt beim Verbinden Modus 2.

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

## Noch offen

- Zoomen und Drehen mit zwei Fingern: macOS hat dafür keine öffentliche Schnittstelle
- Einstellungen (Haltezeit, Toleranzen, Handballen-Größe) in der Oberfläche
- Profile pro App (z. B. Zeichnen automatisch in Miro)
- Display-Zuordnung bei mehreren Bildschirmen wählbar
