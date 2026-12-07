# Samsung „Touch Signage (S)“ – USB 04E8:20A6

Gerätename über USB: „Samsung HID Multi-Touch“. Full Speed (12 Mbit/s), ein Interface.
Descriptor gelesen am 07.12.2026 mit `upddutils diag`, liegt als Test-Fixture unter
`Tests/TouchBridgeCoreTests/Fixtures/samsung-04e8-20a6.hidrd.txt`.

## Reports

| ID | Art | Inhalt |
|---|---|---|
| 1 | Input | Touchscreen: 5 Finger-Slots + Kontaktzahl (max. 20) – ab 6 Fingern auf mehrere Reports verteilt („Hybrid“), 52 Byte je Report |
| 2 | Feature | maximale Kontaktzahl (liefert 20) |
| 3 | Feature | Gerätemodus + Gerätekennung (je 1 Byte) |
| 4 | Input | Maus: 3 Tasten, X/Y relativ −127…127 |
| 5 | Input | Stift: Spitze, In Range, X/Y – ohne Druck |

## Finger-Slot (10 Byte)

| Bits | Feld | Bereich |
|---|---|---|
| 0 | Tip Switch | 0/1 |
| 1 | In Range | 0/1 |
| 2–7 | Füllbits | – |
| 8–15 | Contact ID | 0…255 |
| 16–31 | X | 0…4800 |
| 32–47 | Y | 0…3000 |
| 48–55 | Breite | 0…255 |
| 56–63 | Höhe | 0…255 |
| 64–79 | Druck | 0…1024 |

X/Y-Einheit: Zoll mit Exponent −2 → physisch 0…16,00 × 0…10,00 Zoll im Descriptor
(Angabe des Herstellers, entspricht nicht unbedingt der echten Größe).

## Offene Fragen am Gerät

- Liefert das Display echten Druck, oder ist der Wert konstant? (UPDD rechnet mit max. 512)
- Wie verlässlich sind Breite/Höhe für die Handballen-Erkennung?
- Abtastrate pro Finger
