# Juwelen, Item-Tore und Bestzeiten (Akt 1)

## Juwelen
- Jedes Akt-1-Level hat 3 Juwelen (24 insgesamt), Akt 2, Level 7 und Level 9 haben je 2, Level 8 hat 3 (eins pro Viertel).
- Mit 24 Juwelen reichen beim Ansprung des Steinjaguars (Level 9) zwei Treffer statt vier.
- Liste aller Juwelen und neuen Verstecke: `scripts/jewel_spots.gd` (`LEVEL_JEWELS`, `SPOTS`).
  GameState setzt die Verstecke beim Laden eines Levels ein (`scripts/secret_stash.gd`),
  die Level-Szenen bleiben unverändert. Juwel-Szene: `scenes/pickups/jewel.tscn`.
- `jewel_l1_3`, `jewel_l2_3`, `jewel_l3_3` liegen auf den hohen Vorsprüngen (Supersprung, PR 68).
- Gefunden ist gefunden: Das Juwel liegt nie wieder da (Flag = pickup_flag), auch nicht in der Levelwahl.

## Item-Tore
| Tor | Item | Wo |
| --- | --- | --- |
| Grünes Gas | Gasmaske (Dorf) | Level 1 Sackgasse, Tempel neben der Pyramide |
| Korb am Seil | Schlinge (Level 3) | Level 2 rechter Weg, Grüner Pfad See-Insel, Tempel-Ebene, Dorf |
| Geröll mit rotem Kreuz | Dynamit (Level 5) | Grüner Pfad Wiese, Inside the Temple Halle 3, Schwefelklamm Ende |

Ohne Item gibt es beim Näherkommen einen Hinweis. „Level wählen“ im Hauptmenü gibt es erst, wenn alle
spielbaren Level geschafft sind (Paul, 22.12.); danach kommt man mit allen Items zurück.

## Belohnungen
- Alle Juwelen eines Levels: +500 Punkte.
- 6: Notiz „Die Juwelentore“ · 12: ein Herz mehr · 18: Juwelenkompass (Buch zeigt Hinweise zu
  fehlenden Juwelen) · 24: Notiz „Das Auge des Steinjaguars“ + 5000 Punkte (für das Finale gedacht).

## Bestzeiten
- Die Zeit läuft ab Betreten des Levels (ohne Pause, auch über Tode) und steht am Levelende in der Meldung.
- Buch, Seite „Erfolge & Inventar“: Juwelen pro Level und Bestzeit.

## Prüfen
- `godot --headless --path . -s res://tools/test_jewels.gd`
- `godot --headless --path . -s res://tools/jewels/check_spots.gd` (Boden, nichts im Weg, keine Todeszone)
- Bilder: `OUT=<ordner> xvfb-run godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility -s res://tools/jewels/preview_spots.gd`
