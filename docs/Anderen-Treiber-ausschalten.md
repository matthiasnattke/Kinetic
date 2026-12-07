# Einen anderen Touch-Treiber ausschalten

Manche Touch-Displays werden mit eigener Treiber-Software ausgeliefert. Sie belegt das Display über eine
Treibererweiterung auf USB-Ebene; solange sie aktiv ist, sieht macOS kein Eingabegerät – und Kinetic auch nicht.
Kinetic erkennt das und zeigt dann in der Einführung, in den Einstellungen und im Menü eine Anleitung.

Der andere Treiber wird dabei nur ausgeschaltet, nicht gelöscht. Zurück geht jederzeit.

## Ausschalten

1. **Systemeinstellungen → Allgemein → Anmeldeobjekte & Erweiterungen → Treibererweiterungen** (ⓘ):
   den Touch-Treiber ausschalten.
2. Unter **Im Hintergrund erlauben** seine Hilfsprogramme ausschalten – sonst erzeugen sie womöglich
   zusätzliche Klicks und Gesten.
3. USB-Kabel des Displays kurz ab- und wieder anstecken. Jetzt übernimmt der HID-Treiber von macOS.
4. Kinetic starten.

Prüfen, ob macOS das Display als Eingabegerät sieht (Beispiel Samsung 04E8:20A6):

```bash
hidutil list --matching '{"VendorID":0x04e8,"ProductID":0x20a6}'
```

## Zurück zum anderen Treiber

1. Kinetic beenden (Menüleiste → „Kinetic beenden“).
2. Treibererweiterung und Hilfsprogramme wieder einschalten.
3. Display ab- und wieder anstecken, ggf. ab- und wieder anmelden.
