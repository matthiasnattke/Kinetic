# Modellprofile

Ein Profil je Tafelmodell, benannt nach USB-Hersteller- und Produktkennung (`VVVV-PPPP.json`, hexadezimal).
Kinetic bringt diese Profile mit und wählt beim Anschließen das passende.

| Feld | Bedeutung |
|---|---|
| `contacts` | Kontaktbreiten (Anteil der Displaybreite): bis `thinPenMaxWidth` feines Stiftende, bis `penMaxWidth` breites Ende, ab `palmMinWidth` flache Hand |
| `timing` | Eigenheiten des Controllers: wie lange ein kurz verschwundener Finger als noch da gilt (`dropoutGrace`), wie versetzt zwei Finger aufsetzen dürfen (`twoFingerJoinWindow`) |
| `defaults` | Vorschlag für die Stiftenden und die Hand (`write`, `erase`, `operate`) |
| `calibration` | Grundkalibrierung `bildschirm = a · roh + b` je Achse, gemittelt aus `calibrationSamples` Tafeln |

## Ein Profil beisteuern

In Kinetic unter *Kalibrierung → Profil per Mail teilen …* entsteht ein fertiger Mail-Entwurf an
mail@couch-blog.de mit dem Profil deiner Tafel als Anhang – ohne persönliche Daten. Gesendet wird erst, wenn
du auf Senden klickst. Nach einer kurzen Prüfung kommt das Profil hierher und mit der nächsten Version in die
App. Gibt es das Modell schon, wird die Grundkalibrierung mit deiner gemittelt. Ein Pull Request mit der
Datei geht natürlich auch.

## Lizenz

Die Profil-Dateien in diesem Ordner sind gemeinfrei ([CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)).
Wer ein Profil einreicht, stimmt dem zu. Der Code von Kinetic steht unter der MIT-Lizenz (siehe `LICENSE`).
