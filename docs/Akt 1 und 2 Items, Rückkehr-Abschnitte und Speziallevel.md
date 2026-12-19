# Akt 1 und 2: Items, Rückkehr-Abschnitte und Speziallevel

Dec 15, 2026 @Paul Meyer

## Kurzfazit

Alle Ideen sind in Akt 1 und 2 machbar, aber nicht alle gleich teuer. Schild, Atemmaske, Schmetterlinge und der sprechende Puma sind kleine bis mittlere Bausteine, weil das Spiel Item-System, HUD, Dialoge und Schaden schon zentral hat. Teuer sind drei Dinge: das Zurückkehren in alte Level (es fehlt ein Speicherstand und eine Levelwahl), die Höhlenfabrik (ein ganz neues Level) und jede Tierverwandlung (eigenes Modell und eigene Steuerung pro Tier).

Mein Vorschlag: zuerst das Fundament für Rückkehr-Abschnitte bauen, dann die Ausrüstung Stück für Stück einführen, und von den Speziallevels in Akt 1 und 2 drei bauen: die Höhlenfabrik und die beiden Bonuslevel Jaguar und Tauchgang. Mit dem Akt-1-Ablauf vom 16.12. (Grüner Pfad, Tempel, Dorf, Schwefelklamm, zwei Bonuslevel) schätze ich alles auf etwa 15 bis 22 Wochen Arbeit im heutigen Tempo; das ist eine grobe Schätzung, keine Messung.

Zum Vorbild: Genre und Mechaniken eines klassischen Abenteuerspiels der 2000er (Ausrüstung, die alte Wege öffnet, Schamanen-Laden, Rückkehr in frühere Gebiete) übernehmen wir. Figuren, Namen, Level und Optik bleiben eigene, und nichts wird aus dem Vorbild nachgebaut.

## Was das Spiel heute schon kann

| Baustein | Stand im Repo | Bedeutung für die neuen Ideen |
| --- | --- | --- |
| Items | `GameState.items` (ID → Anzahl), `add_item`, `has_item`, HUD-Kästchen für Schlinge, Dynamit, Eispickel | Schild, Maske, Sohlen sind neue IDs plus je ein HUD-Kästchen |
| Schaden | Alle Gegner rufen `GameState.hurt()` auf | Schild und Maske können an einer Stelle eingreifen |
| Kampf | Tritt, Ausweichrolle, Pickel-Wirbel | Blocken passt als vierte Kampfaktion dazu |
| Laden | Schamane mit `spend_coins` und `grant_purchase`, Käufe überleben Game Over | Ersatzquelle für verpasste Ausrüstung |
| Dialoge | Cutscenes, `choice_dialog`, `shop_dialog`, Schamanen-Hinweise | Puma Baro und Prinzessin brauchen kein neues Dialogsystem |
| Level | Feste Kette über `LEVELS`, das Portal lädt immer das nächste Level | Für Rückkehr fehlt eine Levelwahl |
| Speichern | Nur Einstellungen werden gespeichert, kein Spielstand | Für Rückkehr fehlt ein Speicherstand |
| Buch | Karte zeigt freigeschaltete Level, ist aber nur Anzeige | Wird zur Reise-Karte |
| Bauteile | Hebel, Hebel-Verbindungen, bewegliche Teile, Sprengwände, Eisplatten | Grundstock für die Höhlenfabrik |
| Level 4 bis 6 | Werden per Skript gebaut (`build_act2.gd`, `build_cave_shells.gd`) | Neue Seitenbereiche dort heißen: Builder erweitern |

## Bewertung pro Idee

Aufwand ist grob in Arbeitstagen geschätzt, inklusive Meshy-Modell, Test und Vorschaubildern.

| Idee | Machbar? | Aufwand | Kern der Umsetzung |
| --- | --- | --- | --- |
| Schild (Blocken) | Ja | 3–5 Tage | Taste halten = Blockhaltung, langsamer laufen; Treffer von vorn landen auf dem Schild statt in `hurt()` |
| Atemmaske | Ja | 2–3 Tage | Giftgas-Zonen mit grünem Nebel; ohne Maske Husten, Rückstoß und nach ein paar Sekunden ein Leben weg |
| Feuersohlen (über Lava laufen) | Ja | 4–6 Tage | Lava-Shader und Lava-Zonen; mit Sohlen tragen sie, ohne Sohlen sofortiger Tod |
| Rückkehr-Abschnitte | Ja, aber Fundament nötig | 8–12 Tage Fundament, dann 1–3 Tage je Abschnitt | Speicherstand, Reise-Karte im Buch, Tore, die ein Item verlangen |
| Tierverwandlung | Ja, ein Tier realistisch | 6–10 Tage pro Tier inkl. Level | Eigene Spielfigur-Szene mit eigenem Modell, Rig und Steuerwerten; Schrein verwandelt hin und zurück |
| Schmetterlinge für die Prinzessin | Ja | 3–4 Tage | Fang-Aufgabe im Blütenpfad; fliegen weg, wenn man rennt |
| Höhlenfabrik | Ja, größter Brocken | 12–18 Tage | Neues Level mit Walzen, Förderbändern, Stampfern, Zahnrad-Plattformen, Dampfdüsen |
| Sprechender Puma Baro | Ja | 3–5 Tage | Meshy-Modell plus vorhandene Dialoge; taucht in mehreren Leveln auf und zeigt auf Stellen, die man erst später erreicht |
| Tauchen (Sauerstoff) | Ja | 6–9 Tage | Schwimmen unter Wasser gibt es noch nicht: neue Bewegung, Sauerstoffanzeige, Luftblasen, Aale als Gegner |

### Schild

Das Schild blockt alles, was von vorn kommt: Steine der Affen (ab Level 2), Blasrohr-Pfeile am großen Baum 2, den Stich des großen Skorpions (Level 4), Eiszapfen des Eiswichts und Schneebälle des Geiers (Level 6). Beim Blocken läuft man langsam und kann nicht springen, damit es kein Dauerschutz ist. Ein geblockter Treffer schiebt den Spieler ein Stück zurück; der Skorpion wird kurz betäubt, dann kann man treten. Technisch prüft `GameState.hurt()` vorher, ob der Spieler blockt und der Angreifer vor ihm steht.

### Atemmaske

Die Gasmaske gibt der Häuptling im Dorf. Gebraucht wird sie in der Schwefelklamm, für den zweiten Weg am großen Baum, der in den Höhlenbereich und damit zu Akt 2 führt, und später im Grubengas der Mine (Level 5). Die Maske ist passiv: Wer sie hat, trägt sie in Gaszonen automatisch, sie braucht keine Taste. Gas ist sichtbar (grüner Bodennebel), damit Spieler ohne Maske sofort verstehen, dass sie später wiederkommen müssen.

### Feuersohlen

Lava gibt es in Dschungel, Höhle, Mine und Gletscher bisher nicht, deshalb braucht sie einen glaubwürdigen Ort. Der beste ist die Höhlenfabrik: eine alte Schmelze der Stadt, unter der es glüht. Das passt zu Akt 3, wo der warme Talkessel und das goldene Auge "den Kessel warm halten". Dazu eine Lavaspalte tief in Level 4, die man erst mit den Sohlen überquert.

### Rückkehr-Abschnitte

Das ist die wichtigste Idee, weil sie die anderen Items erst wertvoll macht. Heute lädt das Portal immer das nächste Level, und beim Beenden ist der Fortschritt weg. Nötig sind ein Speicherstand, eine Reise-Karte im Buch (die Karte gibt es schon, sie wird nur anklickbar) und kleine Tor-Bausteine, die ein Item verlangen. Belohnungen hinter Toren: Notizen fürs geheime Ende, Lebens-Upgrades und die Eingänge zu den Speziallevels. Die 8 Juwelen bleiben, wie sie sind, damit der Plan für Akt 3 stimmt.

### Tierverwandlung

Die Verwandlung ist eine eigene Spielfigur-Szene, die für das Speziallevel die normale Figur ersetzt; am Ausgangsschrein kommt die normale Figur zurück. Am günstigsten ist der Jaguar, weil er dieselbe Laufsteuerung mit anderen Werten nutzen kann (schneller, weiter Sprung, Krallenhieb). Er kündigt außerdem den Steinjaguar in Level 9 an. Pinguin (Bauchrutschen auf dem Gletscher, Schwimmen) braucht neue Physik, der Skorpion (durch Spalten krabbeln, Wände hoch) die meiste Arbeit. Für Akt 1 und 2 empfehle ich ein Tier, die anderen später als Bonus.

### Schmetterlinge für die Prinzessin

Schmetterlinge gibt es nur im Blütenpfad, dem zweiten Teil des Grünen Pfads: Dort fängt man sie für die Prinzessin. Sie fliegen weg, wenn man rennt, man muss also schleichen, was die vorhandene Schleich-Mechanik nutzt. Die Prinzessin ist die Tochter des Häuptlings, war auf geheimer Mission und lebt im Dorf.

### Höhlenfabrik

Eine alte Werkstatt der Stadt, angetrieben von Schmelzwasser: Steinwalzen, die durch Gänge rollen, Förderbänder, Stampfer im Takt, Zahnrad-Plattformen, Dampfdüsen, die einen hochtragen, und Lava unter Gitterböden. Die vorhandenen Hebel, Hebel-Verbindungen und beweglichen Teile sind die Basis. Zugang über einen verschütteten Stollen in Level 5. Hier findet man die Feuersohlen.

### Sprechender Puma Baro

Der sprechende Puma Baro ist eine feste Figur in Akt 1: ein Mensch, der verwandelt wurde, tollpatschig, aber hilfsbereit. Man trifft ihn im Grünen Pfad am See, wo er von der Prinzessin erzählt, und in Level 3 wieder, von den feindlichen Dorfbewohnern gefangen und in einen Käfig gesperrt; dort zeigt er den Weg zum Dorf. Später kann er vor Rückkehr-Toren stehen und Sätze sagen wie "Da komm ich nicht rein. Du übrigens auch nicht. Noch nicht."

## Technischer Umsetzungsvorschlag

1. **Speicherstand.** `GameState` schreibt Leben, Münzen, Items, Notizen, Flags und freigeschaltete Level in eine Datei unter `user://`, wenn ein Level geschafft ist und an jedem Checkpoint. Das Hauptmenü bekommt "Weiterspielen".
2. **Reise-Karte.** Am Ende jedes geschafften Levels steht neben dem normalen Portal ein zweites Portal, das zurück ins vorige Level führt. Man kommt dort am Levelende heraus und läuft rückwärts zu den Toren. Für weite Wege (etwa von Level 5 zurück zum Baum in Level 3) geht man Level für Level zurück. Beim Wiederbesuch laufen Intro-Cutscenes nicht noch einmal (wie heute schon bei Level 4 und 6 über Notizen gelöst).
3. **Gesammeltes bleibt gesammelt.** Jede Münze und jedes Juwel bekommt eine feste ID. Was einmal eingesammelt ist, erscheint beim Wiederbesuch nicht wieder. Das schließt auch das Farmen von Münzen für den Schamanen aus.
4. **Tor-Baustein.** Ein Skript `item_gate.gd` mit dem Export `required_item`. Typen: Gaswolke (Maske), Lavaspalte (Sohlen), Sprengwand (Dynamit, gibt es schon), Eiswand (Pickel, gibt es schon), dunkler Gang (Fackel). Ohne Item sagt der Puma oder ein Hinweistext, was fehlt.
5. **Ausrüstung.** Schild, Maske und Sohlen werden normale Items mit HUD-Kästchen. Maske und Sohlen wirken passiv, nur das Schild braucht eine Taste.
6. **Verwandlung.** Ein `transform_shrine.gd` tauscht die Spielfigur gegen eine Tier-Szene (eigene `CharacterBody3D`, gleiche Kamera, gleiche Schadensregeln) und am Ausgang zurück. Speziallevel sind eigene Szenen und stehen nicht in der Hauptkette, sondern erscheinen als Nebenorte auf der Reise-Karte.

Blocken liegt auf L1. Schleichen wird zu L1 + R1 (L1 halten, R1 dazu). Dafür muss R1 allein weiter Dynamit werfen, und Dynamit darf nicht auslösen, solange L1 gehalten wird.

## Ablauf von Akt 1 und 2

Paul hat den Ablauf von Akt 1 am 16.12. mit einem Diagramm neu festgelegt. Nach dem Prolog hat Akt 1 jetzt acht Stationen und zwei freiwillige Bonuslevel (Jaguar, Tauchgang). Das Schild schenkt die Prinzessin im Grünen Pfad, die Gasmaske gibt der Häuptling im Dorf. Die Höhlenfabrik gehört weiter zu Akt 2.

### Akt 1: Dschungel

1. **Prolog**: Schiffbruch als Cutscene, wie heute.
2. **Level 1, Erwachen im Dschungel**: Dschungel-Grundlagen (Krokodile, Lianen usw.). Neu: ein Jaguar, dem man ausweichen muss, und das Level wird größer.
3. **Level 2, Das fremde Dorf**: Dschungel, Seerosen, feindliches Dorf, Item Trinkflasche. Neu: Die Affen werden hier eingeführt, der Sumpf aus Level 3 kommt an den Anfang. Im Käfig sitzt ein Dorfbewohner aus dem Dorf der Prinzessin, den man befreien kann.
4. **Neu: Der Grüne Pfad** (zwei Teile):
   - Teil 1: An einem See trifft man den sprechenden Puma Baro, der früher ein Mensch war und verwandelt wurde. Er ist tollpatschig, hilft aber und erzählt von der Prinzessin, die auf einer besonderen Mission ist. Danach kommt ein Parcours über Wasser mit beweglichen Plattformen.
   - Teil 2, Blütenpfad: Man trifft die Prinzessin und fängt Schmetterlinge. Sie war auf geheimer Mission, wurde gefangen und konnte fliehen. Sie warnt, dass überall Feinde lauern, schenkt das **Schild** und erzählt vom Dorf und vom Bonuslevel. Mit dem Schild blockt man sich den Weg ins nächste Level frei.
   - Abzweig **Jaguar-Bonuslevel** (freiwillig): Ein Schrein verwandelt den Spieler in einen Jaguar, löst Aufgaben, wird zurückverwandelt, bekommt eine Belohnung und kehrt in den Grünen Pfad zurück.
5. **Level 3, Der große Baum**: Der Baum wird überflutet, Item Schleuder (die heutige Schlinge). Neu: Der Sumpf-Teil wandert nach Level 2. Nach der Flut geht es nicht ins Höhlensystem: Man trifft den sprechenden Puma wieder, den die feindlichen Dorfbewohner gefangen und in einen Käfig gesperrt haben, und er zeigt den bisher versperrten Weg zum Dorf. Man folgt ihm, unterwegs lauert Gefahr. Der zweite Weg in die Höhlen ist schon zu sehen, ohne Gasmaske kommt man aber nicht hinein.
6. **Neu: Der vergessene Tempel**: Eine verlassene Tempelruine mit einer Gorilla-Mutter und ihrem Kind. Wer dem Kind zu nahe kommt, wird von der Mutter angegriffen. Parcours über Lianen und schwebende Plattformen, am Ende muss man Jaguaren ausweichen.
7. **Neu: Das Dorf**: Wiedersehen mit der Prinzessin, der Tochter des Häuptlings. Der Schamane hat hier seinen Laden, als Minispiel gibt es Schleuder-Zielschießen. Der Häuptling erzählt von der Lost City und der Legende vom Steinjaguar und gibt die **Gasmaske**, die man für den Geheimweg braucht. Optional erzählt die Prinzessin von einem Schatz in einer gefluteten Höhle.
   - Abzweig **Tauchgang-Bonuslevel** (freiwillig): Unterwasser-Level. Man sammelt Luftblasen, die den Sauerstoff auffüllen, weicht Aalen aus, findet am Ende den Schatz und kehrt ins Dorf zurück.
8. **Neu: Die Schwefelklamm**: Schlucht mit heißen Quellen, grünen Gaswolken und Wegen, die nur kurz frei sind. Belohnung: eine Notiz über den Endgegner Steinjaguar und der Supersprung, mit dem man weit nach oben springen kann.
9. **Der große Baum 2** (Übergang zu Akt 2): Zurück am großen Baum greifen Feinde mit Blasrohren an. Man wehrt die Pfeile mit dem Schild ab oder macht die Feinde bewusstlos. Am Ende wartet der Dorfbewohner, der sich versteckt hat, und zeigt den Eingang zum Höhlenbereich. Mit der Gasmaske geht es hinein in Akt 2.

Vorschlag zu den Lücken im Diagramm: Der Dorfbewohner am großen Baum 2 ist der, den man in Level 2 befreit hat, und gibt in Level 4 wie bisher die Fackel. Der versperrte zweite Weg in Level 3 ist der Höhleneingang zwischen den Wurzeln, der heute schon nach Level 4 führt, jetzt mit Gas gefüllt. Der große Baum 2 ist ein Wiederbesuch der Karte von Level 3, kein neues Level. Die Rückkehr-Portale am Levelende bleiben für freiwillige Abstecher.

### Akt 2: Vorschlag mit dem Kapitän

Der Kapitän ist ein rivalisierender Schatzjäger: immer einen Schritt voraus, mehrmals in Not, und erst in Level 8 zeigt sich, ob er Freund oder Gegner wird. Die Entscheidung trifft der Spieler in Level 5.

1. **Level 4, Höhlen**: Man findet Spuren des Kapitäns, die frisch sind: ein verlassenes Lager, Fußabdrücke und eine Seite seines Logbuchs als Notiz. Er ist also vor einem hier. Kein Treffen.
2. **Level 5, Mine**: wie heute. Er ist verirrt, vom Skorpion gestochen und gibt das Dynamit. Neu: Er braucht ein Gegengift. Der Spieler kann es in der Höhlenfabrik besorgen (Heilmoos an den warmen Rohren) und zurückbringen, oder ihn liegen lassen.
3. **Neu: Die Höhlenfabrik** (Pflichtweg zwischen Level 5 und 6): Der tiefste Stollen der Mine mündet in die alte Werkstatt der Stadt. Walzen, Stampfer, Förderbänder, Dampfdüsen und die **Feuersohlen**. Ein Dampfaufzug am Ende bringt den Spieler hinauf zum Bergpass.
   - **Geheimlevel**: Wer dem Kapitän geholfen hat, bekommt seine Grubenkarte. Sie zeigt zwei verborgene Türen in der Fabrik: die **Schmelzkammer** (Lava-Parcours mit den Feuersohlen) und den **Wasserradschacht** (Plattformen auf Schaufelrädern). Belohnungen: Notizen fürs geheime Ende und ein Lebens-Upgrade.
4. **Level 6, Bergpass**: Wer geholfen hat, trifft den Kapitän beim Schamanen wieder. Er gibt einen Tipp zum Geier. Am Stadtblick rennt er los mit dem Satz "Die Stadt gehört dem, der sie zuerst findet." Wer nicht geholfen hat, findet am Eisfall nur sein zurückgelassenes Seil. Er hat es trotzdem geschafft.
5. **Ausblick Level 8**: wie im Plan für Akt 3. Hat man geholfen, hilft er zurück und zählt fürs geheime Ende. Wenn nicht, liefert er sich mit dem Spieler ein Rennen zur Pyramide.

Der Code hat dafür schon das Flag `rival_rescued`, das Level 6 abfragt. Es wird heute nur nie gesetzt.

**Passung zu Akt 3:** Die 8 Juwelen (je 2 in Level 3 bis 6) bleiben unverändert und Bonus. Neue Level belohnen mit Notizen und Lebens-Upgrades. Das Jaguar-Bonuslevel und die Legende im Dorf kündigen den Boss Steinjaguar an, Maske und Feuersohlen können in Level 8 je ein Stadtviertel öffnen.

## Reihenfolge und Aufwand

Jede Stufe ist ein eigener PR und für sich spielbar. Die Tage sind grobe Schätzungen.

1. **Fundament** (6–9 Tage): Speicherstand, "Weiterspielen", Rückkehr-Portale, feste IDs für Sammelobjekte, Tor-Baustein.
2. **Level 1 und 2 umbauen** (5–8 Tage): Jaguar und größeres Level 1, Affen und Sumpf in Level 2, Dorfbewohner der Prinzessin im Käfig.
   Stand 17.12.: Paul hat sich umentschieden, der Sumpf bleibt in Level 3. Level 2 beginnt mit einem kurzen Dschungelpfad (z 112 bis 80) und der Affenschlucht (z 80 bis 6): ein Felsgang mit 15 schlafenden Affen, zwei trockenen Ästen, einer Pfütze und Affen auf Felsabsätzen. Geduckt kommt man durch, aufrecht wachen sie auf. Wer aufwacht, schreit; der Schrei schreckt Affen bis 10 m weit auf, weckt sie aber nicht ganz. Gebaut von `tools/level2/build_monkey_gorge.gd`, geprüft von `tools/level2/test_monkey_gorge.gd`. Offen in Level 2: Dorfbewohner der Prinzessin im Käfig.
3. **Grüner Pfad** (8–12 Tage): Puma, Wasser-Parcours, Blütenpfad mit Prinzessin und Schmetterlingen, Schild mit Blocken.
4. **Level 3 umbauen** (3–5 Tage): Sumpf raus, Puma im Käfig, Weg zum Dorf, Gas im zweiten Weg.
   Stand 19.12.: Der Sumpf bleibt (Pauls Entscheidung vom 17.12.). Baro sitzt oben in der Krone in einem Käfig und lässt sich erst nach dem Kronenhebel befreien. Danach zeigt er den geheimen Pfad hinter den Ranken in der linken Felswand: drei Gänge mit Pfeilfallen, durch die man sich mit erhobenem Schild den Weg freiblockt, am Ende das Portal zum Weg ins Dorf (bis es den Vergessenen Tempel gibt, führt es zu Level 4). In der rechten Felswand liegt der Gaspfad zu einer Grotte mit Münzen, ohne Gasmaske wird man hinausgestoßen. Höhleneingang, Portal zu Level 4 und Dorfbewohner gibt es erst ab dem zweiten Besuch (`GameState.visit_count`). Gebaut von `tools/level3/build_rescue_paths.gd` (Szene `scenes/level3/rescue_paths.tscn`), geprüft von `tools/level3/test_rescue_paths.gd`.
5. **Vergessener Tempel** (6–9 Tage): Gorilla-Mutter und Kind, Lianen, schwebende Plattformen, Jaguare.
   Stand 19.12.: Gebaut nach Pauls Skizze (`scenes/forgotten_temple.tscn`, Builder `tools/temple/build_forgotten_temple.gd`, Test `tools/temple/test_forgotten_temple.gd`). Abschnitt 1 Tempelhof: Gorillamutter mit Kind in der Hofmitte. Das Kind hüpft dem Spieler durch den Hof nach und springt ihn an (Warnung: Ducken und Ring); eine Rolle lässt es ins Leere springen. Trifft es, klammert es sich fest und die Mutter stößt den Spieler um. Abschnitt 2 Abgrund: elf schwebende Steinplattformen (teils gleitend) und zwei Lianen um eine 41 m hohe Kriegerstatue. Abschnitt 3 Grasebene: Tempelruinen und zwei Jaguare mit eigenen Revieren. Das Portal am geheimen Pfad in Level 3 führt jetzt hierher, das Tempelportal bis zum Dorf weiter zu Level 4.
6. **Dorf** (7–10 Tage): Häuptling, Prinzessin, Minispiele, Gasmaske.
7. **Schwefelklamm** (6–9 Tage): Gaszonen, Wege im Takt.
8. **Großer Baum 2** (4–6 Tage): Blasrohr-Gegner, Höhleneingang als Übergang zu Akt 2.
9. **Jaguar-Bonuslevel** (6–10 Tage).
10. **Tauchgang-Bonuslevel** (6–9 Tage): Schwimmen, Sauerstoff, Aale.
11. **Höhlenfabrik mit Feuersohlen und Kapitän** (14–20 Tage): neues Level, Gegengift, Spuren in Level 4, Kapitän in Level 6.
12. **Später, optional:** Geheimlevel der Fabrik, Pinguin am Gletscher.

Summe Stufe 1 bis 11: etwa 71 bis 107 Arbeitstage, also grob 15 bis 22 Wochen. Stufe 1 muss zuerst kommen. Stufe 2 bis 8 bauen aufeinander auf und machen Akt 1 durchgehend spielbar; die Bonuslevel und die Höhlenfabrik lassen sich danach in beliebiger Reihenfolge bauen.

## Entscheidungen

Paul hat die offenen Fragen am 16.12. beantwortet. Die sprechende Figur ist ein Puma namens Baro.

| Thema | Entscheidung | Datum |
| --- | --- | --- |
| Ablauf Akt 1 | Nach Pauls Diagramm, Level 2 bleibt | 16.12. |
| Schild und Gasmaske | Schild von der Prinzessin im Grünen Pfad, Gasmaske vom Häuptling im Dorf | 16.12. |
| Schleuder in Level 3 | Ist die heutige Schlinge | 16.12. |
| Puma im Käfig | Die feindlichen Dorfbewohner haben ihn gefangen | 16.12. |
| Prinzessin | Tochter des Häuptlings | 16.12. |
| Belohnung Schwefelklamm | Notiz über den Endgegner Steinjaguar, dazu ein Supersprung weit nach oben | 16.12. |
| Jaguar-Verwandlung | Durch einen Schrein | 16.12. |
| Dorf | Schamanen-Laden und Schleuder-Zielschießen bleiben | 16.12. |
| Schmetterlinge | Nur im Blütenpfad, kein Sammelobjekt in allen Leveln | 16.12. |
| Nummerierung | Im Buch Namen statt Nummern; Akt 2 und 3 behalten Level 4 bis 9 | 16.12. |
| Akt 2 mit dem Kapitän | Wie vorgeschlagen | 16.12. |
| Höhlenfabrik | Pflichtweg zwischen Level 5 und 6 | 16.12. |
| Blocken | Taste L1; Schleichen wird L1 + R1 | 16.12. |
| Rückkehr | Über Portale am Levelende | 15.12. |
| Erstes Speziallevel | Höhlenfabrik | 15.12. |
