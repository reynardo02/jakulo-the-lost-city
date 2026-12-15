# Akt 1 und 2: Items, Rückkehr-Abschnitte und Speziallevel

Dec 15, 2026 @Paul Meyer

## Kurzfazit

Alle Ideen sind in Akt 1 und 2 machbar, aber nicht alle gleich teuer. Schild, Atemmaske, Schmetterlinge und der sprechende Tiger sind kleine bis mittlere Bausteine, weil das Spiel Item-System, HUD, Dialoge und Schaden schon zentral hat. Teuer sind drei Dinge: das Zurückkehren in alte Level (es fehlt ein Speicherstand und eine Levelwahl), die Höhlenfabrik (ein ganz neues Level) und jede Tierverwandlung (eigenes Modell und eigene Steuerung pro Tier).

Mein Vorschlag: zuerst das Fundament für Rückkehr-Abschnitte bauen, dann die Ausrüstung Stück für Stück einführen, und von den Speziallevels in Akt 1 und 2 nur zwei bauen: die Höhlenfabrik und eine Tierverwandlung (Jaguar). Mit dem neuen Ablauf (Blütenpfad, Dorf, Schwefelklamm) schätze ich alles auf etwa 10 bis 14 Wochen Arbeit im heutigen Tempo; das ist eine grobe Schätzung, keine Messung.

Zum Vorbild: Genre und Mechaniken eines klassischen Abenteuerspiels der 2000er (Ausrüstung, die alte Wege öffnet, Schamanen-Laden, Rückkehr in frühere Gebiete) übernehmen wir. Figuren, Namen, Level und Optik bleiben eigene, und nichts wird aus dem Vorbild nachgebaut.

## Was das Spiel heute schon kann

| Baustein | Stand im Repo | Bedeutung für die neuen Ideen |
| --- | --- | --- |
| Items | `GameState.items` (ID → Anzahl), `add_item`, `has_item`, HUD-Kästchen für Schlinge, Dynamit, Eispickel | Schild, Maske, Sohlen sind neue IDs plus je ein HUD-Kästchen |
| Schaden | Alle Gegner rufen `GameState.hurt()` auf | Schild und Maske können an einer Stelle eingreifen |
| Kampf | Tritt, Ausweichrolle, Pickel-Wirbel | Blocken passt als vierte Kampfaktion dazu |
| Laden | Schamane mit `spend_coins` und `grant_purchase`, Käufe überleben Game Over | Ersatzquelle für verpasste Ausrüstung |
| Dialoge | Cutscenes, `choice_dialog`, `shop_dialog`, Schamanen-Hinweise | Tiger und Prinzessin brauchen kein neues Dialogsystem |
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
| Schmetterlinge für die Prinzessin | Ja | 3–4 Tage | Sammelobjekt in allen Leveln, fliegt weg, wenn man rennt; Prinzessin im Dorf belohnt Meilensteine |
| Höhlenfabrik | Ja, größter Brocken | 12–18 Tage | Neues Level mit Walzen, Förderbändern, Stampfern, Zahnrad-Plattformen, Dampfdüsen |
| Sprechender Tiger | Ja | 3–5 Tage | Meshy-Modell plus vorhandene Dialoge; taucht in mehreren Leveln auf und zeigt auf Stellen, die man erst später erreicht |

### Schild

Das Schild blockt alles, was von vorn kommt: Steine der Affen (Level 3), den Stich des großen Skorpions (Level 4), Eiszapfen des Eiswichts und Schneebälle des Geiers (Level 6). Beim Blocken läuft man langsam und kann nicht springen, damit es kein Dauerschutz ist. Ein geblockter Treffer schiebt den Spieler ein Stück zurück; der Skorpion wird kurz betäubt, dann kann man treten. Technisch prüft `GameState.hurt()` vorher, ob der Spieler blockt und der Angreifer vor ihm steht.

### Atemmaske

Die Maske gibt der Häuptling vor der Schwefelklamm. Gebraucht wird sie dort, in der Wurzelhöhle unter dem großen Baum (Level 3) und später im Grubengas der Mine (Level 5). Die Maske ist passiv: Wer sie hat, trägt sie in Gaszonen automatisch, sie braucht keine Taste. Gas ist sichtbar (grüner Bodennebel), damit Spieler ohne Maske sofort verstehen, dass sie später wiederkommen müssen.

### Feuersohlen

Lava gibt es in Dschungel, Höhle, Mine und Gletscher bisher nicht, deshalb braucht sie einen glaubwürdigen Ort. Der beste ist die Höhlenfabrik: eine alte Schmelze der Stadt, unter der es glüht. Das passt zu Akt 3, wo der warme Talkessel und das goldene Auge "den Kessel warm halten". Dazu eine Lavaspalte tief in Level 4, die man erst mit den Sohlen überquert.

### Rückkehr-Abschnitte

Das ist die wichtigste Idee, weil sie die anderen Items erst wertvoll macht. Heute lädt das Portal immer das nächste Level, und beim Beenden ist der Fortschritt weg. Nötig sind ein Speicherstand, eine Reise-Karte im Buch (die Karte gibt es schon, sie wird nur anklickbar) und kleine Tor-Bausteine, die ein Item verlangen. Belohnungen hinter Toren: Schmetterlinge, Notizen fürs geheime Ende, Lebens-Upgrades und die Eingänge zu den Speziallevels. Die 8 Juwelen bleiben, wie sie sind, damit der Plan für Akt 3 stimmt.

### Tierverwandlung

Die Verwandlung ist eine eigene Spielfigur-Szene, die für das Speziallevel die normale Figur ersetzt; am Ausgangsschrein kommt die normale Figur zurück. Am günstigsten ist der Jaguar, weil er dieselbe Laufsteuerung mit anderen Werten nutzen kann (schneller, weiter Sprung, Krallenhieb). Er kündigt außerdem den Steinjaguar in Level 9 an. Pinguin (Bauchrutschen auf dem Gletscher, Schwimmen) braucht neue Physik, der Skorpion (durch Spalten krabbeln, Wände hoch) die meiste Arbeit. Für Akt 1 und 2 empfehle ich ein Tier, die anderen später als Bonus.

### Schmetterlinge für die Prinzessin

Als Speziallevel allein wäre das wenig. Stärker ist es als Sammelobjekt in allen Leveln, oft hinter Rückkehr-Toren. Die Prinzessin ist eine eigene Figur: die Tochter des Häuptlings im neuen, friedlichen Dorf, die einen Schmetterlingsgarten pflegt. Schmetterlinge fliegen weg, wenn man rennt, man muss also schleichen, was die vorhandene Schleich-Mechanik nutzt. Belohnungen bei 5, 10 und 20 Stück, etwa ein Lebens-Upgrade und zum Schluss ein kleiner Garten-Abschnitt.

### Höhlenfabrik

Eine alte Werkstatt der Stadt, angetrieben von Schmelzwasser: Steinwalzen, die durch Gänge rollen, Förderbänder, Stampfer im Takt, Zahnrad-Plattformen, Dampfdüsen, die einen hochtragen, und Lava unter Gitterböden. Die vorhandenen Hebel, Hebel-Verbindungen und beweglichen Teile sind die Basis. Zugang über einen verschütteten Stollen in Level 5. Hier findet man die Feuersohlen.

### Sprechender Tiger

Ein eigener Charakter mit Namensvorschlag "Baro": ein Tiger, der selbst nicht weiß, wie er in den Dschungel kam, und das ständig erwähnt. Er ist der Wegweiser für Rückkehr-Abschnitte: Er steht vor Toren und sagt Sätze wie "Da komm ich nicht rein. Du übrigens auch nicht. Noch nicht." So sieht der Spieler, wohin er später zurück muss, ohne dass es eine Markierung braucht.

## Technischer Umsetzungsvorschlag

1. **Speicherstand.** `GameState` schreibt Leben, Münzen, Items, Notizen, Flags und freigeschaltete Level in eine Datei unter `user://`, wenn ein Level geschafft ist und an jedem Checkpoint. Das Hauptmenü bekommt "Weiterspielen".
2. **Reise-Karte.** Am Ende jedes geschafften Levels steht neben dem normalen Portal ein zweites Portal, das zurück ins vorige Level führt. Man kommt dort am Levelende heraus und läuft rückwärts zu den Toren. Für weite Wege (etwa von Level 5 zurück zum Baum in Level 3) geht man Level für Level zurück. Beim Wiederbesuch laufen Intro-Cutscenes nicht noch einmal (wie heute schon bei Level 4 und 6 über Notizen gelöst).
3. **Gesammeltes bleibt gesammelt.** Jede Münze, jedes Juwel und jeder Schmetterling bekommt eine feste ID. Was einmal eingesammelt ist, erscheint beim Wiederbesuch nicht wieder. Das schließt auch das Farmen von Münzen für den Schamanen aus.
4. **Tor-Baustein.** Ein Skript `item_gate.gd` mit dem Export `required_item`. Typen: Gaswolke (Maske), Lavaspalte (Sohlen), Sprengwand (Dynamit, gibt es schon), Eiswand (Pickel, gibt es schon), dunkler Gang (Fackel). Ohne Item sagt der Tiger oder ein Hinweistext, was fehlt.
5. **Ausrüstung.** Schild, Maske und Sohlen werden normale Items mit HUD-Kästchen. Maske und Sohlen wirken passiv, nur das Schild braucht eine Taste.
6. **Verwandlung.** Ein `transform_shrine.gd` tauscht die Spielfigur gegen eine Tier-Szene (eigene `CharacterBody3D`, gleiche Kamera, gleiche Schadensregeln) und am Ausgang zurück. Speziallevel sind eigene Szenen und stehen nicht in der Hauptkette, sondern erscheinen als Nebenorte auf der Reise-Karte.

Offen ist die Taste fürs Blocken. Alle Schultertasten sind belegt (L1 Schleichen, L2 Trinken, R1 Dynamit, R2 Schlinge). Mein Vorschlag: L1 lang halten = Blocken, kurz drücken bleibt Schleichen, wie bei Dreieck und Viereck.

## Ablauf von Akt 1 und 2

Paul hat den Ablauf am 15.12. vorgegeben: Nach der Flut folgt man der Prinzessin in ihr Dorf, von dort geht es in ein Gas-Level und ins Jaguar-Speziallevel, dann zurück zum Baum und weiter in Akt 2. Das Schild schenkt die Prinzessin. Die Höhlenfabrik gehört zu Akt 2. Die Namen der neuen Level sind Arbeitstitel.

### Akt 1: Dschungel

1. **Level 1, Dschungelpfad**: wie heute.
2. **Level 2, feindliches Dorf**: wie heute (Schleichen, Flasche). Der Dorfbewohner, den man aus dem Käfig befreit, gehört zum Stamm der Prinzessin.
3. **Level 3, Sumpf und großer Baum, erster Besuch**: Flut stoppen wie heute. Danach steht dort kein Portal zu Akt 2 mehr, sondern die Prinzessin, die vor der Flut geflohen ist und den Spieler zu sich bittet.
4. **Neu: Der Blütenpfad**: Man folgt der Prinzessin durch Blütenschluchten und über Hängebrücken. Hier lernt man die Schmetterlinge kennen: Sie fliegen weg, wenn man rennt, also schleicht man. Ende: ihr Dorf.
5. **Neu: Das Dorf der Prinzessin** (friedlicher Knotenpunkt, kein Kampf):
   - Die Prinzessin schenkt als Dank das **Schild** und sammelt von nun an Schmetterlinge (Belohnungen bei 5, 10, 20).
   - Der **Häuptling** erzählt von der Lost City und der Legende vom Steinjaguar und schickt den Spieler los.
   - Der **Schamane** verkauft Tränke und später Ausrüstung; der Schamane in Level 6 bleibt als zweiter Laden.
   - **Schleuder-Minispiel**: Zielscheiben, Früchte und Tonkrüge treffen, gegen die Zeit; Preise sind Münzen, ein Lebens-Upgrade und ein Schmetterling.
   - Wege aus dem Dorf: **Gas-Level** (Pflicht) und **Jaguar-Schrein** (freiwillig).
6. **Neu: Die Schwefelklamm** (Gas-Level): Der Häuptling gibt am Eingang die **Atemmaske**. Eine Schlucht mit heißen Quellen, Gaswolken, die im Takt aufsteigen, und Wegen, die nur kurz frei sind. Ende: zurück ins Dorf.
7. **Neu: Jaguar-Speziallevel** (freiwillig): Der Schamane verwandelt den Spieler am Schrein. Als Jaguar rennt und springt man durch die Baumkronen, am Ende verwandelt man sich zurück. Belohnung: Notiz zur Steinjaguar-Legende und ein Lebens-Upgrade.
8. **Level 3, zweiter Besuch**: Mit dem Schild geht es an den steinwerfenden Affen vorbei, mit der Maske in die Wurzelhöhle voller Sumpfgas. Die Wurzelhöhle führt hinab in die Höhlen und ist damit der Übergang zu Akt 2. Der Dorfbewohner gibt in Level 4 wie bisher die Fackel.

Empfehlung: Das neue Dorf kommt zusätzlich, Level 2 bleibt. Level 2 ist fertig, ein gutes Schleich-Level, und der Kontrast feindliches Dorf gegenüber freundlichem Dorf trägt die Geschichte. Die Rückkehr-Portale am Levelende bleiben für freiwillige Abstecher, etwa mit späteren Items zurück nach Level 1 oder 2.

### Akt 2: Vorschlag mit dem Kapitän

Der Kapitän ist ein rivalisierender Schatzjäger: immer einen Schritt voraus, mehrmals in Not, und erst in Level 8 zeigt sich, ob er Freund oder Gegner wird. Die Entscheidung trifft der Spieler in Level 5.

1. **Level 4, Höhlen**: Man findet Spuren des Kapitäns, die frisch sind: ein verlassenes Lager, Fußabdrücke und eine Seite seines Logbuchs als Notiz. Er ist also vor einem hier. Kein Treffen.
2. **Level 5, Mine**: wie heute. Er ist verirrt, vom Skorpion gestochen und gibt das Dynamit. Neu: Er braucht ein Gegengift. Der Spieler kann es in der Höhlenfabrik besorgen (Heilmoos an den warmen Rohren) und zurückbringen, oder ihn liegen lassen.
3. **Neu: Die Höhlenfabrik** (Pflichtweg zwischen Level 5 und 6): Der tiefste Stollen der Mine mündet in die alte Werkstatt der Stadt. Walzen, Stampfer, Förderbänder, Dampfdüsen und die **Feuersohlen**. Ein Dampfaufzug am Ende bringt den Spieler hinauf zum Bergpass.
   - **Geheimlevel**: Wer dem Kapitän geholfen hat, bekommt seine Grubenkarte. Sie zeigt zwei verborgene Türen in der Fabrik: die **Schmelzkammer** (Lava-Parcours mit den Feuersohlen) und den **Wasserradschacht** (Plattformen auf Schaufelrädern). Belohnungen: Notizen fürs geheime Ende und ein Lebens-Upgrade.
4. **Level 6, Bergpass**: Wer geholfen hat, trifft den Kapitän beim Schamanen wieder. Er gibt einen Tipp zum Geier. Am Stadtblick rennt er los mit dem Satz "Die Stadt gehört dem, der sie zuerst findet." Wer nicht geholfen hat, findet am Eisfall nur sein zurückgelassenes Seil. Er hat es trotzdem geschafft.
5. **Ausblick Level 8**: wie im Plan für Akt 3. Hat man geholfen, hilft er zurück und zählt fürs geheime Ende. Wenn nicht, liefert er sich mit dem Spieler ein Rennen zur Pyramide.

Der Code hat dafür schon das Flag `rival_rescued`, das Level 6 abfragt. Es wird heute nur nie gesetzt.

**Passung zu Akt 3:** Die 8 Juwelen (je 2 in Level 3 bis 6) bleiben unverändert und Bonus. Neue Level belohnen mit Schmetterlingen, Notizen und Lebens-Upgrades. Der Jaguar-Schrein kündigt den Boss Steinjaguar an, Maske und Feuersohlen können in Level 8 je ein Stadtviertel öffnen.

## Reihenfolge und Aufwand

Jede Stufe ist ein eigener PR und für sich spielbar. Die Tage sind grobe Schätzungen.

1. **Fundament** (6–9 Tage): Speicherstand, "Weiterspielen", Rückkehr-Portale, feste IDs für Sammelobjekte, Tor-Baustein.
2. **Blütenpfad mit Schmetterlingen** (5–7 Tage): neues Level, Prinzessin als Begleiterin, Sammelobjekt.
3. **Dorf der Prinzessin mit Schild** (8–12 Tage): Häuptling, Schamane, Schleuder-Minispiel, Blocken.
4. **Schwefelklamm mit Atemmaske** (6–9 Tage): Gaszonen, Gas-Level.
5. **Level 3, zweiter Besuch** (3–5 Tage): Wurzelhöhle als Übergang zu Akt 2.
6. **Höhlenfabrik mit Feuersohlen und Kapitän** (14–20 Tage): neues Level, Gegengift, Spuren in Level 4, Kapitän in Level 6.
7. **Jaguar-Speziallevel** (6–10 Tage).
8. **Später, optional:** Geheimlevel der Fabrik, Tiger Baro als Wegweiser, Pinguin am Gletscher.

Summe Stufe 1 bis 7: etwa 48 bis 72 Arbeitstage, also grob 10 bis 14 Wochen. Stufe 1 muss zuerst kommen, Stufe 2 bis 5 bauen aufeinander auf, Stufe 6 und 7 lassen sich tauschen.

## Offene Designfragen

- [ ] Bleibt Level 2 und kommt das Dorf der Prinzessin zusätzlich? (Vorschlag: ja)
- [ ] Passt der Vorschlag für Akt 2 mit dem Kapitän?
- [ ] Ist die Höhlenfabrik Pflichtweg zwischen Level 5 und 6? (Vorschlag: ja)
- [ ] Nummerierung: Die neuen Akt-1-Level verschieben die Nummern. (Vorschlag: Hauptlevel bleiben 1 bis 9, neue Level heißen 3a, 3b, Nebenorte)
- [ ] Taste fürs Blocken (Vorschlag: L1 lang halten)
- [ ] Tiger Baro: noch gewünscht, und wenn ja, wo?

Entschieden (15.12.): Rückkehr über Portale am Levelende; erstes Speziallevel Höhlenfabrik; Schild als Dank der Prinzessin; Ablauf Akt 1 wie oben.
