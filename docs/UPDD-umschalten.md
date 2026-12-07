# Zwischen UPDD und TouchBridge umschalten

UPDD belegt das Display über seine Driver Extension auf USB-Ebene. Solange sie aktiv ist, sieht macOS
kein HID-Gerät, und TouchBridge meldet „Kein Display gefunden – UPDD aktiv?“.

UPDD wird dabei nicht deinstalliert – nur ausgeschaltet. Zurück geht jederzeit.

## UPDD aus, TouchBridge an

1. **Systemeinstellungen → Allgemein → Anmeldeobjekte & Erweiterungen → Treibererweiterungen**
   → „com.touch-base.updd-system-extension-dext“ ausschalten.
2. UPDD-Hintergrundprogramme in **Anmeldeobjekte & Erweiterungen → Im Hintergrund erlauben**
   ausschalten (Touch-Base), damit der UPDD Commander keine Gesten mehr erzeugt.
3. USB-Kabel des Displays kurz ab- und wieder anstecken. Jetzt übernimmt der HID-Treiber von macOS.
4. `TouchBridge.app` starten.

Prüfen, ob macOS das Display als HID-Gerät sieht:

```bash
hidutil list --matching '{"VendorID":0x04e8,"ProductID":0x20a6}'
```

## Zurück zu UPDD

1. TouchBridge beenden (Menüleiste → „TouchBridge beenden“).
2. Treibererweiterung und Hintergrundprogramme von Touch-Base wieder einschalten.
3. Display ab- und wieder anstecken, ggf. ab- und wieder anmelden.

## Gesten-Einstellungen von UPDD

Am 07.12.2026 geändert (vor TouchBridge): im UPDD Commander für alle Apps
2 Finger tippen = Rechtsklick (vorher Bildschirmlupe), 2 Finger auseinanderziehen = Zoom in der App
(vorher Bildschirmlupe). Datei: `~/Library/Preferences/com.touch-base.upddcommander.ini`.
