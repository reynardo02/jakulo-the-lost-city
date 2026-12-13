# Level 4–6: Plan für Akt 2 (Unterwelt und Berge)

Stand: `main` nach PR #5 (`0b882f2`, Trinkflasche und Brunnen). Dieser Text ist nur der Plan. Er legt keine Szenen an, erzeugt keine Meshy-Modelle und ändert kein Level.

Akt 2 führt vom freigespülten Höhleneingang am Ende von Level 3 durch die Höhlen (Level 4) und die verlassene Mine (Level 5) auf den Bergpass (Level 6). Dort endet der Akt mit dem ersten Blick auf die Lost City. Jedes Level bringt eine neue Mechanik, wie die Roadmap sie vorsieht: Fackel und Dunkelheit, eine Dynamit-Ladung, den Eispickel. Schleichen, Schlinge, Hebel, Lianen, Checkpoints, Leben und der Brunnen bleiben und werden enger eingesetzt, statt durch neue Systeme ersetzt zu werden.

Die drei Level sind kürzer und leichter als Level 2. Level 2 liegt bei 1,74 Mio. Dreiecken und 1262 Physik-Körpern. Akt 2 bleibt deutlich darunter (Budget in Abschnitt 9).

## 1. Anschluss an Akt 1

### Weg bis zum Höhleneingang

Der Prolog setzt den Schiffbruch auf der Suche nach El Dorado. Level 1 ersetzt die verlorene Karte durch das Buch in der Ruine und öffnet das Portal (`book_read`). Level 2 ist das Dorf: Sichtkegel, hohes Gras, die Entscheidung `villager_freed`. Level 3 ist der Sumpf, dann die Flut, die Schlinge und der große Baum. Die Schleusenwache am Hebel ist eine Wache aus dem Dorf. Das steht in der Roadmap fest, weil das Wachen-Modell da ist. Der Rivale aus Level 5 ist eine andere Figur.

Nach dem Kronenhebel steht der Spieler am Baumfuß. Der Schlamm vor dem Höhleneingang (`HoehleVerschuettet`) ist weg, das Portal bei `(0, 0, -134)` verlangt `l3_flood_stopped`. Solange `scenes/level_4.tscn` fehlt, zeigt `GameState.level_completed` „Weitere Level folgen“ und setzt den Stand zurück. Der erste Bau-Schritt setzt `next_scene` auf `res://scenes/level_4.tscn` und trägt denselben Pfad in `GameState.LEVELS` ein.

Der Dorfbewohner ist am Baumfuß in beiden Fällen da. Mit `villager_freed` ist er freundlich und hat beim Aufstieg die Helfer-Liane dagelassen. Ohne das Flag ist er knapp und misstrauisch. Am Höhleneingang bleibt er stehen. Unter der Erde kommt er nicht mit.

### Trinkflasche und Brunnen

Die Flasche ist kein Fund am Ende von Level 2. Seit PR #5 gilt:

- Eine Ladung, Zustand `GameState.bottle_full`, startet voll, überlebt Tod und Levelwechsel, ein `reset()` füllt sie wieder.
- Trinken: Aktion `use_item` (Q / L2), `GameState.drink()`. Ein Leben, dann leer. Bei vollem Leben oder leerer Flasche nur ein Hinweis.
- Auffüllen: `scenes/brunnen.tscn` (`scripts/brunnen.gd`). Im Bereich E / Quadrat, `GameState.refill_bottle()`, Signal `refilled`. Der Füllstand ist global, jeder Brunnen füllt dieselbe Flasche.
- Im Dorf steht der Brunnen bei `(-4, 0, -200)`, links vom Checkpoint. Das Podest vor dem Portal ist leer. `scenes/village/water_bottle.tscn` ist nur noch das Flaschen-Modell ohne Pickup.

Level 4, 5 und 6 stellen dieselbe Szene `scenes/brunnen.tscn` hin. Kein zweites Flaschen-Item, keine zusätzlichen Ladungen. In Level 6 steht der Brunnen in einer Felsnische, damit der Steinbrunnen im Schnee als altes Becken lesbar bleibt.

### Maßstab, an dem die Koordinaten hängen

| Größe | Wert | Herkunft |
| --- | --- | --- |
| Spieler | Kapsel 1,8 m hoch, Radius 0,5 m (Godot-Default, in `player.tscn` nur `height` gesetzt) | `scenes/player.tscn` |
| Laufen / Schleichen | 5,0 m/s, geduckt 45 % | `scripts/player.gd` |
| Sprung | Aufsprunghöhe etwa 1,3 m. Kurzer Vorwärtssprung grob 4 m, weiter Sprung grob 6 m, bei gehaltenem Vorwärts | `JUMP_VELOCITY` 5, `SHORT_JUMP_SPEED` 2,85, `FORWARD_JUMP_SPEED` 5 |
| Pflichtsprünge in Akt 2 | höchstens 2,0 m waagerecht, höchstens 1,0 m Höhe | darunter liegt auch der kurze Sprung sicher |
| Ducken | Animation, Tempo, Lautstärke, Sicht. Die Kapsel bleibt 1,8 m | `update_sneak` |
| Wegachse | neues Level, Ursprung am Eingang, Vorwärts ist −Z, Start bei `(0, 0,1, 4)` wie in Level 2 | `build_level_3.gd`, Level-2-Spieler |
| Kachelgefühl | Gänge 4 m breit, Räume 10–14 m, Decke im Gang 3,2–3,6 m | enger als der 12-m-Dschungelpfad, weiter als die Körperbreite |
| Brunnen | Becken etwa 1,6 m Durchmesser, 0,9 m hoch, Interaktion in 1,85 m | `scenes/brunnen.tscn` |
| Level-3-Referenz | Sumpf z 6 bis −102, Lichtung bis −159, Baummitte z −131, Krone bis y 17,5 | `tools/level3/build_level_3.gd` |

Ducken verkleinert die Kapsel nicht. Akt 2 hat deshalb keine Kriechgänge. Geduckt bleiben heißt leiser (Skorpione) und standfest im Wind (Level 6).

### Was unverändert weiterläuft

- Portal: `scripts/magic_portal.gd`, `next_scene`, optional `required_flag`.
- Checkpoint: `scripts/checkpoint.gd`. Die ID muss im Level eindeutig sein. Nach dem Tod lädt die Szene neu, Münzen des Levels fallen auf den Stand beim Betreten zurück, Items und Flags bleiben.
- Leben: `MAX_LIVES` 3. `hurt()` zieht eines ab und lässt stehen (Affe, künftig Skorpion und Spinne). `player_died()` lädt neu. Eine Entdeckung wie im Dorf gibt es in Akt 2 nicht.
- Münze: `scenes/coin.tscn`. Juwel: `item_pickup.gd` mit `item_id = "jewel"` und `pickup_flag`, damit es nach dem Tod weg bleibt. Modell `assets/level3/jewel_t2.glb`.
- Buch: neue Einträge nur in `GameState.NOTES`, Auslöser `scenes/note_trigger.tscn` oder `note_id` am Gegner. Anzeigenamen in `book_ui.gd` `ITEM_NAMES`.
- Hebel: `scripts/lever.gd`, Signal `pulled`.
- Liane: `scenes/vine.tscn`. Über 3 m waagerecht oder als Rückweg aus einem Schacht.
- Schlinge: Ziele in der Gruppe `sling_target` mit `sling_hit()`, optional `can_be_hit()`, `get_sling_point()`, `get_sling_radius()`. Reichweite 28 m, Treffer etwa 1 m neben dem Strahl.
- Bewegtes Teil: `scripts/moving_part.gd`, `activate()`, einmalig.
- Fackellicht-Flackern: `scripts/flicker_light.gd` an einem `Light3D`.
- Hinweis: `scenes/village/hint_zone.tscn`.
- Cutscene: `scripts/cutscene.gd`, `play()` / `finished`, überspringbar mit Springen oder Benutzen, Untertitel über `say()`.
- Schritte: `footstep_surface`-Meta `earth`, `stone`, `wood`, `water`. Stein in der Höhle, Wasser in der nassen Sohle und im Sumpf der Mine, Holz auf Stegen und dem Eisgrat nur dort, wo es holzig klingen soll. Nasses und Holz sind lauter (Faktor 1,3).
- Lautstärke: `player.movement_loudness()` ist 0 im Stand und 430 ms nach dem letzten Schritt, etwa 0,12 beim Schleichen, bis etwa 1,0 beim Rennen. Wachen und Affen bekommen das über `hear_noise`. Skorpione lesen denselben Wert selbst, ohne die Foley-Gruppen anzufassen.
- Musik: ein Autoload, `assets/music/Secrets of the Canopy.mp3`, Endlosschleife. Akt 2 filtert sie pro Level, neue Stücke sind ein späterer local-todo.

## 2. Gemeinsame Bau-Regeln

Jedes Level ist eine eigene Szene `scenes/level_4.tscn`, `level_5.tscn`, `level_6.tscn`, erzeugt von `tools/level4/build_level_4.gd` (analog 5 und 6), nach dem Muster von `tools/level3/build_level_3.gd`. Der Generator baut Gameplay, Kollision und Lichter mit Zahlen. Sicht-Schmuck liegt in `scenes/dressing/level_4.tscn` (5, 6), damit ein Neubau den Schmuck nicht löscht. Das ist dieselbe Trennung wie bei Level 3 und `tools/build_level_polish.py`.

Gameplay-Kollision sind Boxen, Kapseln und Zylinder. Concave-Trimesh nur an Kulisse ohne Gameplay (`mesh_collision.gd` mit `concave = false`, oder gar keine Kollision). Wände der Höhle sind wenige große Boxen plus vereinzelte `assets/level3/cliff.glb` und `assets/nature/rock_moss.glb`. Kein `grass_field.gd`, kein Terrain3D, kein Navmesh.

Die eine bewusste Änderung an `scripts/player.gd` ist ein Schubs, den der Spieler selbst nicht im nächsten Frame überschreibt (die Bewegung setzt `velocity` jede Physik-Frame neu):

```gdscript
var external_push := Vector3.ZERO

func add_push(push: Vector3) -> void:
    external_push += push
```

Direkt vor `move_and_slide()` kommen `external_push.x/z` auf `velocity`, danach wird `external_push` genullt. Wind in Level 6 nutzt das. `knockback()` bleibt für Treffer.

Fackel, Dynamit und Eispickel hängen nicht am Spieler-Szenenbaum. Die Fackel folgt per `RemoteTransform3D` der Gruppe `player`. Dynamit und Eispickel sind `item_pickup.gd`.

Schwierigkeit über den Akt: Level 4 lehrt Sehen und Ausweichen, ohne Zeitschranke (die Flut in Level 3 bleibt der Stress-Höhepunkt von Akt 1). Level 5 ist eine Entscheidung plus ein bekanntes Krokodil auf dem langen Weg. Level 6 ist Bewegung und endet ruhig an der Aussicht. Kein Boss, keine rollende Kugel (die gehört in Level 7), kein Tier, das der Spieler steuert.

## 3. Level 4 – Die Höhlen

### Geschichte

Das Wasser vom großen Baum hat den Schlund freigelegt. Die ersten Meter sind noch feuchte Erde und Wurzeln. Dann kommt derselbe graubeige Kalkstein wie in der Ruine von Level 1, mit Glyphen. Die Lost City steht auf dieser Unterwelt. Das Buch hat die Höhlen schon als Weg „jenseits der Dörfer“ genannt. Eine Kiste der anderen Expedition (dieselbe Bauart wie `crate.glb`) trägt eine eingeritzte Zeile: der Stollen liegt tiefer, Richtung Kälte. Damit ist Level 5 angekündigt, ohne den Rivalen schon zu zeigen.

Am Mund, bei `(2, 0, 2)`, steht der Dorfbewohner, wenn die Szene lädt. Mit `villager_freed` sagt er, er warte hier, unter der Erde kenne er sich nicht aus. Ohne das Flag ist der Satz kürzer und abweisend. Beides ist eine kurze Cutscene (`scripts/cutscene.gd`), überspringbar, und setzt kein neues Flag. Danach ist er Dekoration am Eingang. Eine unsichtbare Wand bei z = 1 hält den Spieler im Level. Zurück zum Baum gibt es in diesem Meilenstein keinen Weg.

### Ort, Stimmung, Licht, Musik

Feuchte Karsthöhle, stellenweise Tempelmauerwerk. Stimmung: eng, tropfend, warm nur dort, wo eine Flamme ist. Der Generator setzt ein `WorldEnvironment` mit Ambient etwa 0,03, ohne oder mit sehr schwacher Direktionalleuchte (Energie 0,04), dunklem Nebel ab 8 m, Glow an. Unbeleuchtet bleibt eine Silhouette der nächsten Ecke erkennbar, damit ein Sturz ins Schwarze nicht wie ein Absturz wirkt. Fackeln werfen kein Schatten. Die genaue Farbabstimmung ist local-todo.

Getragene Fackel: warmes Orange, `OmniLight3D`, Reichweite 7 m, Energie etwa 2,2, Höhe 1,4 m am Spieler, Schatten aus. Wandfackeln: Reichweite 11 m, `flicker_light.gd`, Schatten aus. Gleichzeitig an sind die Spielerfackel und höchstens sechs Wandfackeln. Weitere Halter bleiben dunkel, bis der Spieler sie anzündet.

Musik: derselbe Track, über einen Low-Pass auf dem Music-Bus (ein Knoten `scripts/music_filter.gd` im Level, siehe API). Dazu einzelne Tropfen aus `tools/generate_foley.py`, selten, leise. Ein eigenes Höhlenstück ist kein Muss.

### Mechanik

Die Fackel ist Ausrüstung wie die Trinkflasche (`GameState.has_torch`, HUD oben rechts unter der Flasche, Buch-Inventar). Der Spieler nimmt sie im Mund per Benutzen von der brennenden Wandfackel und schaltet sie mit T / L3 an und aus. Tropfwasser macht sie nass, auch ausgeschaltet. Nass geht sie erst an einer brennenden Wandfackel wieder an. Besitz und Schalter bleiben über Tod und Levelwechsel, die Nässe nur bis zum nächsten Laden. Level 5 direkt geöffnet gibt sie wie die Flasche nach. Neu ist das kurze Licht, nicht ein Brennstoff-Timer. Die getragene Fackel geht nicht von selbst aus. In einem Abschnitt löscht Tropfwasser sie, eine brennende Wandfackel zündet sie wieder. Damit ist „begrenzt“ die Reichweite und eine einmalige Löschstelle, kein Zähler.

Die Grube ist der Pitfall-Gedanke aus der Roadmap: ein Schacht von 2,2 × 2,2 m lässt den Spieler 6 m tief auf einen Boden fallen. Das kostet kein Leben. Die Wände des Schachts sind Kollision, die Landung ist 6 × 6 m. `scripts/drop_shaft.gd` meldet nur die Landung (Checkpoint, optional `hurt`). Töten tut weiterhin `scenes/kill_zone.tscn`, und nur im markierten Seitenriss.

Spinne und Skorpion treffen wie der Affe: `GameState.hurt()` plus `knockback()`, einmal pro Angriff. Die Schlinge betäubt den Skorpion und schneidet den Faden der Spinne. Geduckt und im Stand sind die Schritte leise, der Skorpion hat eine kurze Wahrnehmungsweite.

### Schwierigkeit und Dauer

Etwa 10–14 Minuten, Laufweg ungefähr 130 m plus 30 m untere Sohle.

1. Mund und eine Spinne, die neben dem Weg hängt. Vorbeigehen genügt.
2. Eine Übungsgrube, die 6 m fällt und per Liane sofort zurückführt. Daneben der Brunnen.
3. Ein dunkler Gang mit einem Skorpion. Wandfackeln machen ihn sichtbar, die Schlinge hält ihn an.
4. Der Pflichtschacht in die untere Sohle: nass, eine Spinne, ein Skorpion, ein Seitenriss mit Kill-Zone.
5. Rampe zurück, ruhiger Glyphenraum, Portal. Kein Kampf am Ausgang.

### Aufbau

Vorwärts ist −Z. Boden y = 0, außer der unteren Sohle y = −6. Gangbreite 4 m (x von −2 bis 2), soweit nichts anderes steht. Decke im Gang 3,4 m.

| Abschnitt | z | Boden | Maße | Inhalt |
| --- | --- | --- | --- | --- |
| Mund | 6 bis −14 | 0 | 6 × 20 × 4 m | Spawn `(0, 0,1, 4)`. Dorfbewohner `(2, 0, 2)`. Brennende Wandfackel `(−1,6, 1,5, −4)`, dort nimmt die getragene Fackel ihr Licht (der Halter bleibt an). Hinweis-Zone: Licht reicht nur wenige Meter. Checkpoint `l4_mund` `(0, 0, −8)`. Zwei Münzen. |
| Lehre | −14 bis −36 | 0 | 4 × 22 × 3,4 m | Spinne über der Mitte bei z = −22, Auslöser nur x −0,6 bis 0,6. Der Rand bei x = ±1,4 ist sicher. Übungsschacht bei z = −32, Landung `(0, −6, −32)`, Liane bei x = 2 zurück auf y = 0. Checkpoint `l4_tropf` `(0, 0, −36)`. |
| Quelle | −36 bis −52 | 0 | Raum x −8 bis 8, 16 m tief, Decke 6 m | Brunnen `(6, 0, −46)`. Juwel 1 in der Nische `(−7, 0,4, −48)`, um den Fels herum, kein Sprung über 2 m. Notiz „Höhle“. Pilze und Wurzeln als Schmuck. Münze. |
| Dunkelgang | −52 bis −78 | 0 | 3,5 × 26 × 3,2 m | Keine brennende Fackel am Anfang. Halter bei z = −60 und z = −72, aus, per Benutzen an. Wer den ersten anzündet, sieht den Gang. Nass-Zone z = −63 bis −65 löscht die getragene Fackel. Der Skorpion patrouilliert bei z = −68 zwischen x = −1,2 und 1,2, im Dunkeln nur als Silhouette. Die Schlinge und leises Gehen tragen hier. Der Halter bei z = −72 liegt hinter ihm und zündet die getragene Fackel wieder, sobald er brennt. Hinweis auf die Schlinge am Eingang des Gangs. |
| Schacht | −78 bis −90 oben, darunter bis −112 | 0 und −6 | Schacht 2,2 × 2,2 m bei z = −84 | Oben endet der Gang bei z = −88 an Geröll (Kulisse, keine Sprengung). Der Schacht ist der Weg. Landung sicher, `damage = 0`. Checkpoint `l4_untere` `(0, −6, −86)`. Untere Sohle x −2 bis 2, z −86 bis −112, Boden nass (`footstep_surface = water`). Eine Spinne bei z = −96, ein Skorpion bei z = −104. Seitenriss bei x = −4, 1,4 m breit, Kill-Zone ab y = −12, der Rand ist dunkel und ohne Steg. Juwel 2 auf einem Absatz `(2,5, −4,8, −98)`, Sprunghöhe 1,2 m, Weite unter 2 m. Rampe z −108 bis −114 von y = −6 auf y = 0. |
| Stollenmund | −114 bis −130 | 0 | Raum 12 × 16 × 5 m | Glyphen: `ruin_pedestal`, `ruin_pillar_broken`, eine `stone_wall`-Fläche. Checkpoint `l4_stollen` `(0, 0, −120)`. Juwel 3 `(5, 0,6, −122)`, davor eine Spinne, deren Faden die Schlinge löst. Kiste mit der eingeritzten Zeile, Notiz „Stollen“. Portal `(0, 0, −128)`, `next_scene = res://scenes/level_5.tscn`. |

Münzen auf dem Hauptweg: acht, etwa alle 16 m, plus die zwei am Mund sind in den acht enthalten. Drei Juwelen, alle abseits, keines auf der Laufleine.

Das Geheimnis dieses Levels ist die Nische mit Juwel 1 und der Absatz mit Juwel 2. Der Schacht ist der vorgesehene Weg, kein Geheimweg. Eine Eiswand für den späteren Eispickel liegt hier bewusst nicht: ohne Rückkehr aus dem Buch wäre sie toter Inhalt (Frage 4).

### Gegner und Figuren

| Figur | Anzahl | Verhalten | Skript |
| --- | --- | --- | --- |
| Dorfbewohner | 1, nur am Mund | Steht, eine Zeile, Idle falls das GLB eine hat | vorhandenes Modell, `village_routine` nicht nötig, Cutscene `say()` |
| Spinne | 3 (Lehre, untere Sohle, Juwel 3) | Hängt. Läuft der Spieler durch den 1,2-m-Kreis darunter, fällt sie in 0,35 s, trifft einmal, zieht sich in 1,2 s hoch und wartet 8 s. Schlinge: Faden reißt, sie fällt daneben und flieht, der Kreis ist zu. | neu `scripts/ceiling_drop.gd` |
| Skorpion | 2 (Dunkelgang, untere Sohle) | Patrouille 3 m. Im Stand ignoriert er bis 0,8 m (Berührung). Schleichen etwa 2,9 m, Rennen etwa 6 m, nasser Boden etwas weiter. 0,55 s Ankündigung (Modell hebt sich), Stoß 2,2 m. Treffer: `hurt` + `knockback`, dann 1,6 s Ruhe. Schlinge: 3 s Betäubung, `sling_target`. | neu `scripts/crawler.gd` |
| Wachen, Affen, Krokodile | keine | | |

Kein Sichtkegel. Der Skorpion hat keine Navigation um Ecken, die Gänge sind gerade. Berührung ist ein `Area3D` am Körper, kein Physik-Schubs, der den Spieler durch Wände drückt.

### Skripte, die Level 4 neu braucht

Die Signaturen stehen gesammelt in Abschnitt 6. Level 4 hängt zusätzlich `scripts/level_4_flow.gd` ein: zeigt den Dorfbewohner, spielt die eine Zeile einmal pro Besuch (nicht nach jedem Tod: Flag `l4_mouth_seen`), legt die getragene Fackel an, reagiert auf die Nass-Zone.

### Assets in Level 4

Wiederverwenden: `cliff.glb`, `rock_moss.glb`, `roots.glb`, `mushrooms.glb`, `torch.glb` (auf etwa 0,45 m Flammenhöhe skalieren), `ruin_pedestal`, `ruin_pillar_broken`, `ruin_rubble`, `stone_wall`, `crate.glb`, `jewel_t2.glb`, `coin`, `checkpoint`, `magic_portal`, `vine`, `brunnen`, `lever` wird hier nicht gebraucht.

Neu, Muss: Skorpion, Höhlenspinne. Prompt, Größe und Rig in Abschnitt 7. Bis die GLBs da sind, reicht eine braune Kapsel und eine dunkle Kugel. Die Mechanik hängt nicht am Mesh.

Neu, kann warten: Stalaktit-Bündel, Fledermaus. Die Höhle ist ohne sie spielbar.

## 4. Level 5 – Die verlassene Mine

### Geschichte

Der Stollen aus Level 4 ist die Mine der anderen Expedition. Der Rivale ist der Kapitän aus dem Prolog: nach dem Bruch hat er sich allein zur Stadt durchgeschlagen und ist unter einem verzogenen Rahmen eingeklemmt. Dafür spricht das vorhandene Modell `assets/prolog/captain.glb`, und die Geschichte klebt am Schiffbruch. Eine eigene Rivalen-Figur bleibt eine Option (Frage 1).

Er liegt bei `(−8, 0, −24)` unter Balken, das Modell um 80° auf die Seite gedreht, ohne Rig. Eine Dynamit-Stange liegt auf einer Kiste in der Kreuzung. Es gibt genau eine Ladung. Zwei Stellen nehmen sie an:

- Ihn freisprengen. Flag `rival_rescued`. Er gibt das dritte Juwel (`add_item("jewel")`, Flag `jewel_l5_3`) und eine Notiz mit dem Pass. Der kurze Durchbruch bleibt zu. Der Weg hinaus ist der nasse Querschlag.
- Den Durchbruch sprengen. Flag `rival_abandoned`. Der kurze Gang ist offen, der Kapitän bleibt liegen. Die Notiz und sein Juwel fehlen. Im kurzen Gang liegt eine kalte Zeile auf einem Brett („Die Ladung hat der Durchbruch bekommen“), Notiz `rival_left_note`, damit die Entscheidung im Buch sichtbar ist.

Die Flags schließen sich aus. `level_5_flow.gd` setzt beim Laden den schon gesprengten Zustand, weil ein Tod die Flags nicht löscht. Sterben vor dem Zünden legt die Stange wieder hin, falls sie noch im Inventar ist (`item_pickup` mit `once = true` entfernt sie nur nach dem Aufheben; ist sie verbraucht, liegt sie nicht neu).

Die Schleusenwache aus Level 3 bleibt die Dorfwache. Der Kapitän war nicht am Hebel.

### Ort, Stimmung, Licht, Musik

Verlassener Holzstollen im Kalk, nasser Querschlag mit einem Wasserstand wie der Sumpf. Stimmung: eng, staubig, dann das bekannte dunkle Wasser. Heller als die Höhle: Ambient etwa 0,08, ein paar praktische Lampen (dieselbe `torch.glb` plus `flicker_light.gd`). Die getragene Fackel aus Level 4 brennt hier weiter (`player_torch.gd` auch in dieser Szene). Am Ausgang, in der Cutscene vor dem Portal, bleibt sie im Mund des Stollens zurück. Level 6 startet im Tageslicht.

Musik: derselbe Track, weniger stark gefiltert als in der Höhle, dazu selten ein Holzklingen (vorhandenes `tap.wav`, leise, zufällig). Ein eigenes Mine-Stück ist local-todo.

### Mechanik

Dynamit ist keine Waffe und kein Vorrat. `item_id = "dynamite"`, Menge 1. An einer Stelle der Gruppe `blast_site` öffnet Benutzen den Dialog `scripts/choice_dialog.gd` mit dem Satz dieser Stelle. Ja zündet: 1,5 s Lunte, dann `moving_part.gd` räumt das Geröll, Partikel und ein kurzer Lichtblitz, `GameState.use_item("dynamite")`, Flag je nach Stelle. Nein lässt die Stange im Inventar. Die zweite Stelle verweigert danach mit einem Hinweis, die Ladung ist verbraucht.

Der lange Weg benutzt, was Level 1 und 3 schon können: ein Krokodil als Trittstein (`snap_interval = 0`, `warning_time` 0,9, `open_time` 0,7, also gutmütiger als Level 2) und ein Hebel, der einen Bohlensteg über dasselbe Wasser klappt (`lever.gd` plus `moving_part.gd`). Wer den Steg legt, muss das Krokodil nicht betreten. Das Wasser steigt nicht.

### Schwierigkeit und Dauer

Etwa 6–9 Minuten. Die Abkürzung ist etwa 4 Minuten und ohne Juwel. Der lange Weg etwa 9 Minuten, mit Brunnen, Krokodil und drei Juwelen, wenn man den Kapitän befreit hat (das dritte gibt er selbst). Kampf ist dieses eine Krokodil. Keine Skorpione, damit die Höhle ihr Tier behält.

### Aufbau

Ursprung am Stollenmund, Start `(0, 0,1, 4)`, Vorwärts −Z.

| Abschnitt | z | Boden | Maße | Inhalt |
| --- | --- | --- | --- | --- |
| Einfahrt | 6 bis −16 | 0 | 5 × 22 × 2,6 m | Holzrahmen aus Boxen (Balken 0,18 m). Checkpoint `l5_einfahrt` `(0, 0, −6)`. Notiz „Mine“ an der ersten Lampe. Münzen. |
| Kreuzung | −16 bis −30 | 0 | x −12 bis 6, 14 m tief, Decke 3 m | Checkpoint `l5_wahl` `(0, 0, −18)`, vor der Entscheidung. Dynamit auf der Kiste `(0, 0,8, −22)`. Kapitän `(−8, 0, −24)`, Sprengstelle `rival`, Geröll 2 m dick. Durchbruch bei z = −28, x −2 bis 2, Sprengstelle `shortcut`, eine Felsbox 1,2 m dick. Beide Stellen sind vor dem Zünden begehbar und lesbar (Hinweis-Zone). |
| Abkürzung | −28 bis −62 | 0 | 4 × 34 × 2,6 m | Nur nach `rival_abandoned`. Eine Decken-Lose (`ceiling_drop.gd` mit Felsbrocken statt Spinne, einmal `hurt`, kein Rückzug nach oben nötig: der Brocken bleibt liegen und blockt nicht die Mitte). Münzen. Kein Brunnen, kein Juwel. Mündet bei z = −62 in den Ausgang. |
| Querschlag | parallel, y = −4 | −4 | Rampe von `(−8, 0, −26)` nach `(−14, −4, −34)`, dann Gang x −16 bis −12, z −34 bis −56 | Die Tür ist das Geröll am Kapitän, offen nur mit `rival_rescued`. Brunnen auf dem trockenen Stück `(−12, −4, −36)`, Checkpoint `l5_sumpf` `(−14, −4, −38)`. Hebel `(−16, −4, −40)` klappt einen Steg über die Rinne. Die Rinne liegt z −42 bis −52, x −14,8 bis −13,2, Sohle y = −5,4, Wasserspiegel y = −4,7. Ein Krokodil bei `(−14, −4,7, −47)`. Die seitlichen Bänke enden an der Rinne, der Steg ist der trockene Weg. Juwel 1 auf einem Stein in der Rinne `(−15,2, −4,5, −49)`. Rampe von `(−14, −4, −56)` nach `(−4, 0, −62)`, dort mündet sie von Westen in den Ausgang. Juwel 2 auf dieser Rampe `(−8, −2, −59)`. |
| Ausgang | −62 bis −78 | 0 | 6 × 16 × 3 m | Checkpoint `l5_ausgang` `(0, 0, −66)`. Kalte Zugluft (Partikel, noch kein Wind-Schubs). Cutscene, 8 s, überspringbar: die Fackel bleibt im Halter `(−1,5, 1,4, −70)`. Portal `(0, 0, −74)`, `next_scene = res://scenes/level_6.tscn`. |

Acht Münzen auf dem Weg, den man läuft. Drei Juwelen nur über Rettung plus Querschlag. Die Abkürzung hat Münzen und die kurze Notiz, sonst nichts Verstecktes. Das ist der Preis der Abkürzung, passend zur Roadmap.

### Gegner und Figuren

| Figur | Anzahl | Verhalten | Skript |
| --- | --- | --- | --- |
| Kapitän | 1 | Liegt, bis die Stelle `rival` zündet. Dann Cutscene: er rollt frei (Tween auf einen Marker `(−6, 0, −22)`), ein Satz, Juwel, Notiz. Danach Idle oder weiter liegend-sitzend, ohne Laufzyklus. | `level_5_flow.gd`, `cutscene.gd`, Modell `captain.glb` |
| Krokodil | 1, nur Querschlag | Wie Level 1, langsamere Werte oben. Schlinge hält das Maul zu (`stun_time` ist schon am Krokodil). | `scenes/animals/crocodile.tscn` |
| Decken-Lose | 1, nur Abkürzung | Fels fällt einmal, `hurt`, bleibt als Hindernis am Rand | `ceiling_drop.gd` mit Fels-Mesh |
| Wachen, Skorpione, Spinnen | keine | | |

### Assets in Level 5

Wiederverwenden: `crate.glb`, `barrel.glb`, `torch.glb`, `cliff.glb`, `ruin_rubble.glb` als Geröll vor dem Kapitän, `lever.glb`, `crocodile`, `jewel_t2`, `coin`, `checkpoint`, `portal`, `brunnen`, `captain.glb`, Bohlen aus Boxen mit dem Holzmaterial aus Level 3 (`assets/level3/wood_planks.png`, triplanar, wie im Generator von Level 3). Wasserfläche: Ebene mit dem Sumpf- oder Meeres-Shader, statische Höhe, keine `rising_water.gd`.

Neu, Muss: Dynamit-Bündel. Bis dahin eine rote Box 0,22 m.

Neu, kann warten: Hunt (Loren) als leere Deko, Fledermaus an der First. Keine Lore zum Schieben in diesem Akt. Das wäre ein zweites Fahrzeug und neue Physik.

## 5. Level 6 – Der Bergpass

### Geschichte

Der Stollen endet im Freien, zum ersten Mal seit Level 1 unter offenem Himmel. Der Pass ist der Abschluss von Akt 2. Unten im Tal, unerreichbar, steht die Lost City: dieselben Tore und Säulen wie in Level 1, klein, im Nebel, ohne Kollision. Das Buch bekommt die Notiz „Die Stadt“.

Figuren auf dem Aussichtspunkt (Boden y = 12,2):

- `villager_freed`: der Dorfbewohner bei `(2, 12,2, −96)`. Er ist über den Berg gekommen, den er kennt, und nennt die Stadt. Eine Zeile.
- `rival_rescued`: der Kapitän bei `(−2, 12,2, −96)`. Er will hinunter und den Schatz holen. Eine Zeile, ein Vorgeschmack auf das Schatzjäger-Ende in Level 9, noch ohne Entscheidung.
- Beide Flags: beide stehen da, zwei Sätze nacheinander in einer Cutscene.
- Keins von beiden: die Aussicht bleibt, eine Notiz im Schnee übernimmt den Satz. Der Akt endet auch dann.

Keine neue Entscheidung. Die Waage ist schon in Level 2 und 5 gefallen.

### Ort, Stimmung, Licht, Musik

Hochgelegener Pass, Schnee auf dem Kalk, Eiswände, ein kurzer Grat. Stimmung: kalt, weit, nach der Höhle fast grell, aber der Weg bleibt ein Band und kein offenes Feld. Himmel blass, Sonne hoch und weißlich (Elevation etwa 35°, Energie mäßig, Schatten weich und kurz). Nebel hellblau, Dichte gering, die Stadt erst ab etwa 40 m im Dunst. Ambient 0,45, damit der Schnee nicht grau wird und nicht ausbrennt. Kein Regen, keine Fackel.

Musik: der vorhandene Track ohne Low-Pass, etwas leiser, dazu Wind. An der Aussicht darf die Melodie ungeschnitten laufen. Ein eigenes Pass-Stück ist local-todo. Der Filter-Knoten aus Level 4 setzt hier den Low-Pass aus.

### Mechanik

Der Eispickel liegt auf dem Weg, `item_id = "ice_axe"`, `once = true`, bevor die erste Wand kommt. Klettern ist kein freier Kletter-Controller. `scripts/ice_wall.gd`: im Bereich, mit Eispickel, Benutzen. Die Physik des Spielers geht aus, ein Tween zieht ihn in etwa 1,4 s an Marker-Griffen hoch (Abstand der Griffe 1,1 m, also unter der Sprunghöhe, falls man den Tween später durch Sprünge ersetzt). Oben geht die Physik an, der Spieler steht auf dem Absatz. Ohne Pickel nur der Hinweis. Abbrechen gibt es nicht, die Tutorialwand ist kurz und der Boden darunter ist sicher. Die Wände sind 3,0 m, 4,2 m und eine seitliche 2,5 m für Juwel 3. Alles darüber wäre eine Liane oder ein anderer Weg. Die Liane bleibt das Werkzeug für Löcher, der Pickel das Werkzeug für blankes Eis.

Wind: `scripts/wind_gust.gd` in markierten Zonen ruft `player.add_push` jede Physik-Frame. Geduckt bleibt etwa 15 % des Schubs. Der Wind drückt gegen eine Felswand (`rock_moss.glb`), nicht über die Kante. Die Kante hat einen 0,4 m hohen Tritt. Wer abspringt, fällt in eine Kill-Zone 8 m tiefer. Normales Gehen bleibt auf dem Weg.

Eisbrücke: `scripts/ice_bridge.gd`. Nach 3,5 s Belastung (laufen zählt, der erste Schritt startet) kippt sie über `moving_part.gd`. Darunter liegt ein Schneeboden, `hurt()` einmal, eine Rampe zurück. Die Brücke ist 8 m lang. Bei 5 m/s ist sie in 1,6 s überquert, im Schleichen in etwa 3,6 s, also knapp zu langsam. Das lehrt: hier laufen, im Wind daneben ducken. Risse im Material sind von Anfang an sichtbar (helles Decal oder eine zweite Mesh-Lage). Die erste und einzige Brücke ist diese.

### Schwierigkeit und Dauer

Etwa 8–12 Minuten. Kein neuer Gegner. Die Reihenfolge: Pickel aufheben, Wand ohne Strafe, Wind gegen eine Wand, Brücke mit weicher Strafe, höhere Wand, Aussicht. Juwel 3 ist eine kurze dritte Wand abseits. Wer die Brücke bricht, verliert ein Leben und eine halbe Minute, nicht den Checkpoint-Fortschritt darüber (der Checkpoint steht vor der Brücke und der nächste erst nach der zweiten Wand; die Brücke selbst hat keinen Checkpoint auf der brüchigen Fläche).

### Aufbau

Start `(0, 0,1, 4)` am Stollenmund im Schnee. Der Boden steigt.

| Abschnitt | z | Boden | Maße | Inhalt |
| --- | --- | --- | --- | --- |
| Schneegraben | 4 bis −20 | 0 bis 2 | 6 m breit, Seiten mit Tritt | Eispickel `(0, 1,2, −8)` auf einer Kiste. Checkpoint `l6_axt` `(0, 1, −12)`. Windzone z −15 bis −19, Schub +X, Felswand bei x = 3, Weg bei x = 0. Zwei Münzen. Notiz „Eispickel“ beim Aufheben (der Pickup setzt sie, oder eine Note-Zone). |
| Erste Wand | −20 bis −36 | 2, Absatz auf 5 | Wand bei z = −28, 3,0 m hoch, 3 m breit | Drei Griffe. Oben Plateau 8 × 6 m, y = 5. Juwel 1 seitlich `(3, 5,2, −30)`, auf dem Plateau, zwei Schritte abseits, kein Extra-Klettern. Checkpoint `l6_wand1` `(0, 5, −32)`. |
| Grat | −36 bis −70 | 5 aufsteigend auf 8 | 3,5 m breit | Der Boden erreicht y = 6,5 an der Brücke und y = 8 am Fuß der zweiten Wand. Wind z −40 bis −46, stärker, wieder gegen Fels. Die Kante hat den 0,4-m-Tritt. Eisbrücke z −48 bis −56, y = 6,5, 2 m breit, 8 m lang. Darunter Schneebrett y = 2, Rampe an der Seite zurück, Juwel 2 `(0, 2,2, −52)` auf diesem Brett (wer fällt, findet es; eine Liane bei x = 2 führt auch freiwillig hinunter). Checkpoint `l6_grat` `(0, 7, −64)`. Brunnen in der Nische `(−5, 7, −66)`, Fels über dem Becken, 4 m tief, 3 m hoch, offen zum Weg. |
| Zweite Wand | −70 bis −88 | 8, Absatz 12,2 | Wand 4,2 m, vier Griffe | Unten bleibt der Aufsatz begehbar, der Boden unter der Wand ist der Weg. Oben y = 12,2. Checkpoint `l6_wand2` `(0, 12,2, −84)`. |
| Aussicht | −88 bis −110 | 12,2 | Plattform 16 × 12 m | Stadt-Kulisse bei z = −185, y = 0, rund 90 m vor dem Aussichtspunkt: `gate_realistic.glb` und `pillar.glb`, Maßstab 2, keine Kollision, kein Portal-Skript, Nebel dazwischen. Trigger bei z = −94 startet die Cutscene (8–10 s, überspringbar), setzt `l6_vista_seen` und die Notiz. Figuren auf y = 12,2. Juwel 3: seitliche Eiswand bei x = 8, z = −92, 2,5 m, Absatz `(8, 14,7, −92)`. Portal `(0, 12,2, −104)`, `next_scene = res://scenes/level_7.tscn`. Die Datei darf fehlen: `level_completed` prüft `ResourceLoader.exists` und zeigt dann den bekannten Hinweis. |

Sechs Münzen. Drei Juwelen. Der Brunnen steht vor der zweiten Wand, nach der Stelle, an der die Brücke ein Leben kosten kann.

Das Geheimnis ist Juwel 2 unter der Brücke und die kurze Seitenwand für Juwel 3. Beides ist mit dem Pickel und einer Liane erreichbar, ohne Flag aus einem anderen Level.

### Gegner und Figuren

Keine Tiere. Der Wind und die Brücke sind die Gefahr. Dorfbewohner und Kapitän stehen nur auf der Aussicht, gesteuert von `scripts/level_6_flow.gd` anhand der Flags. Kein Dialogbaum: die Cutscene ruft `say()` zweimal.

### Assets in Level 6

Wiederverwenden: `cliff.glb` und `rock_wall_tall.glb` als Wand und als Stadt-Ferne zusammen mit `temple_gate` / `magic_portal` (Portal-Skript entfernen oder die Area nicht mitnehmen: lieber die Tor-GLBs `assets/ruins/gate_realistic.glb` und `temple_gate_large.glb`, `pillar.glb`, `stone_wall`), `crate.glb`, `vine`, `brunnen`, `jewel`, `coin`, `checkpoint`, `portal` nur am echten Ausgang, `villager.glb`, `captain.glb`. Schnee ist ein Material auf den Bodenboxen (Albedo hell, Rauheit hoch), Eis ein zweites Material (Albedo blassblau, Rauheit niedrig, leichte Transparenz). Beides ohne neues Mesh. Eiszapfen können Kegel sein.

Neu, Muss: Eispickel.

Neu, kann warten: Eiszapfen-Bündel. Die Wände lesen sich auch als helle `cliff.glb` mit Eismaterial.

## 6. Skripte

Vorhandenes, das Akt 2 nur benutzt: `brunnen.gd`, `checkpoint.gd`, `magic_portal.gd`, `lever.gd`, `moving_part.gd`, `vine.gd`, `kill_zone.gd`, `item_pickup.gd`, `note_trigger.gd`, `hint_zone.gd`, `flicker_light.gd`, `cutscene.gd`, `crocodile_stepping_stone.gd`, `sling.gd` (über die Gruppe), `coin.gd`, `game_state.gd` (`drink`, `refill_bottle`, `hurt`, `add_item`, `use_item`, `set_flag`, `unlock_note`).

Bewusst ungenutzt: `guard.gd` (keine Sichtkegel), `hiding_zone.gd` (kein Gras), `scared_animal.gd` (blockt und flieht, das ist der Papagei, nicht ein Skorpion), `rising_water.gd`, `round_pit.gd` (die 12-m-Kachel ist ein Dschungel-Timer, der Höhlenschacht ist kleiner und tötet nicht), `grass_field.gd`.

`player.gd`: nur `add_push`, wie in Abschnitt 2. Die Kapsel bleibt.

`player_foley.gd`: keine Änderung. Höhlensohle und Wasser setzen `footstep_surface`.

`game_state.gd`: neue Notiz-IDs, keine neue Flaschen-Logik. Flags statt eines `decisions`-Dictionary (Frage 2): `l4_mouth_seen`, `rival_rescued`, `rival_abandoned`, `jewel_l5_3`, `l6_vista_seen`. Die Juwel-Flags `jewel_l4_1` bis `jewel_l6_3` setzen die Pickups.

`book_ui.gd`: `ITEM_NAMES` um `dynamite` und `ice_axe`. Die Flasche steht schon im HUD, nicht als Zähler im Inventar.

Neue Dateien:

### `scripts/player_torch.gd` (Node3D im Level)

Ein `OmniLight3D`, dessen Knoten jeden Frame der Spielerposition folgt (kein `RemoteTransform3D` an der Fackel: das schrieb die Fackel-Transform auf den Spieler). `@export range_m := 7.0`, `energy := 2.2`, `attenuation := 1.0`, `light_color`. Level 4 setzt `energy = 1.8`, `attenuation = 0.45`. `func extinguish()` und `func relight()`. `is_lit` lesbar. Gruppe `player_torch`. Level 4 und 5 legen einen Knoten an, Level 6 nicht. Schatten aus.

### `scripts/wall_torch.gd` (Node3D)

Wie der Hebel: Area, Hinweis „%s: Fackel anzünden“, Benutzen. `@export starts_lit`. Signal `lit`. Schaltet Mesh-Flamme und `OmniLight3D` mit `flicker_light.gd`. Gruppe `torch_source`. Steht der Spieler mit gelöschter Fackel an einer brennenden Wandfackel, ruft sie `relight()` auf der Gruppe `player_torch`.

### `scripts/douse_zone.gd` (Area3D)

Beim Betreten, wenn die Spielerfackel brennt: `extinguish()`, einmal pro Betreten, Hinweis „Das Wasser löscht die Flamme.“

### `scripts/drop_shaft.gd` (Area3D, am unteren Ende oder als Melder)

Der Fall selbst ist Physik (Loch, 6 m, Boden). Das Skript setzt beim Landen den Checkpoint-Hinweis nicht selbst. `@export damage := 0`. Bei `damage > 0` einmal `hurt()`. In Level 4 bleibt `damage = 0`. Signal `landed`.

### `scripts/crawler.gd` (CharacterBody3D)

`@export patrol_offset: Vector3`, `patrol_speed := 1.1`, `notice_radius := 6.0`, `sneak_radius := 2.5`, `touch_radius := 0.8`, `lunge_distance := 2.2`, `windup := 0.55`, `stun_time := 3.0`, `note_id := "scorpion"`. Zustände: Patrouille, Ankündigung, Stoß, Betäubung. Bei `movement_loudness() == 0` gilt nur `touch_radius`. Sonst `lerpf(sneak_radius, notice_radius, clampf(loudness, 0, 1))`: Schleichen (0,12) etwa 2,9 m, Rennen 6 m, nasser Boden etwas weiter, weil die Schritte lauter gemeldet werden. `func sling_hit()` betäubt. Treffer über `Area3D`: `GameState.hurt` und `player.knockback`, höchstens einmal pro Stoß. Kein `NavigationAgent`.

### `scripts/ceiling_drop.gd` (Node3D)

`@export drop_distance := 2.4`, `trigger_radius := 1.2`, `recover_time := 8.0`, `note_id := "spider"`. Hängt, fällt, `hurt` plus `knockback` wenn der Spieler im Kreis ist, geht hoch. `func sling_hit()` löst den Faden: das Modell fällt seitlich, der Trigger geht aus, kein zweiter Fall. Für die Lose in Level 5: `@export stays_down := false`. Dann kein Rückweg nach oben, ein Treffer, der Körper bleibt am Rand liegen (`end_offset` zur Seite).

### `scripts/blast_site.gd` (Node3D)

`@export site_id: String` (`rival` oder `shortcut`), `@export prompt: String`, `@export rubble: NodePath` (Knoten mit `moving_part.gd` oder einer `open()`-Methode). Gruppe `blast_site`. `func detonate()` spielt die Lunte, ruft `activate()` am Geröll, setzt das Flag, `use_item("dynamite")`. `func is_open() -> bool` liest das Flag, damit der Flow beim Laden denselben Zustand herstellt (`activate` sofort, ohne Lunte).

### `scripts/choice_dialog.gd` (CanvasLayer, Autoload oder pro Level eine Instanz)

Papier wie das Buch (`book_ui.gd` Farben). `func ask(title: String, body: String, yes_text: String, no_text: String) -> void`, Signal `chosen(yes: bool)`. Pausiert, Maus sichtbar, auch mit Quadrat/Kreuz und den zwei Buttons. Eine Instanz reicht. Level 5 ruft sie von der Sprengstelle, bevor `detonate()` läuft.

### `scripts/ice_wall.gd` (Node3D)

`@export required_item := "ice_axe"`, `@export holds: Array[NodePath]` (Marker von unten nach oben), `@export climb_time := 1.4`. Area, Benutzen. Ohne Item ein Hinweis. Mit Item: `set_physics_process(false)` am Spieler, Tween über die Marker, danach Physik an und Position auf dem letzten Marker plus 0,2 m zur sicheren Seite. Signal `climbed`. Der Spieler kann die Wand kein zweites Mal „verbrauchen“.

### `scripts/wind_gust.gd` (Area3D)

`@export push := Vector3(6, 0, 0)` (Meter pro Sekunde, wird mit `delta` malgenommen), `@export crouch_factor := 0.15`. Solange der Spieler drin ist, `add_push(push * delta * faktor)`. Faktor ist `crouch_factor`, wenn `is_sneaking`.

### `scripts/ice_bridge.gd` (AnimatableBody3D oder Node3D mit Boden)

`@export crack_time := 3.5`, `@export fall_offset := Vector3(0, -4, 0)`. Timer läuft, sobald der Spieler den Boden berührt, und pausiert nicht beim Schleichen. Bei Null `moving_part`-artig kippen. Der Boden darunter fängt ab. Einmalig. Sichtbare Risse sind ein Kind-Mesh, das von Anfang an da ist.

### `scripts/music_filter.gd` (Node im Level)

`@export cutoff_hz := 800.0`, `@export enabled_on_ready := true`. Legt einen `AudioEffectLowPassFilter` auf den Music-Bus, solange das Level lädt, und nimmt ihn in `_exit_tree` wieder weg. Level 4: an, tief. Level 5: an, höher (etwa 1800 Hz). Level 6: aus. Die Lautstärke des Autoloads bleibt der Regler in den Optionen.

### `scripts/level_4_flow.gd`, `level_5_flow.gd`, `level_6_flow.gd`

Dünn, nach dem Vorbild von `level_3_flow.gd`. Sie verdrahten Cutscenes, Flags und den Zustand nach einem Neuladen. Keine eigene Physik.

Level 4: Dorfbewohner-Zeile einmal (`l4_mouth_seen`), Fackel anlegen, Portal ist offen.

Level 5: liegt `rival_rescued` oder `rival_abandoned`, ist die passende Stelle schon offen und die andere zu. Die Dynamit-Pickup-Szene ist weg, wenn das Item schon da war oder verbraucht ist. Querschlag-Kollision am Kapitän-Geröll ist die Tür: offen nur bei `rival_rescued`.

Level 6: Figuren nach Flags ein- oder ausblenden. Vista-Trigger einmal. Portal auf Level 7 zeigen, auch wenn die Szene fehlt.

### Notizen (Texte kurz, Ton wie die vorhandenen)

| ID | Titel | Wann |
| --- | --- | --- |
| `cave` | Die Höhlen | Quelle, Level 4 |
| `torch` | Fackeln | erste Wandfackel |
| `scorpion` | Skorpione | `note_id` am Crawler, erste Sichtung |
| `spider` | Spinnen | `note_id` an der ersten Spinne |
| `mine` | Die Mine | Einfahrt Level 5 |
| `dynamite` | Dynamit | beim Aufheben |
| `rival` | Der Kapitän | beim Ansprechen oder beim Zünden der Rettung |
| `rival_left_note` | Eine kalte Zeile | nur auf der Abkürzung |
| `ice_axe` | Der Eispickel | beim Aufheben |
| `pass` | Der Pass | Windzone oder erste Wand |
| `lost_city_glimpse` | Die Stadt | Aussicht |

Die Texte sagen, was der Spieler tun kann (Schlinge, Ducken, Brunnen, eine Ladung), im selben Ton wie die Notiz zur Schlinge.

### Tests

`tools/test_level_4.gd` (und 5, 6), headless, nach dem Muster von `tools/test_drink_bottle.gd` und `tools/test_level_polish.gd`:

- Szene lädt, Spieler in der Gruppe, Portal-`next_scene` stimmt.
- Genau ein Knoten in der Gruppe `brunnen` (Level 5: einer, und er liegt im Querschlag).
- Checkpoints haben eindeutige IDs.
- Notiz-IDs aus der Tabelle existieren in `GameState.NOTES`.
- Level 5: eine Dynamit-Pickup-Menge, zwei `blast_site`, nach simuliertem `rival_rescued` ist der Durchbruch zu und der Querschlag auf.
- Level 6: drei `ice_wall`, eine `ice_bridge`, Portal-Pfad `level_7.tscn`.
- `add_push` verändert die Horizontale genau eine Physik-Frame lang.

Kein Lauf durch die ganze Geometrie in diesem Test. Der menschliche Durchlauf steht in der Abnahme.

## 7. Assets

### Wiederverwenden

| Bedarf | Datei |
| --- | --- |
| Fels, Höhlenwand, Passwand | `assets/level3/cliff.glb`, `assets/nature/rock_moss.glb`, `assets/terrain/rock_wall_tall.glb`, `assets/terrain/rock_wall_vegetation.glb` sparsam |
| Wurzeln, Pilze (Höhle, mit Emission-Material als schwaches Leuchten) | `assets/nature/roots.glb`, `assets/deco/mushrooms.glb` |
| Fackel, Halter | `assets/props/torch.glb` |
| Glyphen, Geröll, Stadt-Ferne | `assets/ruins/ruin_pedestal.glb`, `ruin_pillar_broken.glb`, `ruin_rubble.glb`, `stone_wall` bzw. `assets/ruins/stone_wall_realistic.glb`, `gate_realistic.glb`, `temple_gate_large.glb`, `pillar.glb` |
| Kisten, Fässer, Holz | `assets/props/crate.glb`, `barrel.glb`, `assets/level3/wood_planks.png` |
| Juwel, Münze, Checkpoint, Portal, Hebel, Liane, Brunnen | vorhandene Szenen |
| Krokodil | `scenes/animals/crocodile.tscn` |
| Dorfbewohner, Kapitän | `assets/village/villager.glb`, `assets/prolog/captain.glb` |
| Boden, Schnee, Eis, Schacht | Box- und Zylinder-Meshes, zwei Materialien |

`torch.glb` wird im Editor auf eine Flamme von etwa 0,4 m skaliert. Wirkt das Modell nicht wie eine Handfackel, bleibt es Wandfackel, und die getragene Flamme ist nur das Licht plus ein kleines Quad. Dafür gibt es kein Muss-Modell.

### Neue Meshy-Modelle

Vier Muss-Modelle für alle drei Level. Fünf weitere sind Schmuck. Keins der Muss-Modelle braucht ein Rig: Skorpion und Spinne bewegen sich über Tween und eine leichte Nick-Bewegung des ganzen Meshs, so wie das Krokodil ohne Biss-Animation den Kopf hebt. Ein Meshy-Rig für den Skorpion lohnt erst, wenn `check_rigging` das Mesh überhaupt annimmt. Viele Beine scheitern dort oft. Das ist kein Blocker.

Stil wie die späteren Spiel-Assets (Dorf, Level-3-Requisiten): stilisiert-realistisch, mittlere bis niedrige Polygonzahl, handgemalte Textur. Nicht der flache Prolog-Look und nicht Meshy 7 Ultra. Vorschlag für den Lauf: Geometrie `meshy-t2` (Spiel-Polygonzahl), Textur `meshy-6` oder die zum Preview gehörende Refine-Textur. Erst die Vorschau, Paul gibt frei, dann Refine. Das steht so in `AGENTS.md`. Jeder Lauf auf einem Branch `asset/<name>`, Prompt und task_id danach in `docs/meshy-assets.md`. Dieser Plan erzeugt nichts davon.

Gemeinsamer Schluss, den jeder Prompt schon enthält: isolated game prop, no ground plane, no base, no people.

#### Muss

1. **Skorpion** (`assets/animals/scorpion.glb`), Level 4. Größe im Spiel: 0,75 m lang, 0,22 m hoch, 0,40 m breit. Origin unten Mitte. Rig: nein. Animation: Nick und Stoß per Tween in `crawler.gd`.

```text
A single jungle cave scorpion in a low crouch, both claws forward, segmented tail curled over its back with a small stinger, dark brown armored plates and dull amber highlights, stylized realistic game creature, medium-low poly, whole body visible, three-quarter view, isolated on no ground
```

2. **Höhlenspinne** (`assets/animals/cave_spider.glb`), Level 4. Körper 0,35 m, Beinspanne 0,9 m. Hängend modellieren, der Aufhängepunkt ist oben, `ceiling_drop.gd` setzt den Knoten an die Decke. Rig: nein.

```text
A single large cave spider hanging upside down, eight legs tucked close to a round body, dark abdomen with faint dull-red markings, brown-black carapace, stylized realistic game creature, medium-low poly, isolated, no web, no ground
```

3. **Dynamit** (`assets/props/dynamite.glb`), Level 5. Bündel 0,22 m lang, 0,12 m dick. Rig: nein.

```text
A bundle of three short dynamite sticks tied with rough twine, worn red paper wrappers, one short tan fuse, stylized realistic game item, medium-low poly, isolated prop, no ground, no explosion, no hands
```

4. **Eispickel** (`assets/props/ice_axe.glb`), Level 6. 0,70 m lang. Rig: nein. Im Spiel leicht schräg auf der Kiste, Achse entlang Y des GLB, damit die Wand-Szene ihn auch als Icon am Hinweis zeigen kann.

```text
A mountaineering ice axe with a wooden shaft, steel pick and adze, a small leather wrist loop, light frost on the metal, stylized realistic game item, medium-low poly, isolated prop, diagonal, no ground, no hands
```

#### Kann warten

5. **Fledermaus** (`assets/animals/bat.glb`), Deko an der First in Level 4 oder 5. Spannweite 0,45 m. Rig: nein. Ein Sinus auf der Höhe reicht. Priorität: kann warten.

```text
A single small cave bat with wings half open, dark brown fur, thin leather wings, feet together, stylized realistic game creature, medium-low poly, isolated, no ground
```

6. **Hunt** (`assets/props/mine_cart.glb`), Deko in der Einfahrt von Level 5. 1,2 m lang, 0,7 m breit, 0,75 m hoch. Rig: nein. Keine fahrbare Lore. Priorität: kann warten.

```text
A small empty wooden mine cart with four iron wheels, weathered planks, rusted metal straps, open top, stylized realistic game prop, medium-low poly, isolated, no tracks, no ground
```

7. **Stalaktiten** (`assets/nature/stalactite_cluster.glb`), Höhlendecke. 1,6 m hoch, 1,2 m breit, Origin an der Deckenplatte oben. Rig: nein. Priorität: kann warten.

```text
A cluster of wet grey limestone stalactites hanging from a short flat ceiling patch, spikes of different lengths, stylized realistic game environment piece, medium-low poly, isolated, no stalagmites, no ground
```

8. **Eiszapfen** (`assets/nature/icicle_cluster.glb`), Passdecken und die Eiswand. 1,4 m hoch, 1,0 m breit, Origin oben. Rig: nein. Priorität: kann warten.

```text
A cluster of clear blue icicles hanging from a short frozen rock lip, varied lengths, frosted white tips, stylized realistic game environment piece, medium-low poly, isolated, no ground
```

9. **Eigener Rivale** (`assets/character/rival.glb`), nur wenn Frage 1 gegen den Kapitän entschieden wird. 1,8 m, A-Pose. Rig: ja, dann Idle. Solange der Default gilt, wird dieses Modell nicht bestellt. Priorität: kann warten, und nur nach der Entscheidung.

```text
A rugged European explorer man around forty, short dark beard, torn khaki shirt, brown trousers, boots, standing upright in a relaxed A-pose, arms slightly away from the body, stylized realistic game character, medium-low poly, full body, no weapons, no ground
```

Polygon-Ziel nach dem Cleanup in Blender: Kreatur unter 8 000 Dreiecke, Requisite unter 3 000, Umgebungsteil unter 5 000. Darüber decimieren, bevor die Datei nach `assets/` geht. Keine Datei über 25 MB.

## 8. Lieber lokal im Godot-Editor (local-todo)

Diese Punkte sind Kandidaten für Issues mit dem Label `local-todo`, für Claude Code am Rechner mit Godot-MCP. Der Cloud-Lauf kann die Platzhalter-Materialien und die Lichter mit Zahlen setzen. Das Feintuning braucht den Viewport.

1. **Level 4, Dunkelheit.** Ambient, Nebel und Glow so ziehen, dass die 7-m-Fackel den nächsten Skorpion zeigt und die Ecke dahinter nur als Silhouette dasteht. Nasse Flächen, Glyphen nicht grell. Fackel-Omnis ohne Schatten.
2. **Level 5, Stollen.** Balken und Lampen setzen, ohne pro Balken einen Physik-Körper. Wo es viele gleiche Hölzer sind: ein MultiMesh oder wenige zusammengesetzte StaticBodies. Die Holztextur aus Level 3 wiederverwenden.
3. **Level 6, Schnee und Aussicht.** Schneematerial, Eismaterial, Himmel, die Stadt aus vorhandenen Toren und Säulen in den Nebel stellen, die Kamerafahrt der Cutscene im Viewport richten. Der Grat bleibt ein Band, kein Gelände zum Bemalen.
4. **Musikdateien.** Drei Ogg-Stücke (Höhle, Mine, Pass), wenn der gefilterte vorhandene Track nicht trägt. `scripts/music.gd` kann dann den Stream wechseln. Bis dahin reicht `music_filter.gd`.
5. **Kein Navmesh backen.** Die Gegner laufen gerade Strecken. Ein Backen lohnt erst, wenn später Wachen in die Mine sollen.
6. **Kollision der neuen GLBs** nach dem Import prüfen: konvex oder einfache Form, nicht Concave. Skalierung in Metern, Origin am Boden (Skorpion, Dynamit, Pickel) oder an der Decke (Spinne, Zapfen).

Terrain3D bleibt für diese drei Level aus. Die bestehenden Level sind gebaute Wege, und ein bemaltes Gelände würde die Physik-Körper und die Dreiecke in die Nähe von Level 2 ziehen.

## 9. Performance

Referenz Level 2: 1,74 Mio. Dreiecke, 1262 Physik-Körper. Ziel für jede der drei neuen Szenen, gemessen im Debugger (Monitore Rendering und Physics), in der gesamten Szene und nicht nur im Bild:

| Größe | Ziel | Harte Grenze |
| --- | --- | --- |
| Dreiecke | unter 400 000 | 700 000 |
| Physik-Körper | unter 350 | 500 |
| Bewegte Gegner gleichzeitig | Level 4: höchstens 5 (3 Spinnen, 2 Skorpione). Level 5: 1 Krokodil und 1 Lose. Level 6: keine | |
| Lichter mit Schatten | die eine Direktionalleuchte, und in Level 4/5 darf sie aus sein | Fackel-Omnis ohne Schatten |
| OmniLights aktiv | Spielerfackel plus höchstens 6 | weitere Halter erst beim Anzünden einschalten |
| Gras, Terrain3D, Concave auf Schmuck | aus | |

Hebel dafür: große Boden- und Wandboxen, instanzierte GLBs mit einfacher Kollision, Schmuck ohne Body, Dressing in der eigenen Szene und damit abschaltbar zum Messen. Wenn eine Szene die harte Grenze reißt, geht zuerst Schmuck weg, nicht die Gegner-Logik.

Grafikstufe Niedrig aus `scripts/settings.gd` gilt unverändert (kein SSAO/SSIL/SSR/SDFGI, kürzere Schatten). Die Höhle darf auf Niedrig nicht vollständig schwarz werden: die Fackel-Omnis sind echte Lichter und bleiben auf beiden Stufen an. Kein volumetrischer Nebel als einziges Mittel, die Tiefe zu zeigen. Der normale Nebel reicht.

## 10. Bau-Reihenfolge

Jeder Meilenstein ist ein eigener Branch und ein PR. Meshy läuft nur auf `asset/<name>`, mit Vorschau vor dem Refine. Dieser Plan ist Meilenstein 0.

| Nr. | Inhalt | Fertig, wenn |
| --- | --- | --- |
| 0 | Dieser Plan | PR steht, keine Szenen |
| 1 | Gerüst ohne neue Kunst. `GameState.LEVELS` zeigt auf die drei Szenen. Portal in Level 3 auf Level 4. Notizen, `ITEM_NAMES`, `add_push`, `choice_dialog`, `player_torch`, `wall_torch`, `drop_shaft`, `music_filter`. Level 4 als Greybox: Mund bis Portal, ein Schacht, Brunnen, vier Checkpoints, Fackel, Platzhalter-Kapseln. Headless-Test lädt die Szene. | Von Level 3 ins Portal, in der Höhle laufen, am Brunnen füllen, unten ankommen, Portal nach Level 5 (Szene darf noch fehlen und zeigt dann den bekannten Hinweis) |
| 2 | Level 4 spielbar. `crawler`, `ceiling_drop`, `douse_zone`, `level_4_flow`, Juwelen, Münzen, Notizen, untere Sohle, Kill-Riss. Platzhalter-Meshes, bis die GLBs mergen. | Abnahme Level 4 |
| 3 | Level 5 Greybox mit beiden Wegen, einer Ladung, Dialog, Krokodil, Hebelsteg, Brunnen nur im Querschlag, Flags überleben den Tod. | Abnahme Level 5, beide Entscheidungen je einmal |
| 4 | Level 6 Greybox. Pickel, drei Wände, Wind, eine Brücke, Brunnen in der Nische, Aussicht aus vorhandenen Toren, Figuren nach Flags, Portal auf `level_7.tscn`. | Abnahme Level 6 |
| 5 | Asset-Branches für die vier Muss-Modelle, Blender (Meter, Origin, Decimate), einbauen. | Modelle ersetzen die Platzhalter, Dreieckszahl bleibt im Budget |
| 6 | local-todo Licht, Materialien, Aussicht, optionale Modelle 5–8, Musik, wenn gewünscht | Paul mergt |

Meilenstein 1 bis 4 können mit Boxen und Kapseln alles entscheiden, was Gameplay ist. Auf die GLBs wartet nur die Silhouette.

## 11. Abnahme

Für jedes Level, zusätzlich zu den Headless-Tests:

- Das Portal des vorigen Levels lädt diese Szene, der Spielstand (Leben, Flasche, Schlinge, Flags) bleibt.
- Jeder Checkpoint setzt den Spawn, ein Tod lädt neu und legt den Spieler dorthin. Münzen des Levels liegen wieder, Juwelen mit gesetztem Flag nicht.
- Der Brunnen füllt eine leere Flasche und lehnt eine volle ab. Trinken heilt ein Leben.
- Die neue Mechanik ist in den ersten zwei Minuten einmal harmlos zu sehen (Spinne am Rand, Dialog vor dem Zünden, erste Eiswand ohne Strafe).
- Die drei Juwelen sind abseits und im Buch als Juwel sichtbar.
- Die genannten Notizen erscheinen.
- Debug-Ausgabe ohne neue Fehler. Ein Durchlauf auf Grafik Hoch und einer auf Niedrig. Die Höhle bleibt mit Fackel lesbar.
- Dreiecke und Physik-Körper unter der harten Grenze aus Abschnitt 9.

Level 4 zusätzlich: Tropfwasser löscht, Wandfackel zündet, Schacht tötet nicht, Seitenriss tötet, Schlinge betäubt den Skorpion und räumt eine Spinne, der Dorfbewohner sagt seine Zeile nur einmal.

Level 5 zusätzlich: beide Stellen sind vor der Wahl lesbar. Nach der Rettung ist der Durchbruch zu, der Querschlag offen, das Juwel des Kapitäns ist da, ein Neuladen nach dem Tod behält die Wahl. Nach der Abkürzung ist der Kapitän noch unter den Balken, der Querschlag zu, die kalte Notiz da. Eine zweite Sprengung gibt es nicht.

Level 6 zusätzlich: ohne Pickel kein Aufstieg. Wind drückt gegen Fels, Ducken mindert ihn. Die Brücke hält ein Lauf über 8 m und bricht, wenn man stehen bleibt. Darunter verliert man ein Leben und kommt per Rampe zurück. Die Aussicht zeigt die Tore. Figuren entsprechen den Flags. Das Portal ruft Level 7 auf und fällt sauber auf den Hinweis zurück, solange die Szene fehlt.

## 12. Offene Fragen

Jede Frage hat einen Default. Der Bau folgt dem Default, bis Paul ihn ändert.

**Frage 1. Wer ist der Rivale?**
Die Roadmap lässt offen, ob der Mann am Schleusenhebel der Rivale ist. Level 3 hat das entschieden: dort steht eine Dorfwache.
**Default:** Der Rivale in Level 5 und 6 ist der Kapitän aus dem Prolog (`assets/prolog/captain.glb`), ungeriggt, liegend und später per Tween. Kein neues Charaktermodell.

**Frage 2. `decisions`-Dictionary oder Flags?**
Die Roadmap skizziert ein Dictionary und einen Vertrauens-Zähler für die drei Enden in Level 9. Level 2 speichert die eine Entscheidung als Flag `villager_freed`.
**Default:** Level 5 speichert `rival_rescued` und `rival_abandoned` als Flags. Das Dictionary kommt mit Level 7, wenn die dritte Entscheidung und die Enden wirklich verzweigen. Vertrauens-Punkte gibt es in Akt 2 nicht. Zwei Flags reichen für die Figuren auf dem Pass.

**Frage 3. Als Tier spielen?**
Der Ideen-Parkplatz nennt einen Skorpion in Level 4 oder einen Pinguin in Level 6.
**Default:** Weder noch. Der Skorpion ist ein Gegner. Ein zweiter Character-Controller, eine zweite Kamera und ein zweites Move-Set bleiben draußen. Der Pinguin kommt in Akt 2 nicht vor.

**Frage 4. Geheimwege in älteren Leveln?**
Die Roadmap will, dass spätere Items Wege in früheren Leveln öffnen, zum Beispiel eine Eiswand in Level 4 oder einen Felsen in Level 2. Das Buch hat keine Level-Auswahl, die ein geschafftes Level mit dem Inventar neu lädt. Ein solcher Riss wäre jetzt nicht erreichbar.
**Default:** Juwelen liegen im jeweiligen Level. Ein `item_gate` für den Rückweg wird nicht gebaut. Wenn das Buch später Level neu betreten kann, ist `ice_wall.gd` mit `required_item` die Stelle, an die eine Eiswand in Level 4 andockt.

**Frage 5. Brennt die Fackel herunter?**
Die Roadmap sagt „begrenztes Lichtfeld“.
**Default:** Die Reichweite ist das Limit (7 m). Kein Brennstoff. Eine Nass-Zone in Level 4 löscht sie einmal, die Wandfackel zündet sie wieder. In Level 6 gibt es keine Fackel.

**Frage 6. Freies Klettern oder Tween?**
Ein Kletter-Controller mit Physik an der Wand wäre ein zweites Move-Set und müsste die Kapsel, die Kamera und den Abbruch kennen.
**Default:** `ice_wall.gd` zieht den Spieler an Griffen hoch. Die Griffe liegen 1,1 m auseinander, falls das später echte Sprünge werden. Abbrechbar ist die Wand nicht. Der Boden darunter ist sicher.

**Frage 7. Wie hart ist die Dynamit-Wahl?**
Die Abkürzung könnte trotzdem ein Juwel irgendwo haben, oder der lange Weg könnte auch ohne Rettung offen sein.
**Default:** Eine Ladung, zwei sich ausschließende Stellen. Rettung öffnet den langen Weg mit Brunnen und drei Juwelen und schließt die Abkürzung. Die Abkürzung ist kurz, ohne Brunnen und ohne Juwel, mit der kalten Notiz. Beide Wege erreichen das Portal.

**Frage 8. Kommt der Dorfbewohner mit unter die Erde?**
**Default:** Nur der eine Satz am Höhleneingang. In der Mine ist er nicht. Auf dem Pass steht er nur mit `villager_freed`, weil er den Berg über Tage kennt.
