# Änderungen

## 1.1 – Barrierefreiheit, Kontakt & Feedback

- **Einfacher Modus:** ein Fenster mit einem Satz zum Stand, dem nächsten Schritt und wenigen großen Knöpfen,
  dazu ein kurzes Menü. Ein Finger tippt und blättert, mehr nicht. Einschalten auf der ersten Seite der
  Einführung, im Menü oder im neuen Reiter „Barrierefreiheit“; mit „Unterstützter Zugriff“ des Systems von selbst.
- **VoiceOver:** Namen, Zustände, Überschriften und Reihenfolge in allen Fenstern; Ansagen für Verbindung,
  Touch, Modus, Kalibrierschritte und Übungen.
- **Mit dem Finger erkunden:** Der Finger bewegt nur den Zeiger, zweimal tippen klickt an der zuletzt berührten
  Stelle – damit VoiceOver vorlesen kann, was unter dem Finger liegt.
- **Ruhige Hand** gleicht Zittern und Verrutschen aus; die Haltezeit für den Rechtsklick ist einstellbar.
- **Schriftgröße** in drei Stufen. Kinetic folgt „Kontrast erhöhen“, „Transparenz reduzieren“ und „Bewegung
  reduzieren“; kleine Schrift ist kontrastreicher.
- **Tastatur:** ⌘1–6 für die Reiter, ⌘W schließt, Return geht in der Einführung weiter, ⌘← zurück.
- **Kontakt & Feedback:** neue Seite im Menü und unter „Über Kinetic“. Problem, Idee oder Frage wählen, sehen, was
  mitgeht, und „Mail öffnen“ – gesendet wird erst, wenn du selbst auf Senden klickst. Ohne Mail-App lassen sich die
  Angaben kopieren. Öffentlich geht es weiterhin über GitHub.
- **Protokoll für die Fehlersuche:** höchstens 24 Stunden, nur auf deinem Mac, auf Wunsch in der Mail. Es enthält nur
  Verbindung, Erlaubnisse, andere Touch-Treiber und Fehlercodes – keine Berührungen, Programme oder Seriennummern.

## 1.0.1 – Rechts nach links, Store-Galerie

- **Hebräisch und Arabisch:** Einführung und Einstellungen sind von rechts nach links gespiegelt – Text,
  Reihenfolge, Knöpfe, Fortschritt. Übungsflächen, Animationen und Kalibrierung bleiben, wie sie sind, weil sie
  echte Richtungen auf der Tafel zeigen; der Stift zeigt mit der Spitze zur Karte „Feines Ende“.
- **Einführung:** Die Rubriken „Gesten“ und „Kalibrierung“ erscheinen jetzt in allen Sprachen übersetzt.
- **Mac App Store:** Galerie aus sechs Bildern und ein Vorschauvideo für jede Sprache, hell und dunkel
  gemischt (`Scripts/appstore-capture.sh`, `docs/AppStore.md`). Preis 4,99 €, einmaliger Kauf.
- **Modellprofil teilen:** „Profil per Mail teilen …“ legt einen Mail-Entwurf an mail@couch-blog.de mit dem
  Profil als Anhang an – gesendet wird erst, wenn du auf Senden klickst. Nach einer kurzen Prüfung kommt es mit
  der nächsten Version zu allen mit derselben Tafel. „Als Datei sichern“ entfällt.
- **Mit dem Mac starten:** auf Wunsch startet Kinetic beim Anmelden – Ankreuzfeld auf der letzten Seite der
  Einführung, Schalter im Menü.

## 1.0 – Mac App Store und Download

- **SpaceMouse:** Kappe scrollt, zoomt und dreht; Tasten schalten den Modus oder Touch an/aus. Über den
  3Dconnexion-Treiber oder direkt per HID; in 3D-Programmen hält Kinetic sich heraus. Gewanderter Nullpunkt
  wird automatisch abgeglichen. Animationen, Übungsfeld, Einstellungsreiter, Einführungsschritt.
- **Anderer Touch-Treiber:** Erkennt eine aktive fremde Treibererweiterung und hilft beim Ausschalten –
  der Hinweis erscheint nur bei einem Konflikt.
- **Übersetzungen:** Englisch und alle Sprachen des App Stores sowie der EU (maschinell, Prüfung erwünscht).
- **Mac App Store:** Sandbox-Version, Datenschutz-Manifest, Build-Skript, Metadaten.
- **Dunkelmodus:** Einführung, Einstellungen und Übungsflächen folgen dem Erscheinungsbild von macOS –
  dunkel wie eine Schultafel. Auch das App-Icon hat eine dunkle Tafel.
- **Über Kinetic:** neuer Reiter mit Projektseite, Autor, Quellcode, Lizenz, Datenschutz – und dem Stempel
  „Proudly made in Germany · Brandenburg“. Auch im Menü: „Über Kinetic …“.
- **SpaceMouse in der Einführung** nur, wenn wirklich eine angeschlossen ist (auch mit installiertem
  3Dconnexion-Treiber).
- **Herunterladen:** `Scripts/release.sh` baut ein notarisiertes DMG für GitHub-Releases
  (`docs/Release.md`).
- **Bilder:** Einführung und Einstellungen hell und dunkel in README und Projektseite
  (`Scripts/screenshots.sh`).

## 0.1 – Erste Version

- Menüleisten-App liest USB-Touch-Displays (HID-Digitizer) direkt, ohne Treibererweiterung.
- Tippen, Rechtsklick, Ziehen, Zwei-Finger-Scrollen, Zoomen und Drehen als echte macOS-Ereignisse.
- Stift, Finger und flache Hand werden an der Kontaktbreite unterschieden; Radieren mit der Hand oder dem
  breiten Stiftende, Werkzeugwechsel in Miro und Goodnotes.
- Modellprofile (`Profiles/`) und Kalibrierung pro Tafel.
- Einführung mit Erlaubnissen, Kalibrierung, Gesten-Übungsfeld und Übungstafel; Einstellungen im Bauhaus-Stil.
