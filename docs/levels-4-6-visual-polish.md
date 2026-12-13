# Level 4–6: Visueller Feinschliff

Stand: nach dem Bau von Akt 2 (PR #8) und dem Licht von Level 4 (Issue #9, PR #13). Die drei Level waren Kästen mit einer Farbe pro Fläche. Dieser Text sagt, was die Höhle, die Mine und den Pass glaubwürdiger macht, was in diesem PR schon liegt, und was besser im Editor oder in Blender bleibt.

Aufwand ist die Größe der Änderung, nicht ein Kalender: **klein** ist eine Szene oder ein Material, **mittel** ein durchgehender Durchgang durch ein Level, **groß** neue Modelle oder ein eigenes System.

`tools/act2/build_act2.gd` schreibt Level 4 bis 6 nicht mehr neu. Licht und der eine Instanz-Knoten `FelsDressing` gingen sonst verloren. Neubau nur mit `ACT2_REBUILD_LEVELS=1`, und der setzt das Licht von Level 4 auf den Generatorstand zurück. Die Fels-Schalen kommen aus `tools/act2/build_cave_shells.gd` und liegen in eigenen Szenen. Ein Lauf davon ändert die Level-Dateien nicht.

## Was dieser PR schon macht

Die begehbare Kollision der Kästen bleibt. `scripts/cave_dressing.gd` blendet nur die flachen Meshes aus. Darüber liegt eine Schale aus `SurfaceTool`: Boden, Wände und Decke mit Simplex-Rauschen, Kanten leicht gewellt, Decke hängt herunter, bleibt aber über 2,4 m frei. Vertexfarbe mischt Moos (R), Nässe (G), Mineral (B) und in der Mine Holz (A). Ein Shader (`assets/cave/cave_rock.gdshader`) legt die Texturen triplanar in Weltkoordinaten, damit Nachbarstücke keine Naht haben.

Der Übungsschacht bei z = −32 ist von `LehreVorne` kollisionsseitig geschlossen (Strahl von oben trifft den Boden bei y = 0). Die Schale lässt ihn zu, sonst stünde man auf einem unsichtbaren Boden über einem Loch. Der Pflichtschacht bei z = −84 ist offen und bleibt ein Loch im Fels.

Pfützen sind dünne, glatte Ebenen ohne Kollision (untere Sohle, Tropfstelle, Quelle). Wenige Tropfen-Partikel hängen an denselben Stellen. Sie ersetzen kein Ambiente-Audio.

Physik-Körper nach dem Einbau, Grenze bleibt 350: Level 4 **80** (vorher 61), Level 5 **46** (41), Level 6 **52** (48). Die Schalen haben keine eigenen Körper. Die Meshy-Stücke, die der Spieler berühren kann, haben je eine Box. Schutt hat keine Kollision und liegt am Rand, damit der Weg frei bleibt. Sichtweite an den Schalen 40–90 m, an den Props 26–38 m. `generate_lods` legt an diesen ArrayMeshes keine Extra-Stufen ab, das Ausblenden macht die Sichtweite. Die Schalen zusammen sind etwa 54.000 Dreiecke und 1,4 MB.

Level 6: Schnee-Böden und Eiswände sind unangetastet (Issue #11). Neu sind nur die Felswände neben dem Weg und die drei Felsboxen `Windfels1`, `Windfels2`, `Nische`.

## Texturen

Alle CC0, 1K-JPEG, triplanar. Normalen sind als Normalmap importiert.

| Datei | Quelle | Autor |
| --- | --- | --- |
| `assets/cave/textures/rock_face_*` | Poly Haven, [Rock Face](https://polyhaven.com/a/rock_face) | Greg Zaal (Foto), Dario Barresi (Aufbereitung) |
| `assets/cave/textures/rocky_terrain_*` | Poly Haven, [Rocky Terrain](https://polyhaven.com/a/rocky_terrain) | Amal Kumar |
| `assets/cave/textures/wood_planks_*` | Poly Haven, [Wood Planks](https://polyhaven.com/a/wood_planks) | Amal Kumar |

Felswände nehmen Rock Face, der Boden Rocky Terrain, die Einfahrt der Mine zusätzlich die Holzbretter über die Vertexfarbe. Lizenz: CC0. Keine Namensnennung nötig, die Namen stehen der Vollständigkeit halber hier.

## Meshy-Stücke

Vier Modelle, Geometrie und Textur **meshy-7**, Refine-Task, Auflösung standard. Texturen im GLB auf 1024 verkleinert (JPEG-Farbe, PNG für Normal und Metallic-Roughness), `doubleSided` aus. Godot hat die Karten daneben extrahiert. Credits stehen im Task-Objekt nicht.

| Stück | Datei | Task | Maß im Spiel | Kollision |
| --- | --- | --- | --- | --- |
| Höhlenwand, flache Rückseite | `assets/props/cave_wall_rock.glb` (3,0 MB) | `01a26f0d-828b-7502-8e0a-9f7eef95d6bf` | ×2,1, etwa 4,0 × 3,6 × 1,6 m, Boden auf y = 0 | Box nur auf den vorderen 0,42 m, die in den Gang ragen |
| Drei nasse Brocken | `assets/props/cave_boulders.glb` (2,4 MB) | `01a26f0d-8216-7505-b6c5-5bea673f0718` | ×1,3, etwa 2,5 m | eine Box, etwas kleiner als das Mesh |
| Stalagmiten | `assets/props/stalagmites.glb` (2,7 MB) | `01a26f0d-8240-705d-9120-bdd3a7309f76` | ×1,05, etwa 2,0 m hoch | eine Box auf dem Fuß |
| Bodenschutt, sehr flach | `assets/props/cave_floor_rubble.glb` (2,7 MB) | `01a26f0d-82af-77be-aa10-4531d8afbe58` | ×1,6, etwa 3,0 × 0,24 × 3,0 m | keine, nur Deko |

Wrapper: `scenes/props/cave_wall_rock.tscn`, `cave_boulders.tscn`, `stalagmites.tscn`, `cave_floor_rubble.tscn`. Tausch eines GLB braucht keinen Szenenwechsel, solange der Pfad gleich bleibt (`scripts/prop_mesh.gd`). Wiederholungen eines Schuttfeldes sind ein MultiMesh (`extra_offsets`). Wände, Brocken und Stalagmiten sind eigene Instanzen, weil Drehung und Kollision verschieden sind. Das Mesh selbst teilen sie sich.

Prompt, gekürzt: verwitterte Kalkwand mit Schichten, Moos und ockerfarbenen Adern, flache Rückseite; drei runde nasse Brocken; Stalagmiten auf kleiner Basis; flaches Bodenstück mit Platten, Kieseln und einer Pfütze.

## Prioritäten, die noch offen sind

1. **Licht, Nebel, Glow in Level 4 feiner abstimmen.** Mittel, lokal im Editor. Issue #9 ist gemergt. Dieser PR lässt `Welt` und `Sonne` in `scenes/level_4.tscn` unangetastet. Die neue Schale ist dunkler und unruhiger als die Kästen, die Fackel (7 m, ohne Schatten) sollte danach noch einmal im Spiel angeschaut werden: Mund, Dunkelgang, untere Sohle, Grafikstufe Niedrig darf nicht zuschlagen.

2. **Holzrahmen und Lampen in Level 5.** Mittel, lokal, das ist Issue #10. Hier ist die Einfahrt nur über die Holztextur als Stollen lesbar, nicht über Balken. Keine neuen Lampen, damit der Issue-Zweig nicht dieselben Knoten anfasst.

3. **Schnee, Eis und die Stadtsilhouette in Level 6.** Mittel, lokal, Issue #11. Die Schneeböden sind die alten Kästen und warten auf das Schneematerial. Die neuen Felswände daneben bleiben Fels, kein Schnee. `StadtFerne` ist nicht angefasst.

4. **Nasses Gestein als echtes Material, nicht nur Vertexfarbe.** Klein bis mittel, Code oder Editor. Die untere Sohle und die Rinne sind dunkel und glatt über die Vertexfarbe. Eine zweite, wirklich nasse Textur (oder eine Detail-Maske) sähe aus der Nähe besser aus. Die Pfützen nutzen Clearcoat; auf Grafikstufe Niedrig fällt das weg.

5. **Decals.** Mittel, lokal. Risse, Kalksinter, Glyphen im Stollenmund, nasse Tropfbahnen an der Wand. Godot-Decals, wenige, an den Stellen, die die Fackel zeigt. Die Schale hat dafür keine UV-Inseln, Decals in Weltprojektion passen dazu.

6. **Set-Dressing aus dem vorhandenen Fundus.** Klein, lokal. `cliff.glb`, `rock_moss.glb`, Wurzeln, Pilze, Ruinenstücke im Stollenmund stehen im Plan und sind hier nicht neu verteilt. Die Meshy-Stücke decken die Höhle ab, der Tempelraum am Ende bleibt karg.

7. **Partikel.** Klein, teils hier, der Rest lokal. Tropfen sind wenige Kugeln. Besser: kurze Strecken, ein Auftreffen, Staub in der Mine, Dampf am Brunnen, in Level 6 der Wind, der schon schiebt, auch als Schneegestöber. Das Gestöber gehört zu Issue #11.

8. **Klang.** Mittel, lokal. Tropfen, ein ferner Hall in der Quelle, Holzknarren in der Mine, Wind auf dem Pass. Die Foley-Erzeugung (`tools/generate_foley.py`) kann die kurzen Clips bauen. Die Schritte lesen `footstep_surface` weiter von den alten Körpern (Stein, Wasser, Holz).

9. **Silhouette der Decke.** Klein, Code, wenn die Schale zu gleichmäßig wirkt. `build_cave_shells.gd` kann die Amplitude pro Abschnitt setzen (`amp` im Spec). Stalaktiten hängen schon als vorhandenes Prop an einer Stelle in der Quelle. Weitere Bündel nur so tief, dass über dem Kopf 2,4 m bleiben.

10. **Blender-Fels statt Rauschen**, wo eine Kante noch wie ein Schnitt aussieht (Mund zur Lehre, Schachtlippe). Groß, lokal in Blender, danach dasselbe GLB-Muster wie die Meshy-Stücke. Die prozedurale Schale ist der Stand, kein Endmodell für Nahaufnahmen.

11. **Performance im Spiel, nicht nur in der Zählung.** Klein, lokal. 54.000 Dreiecke und unter 80 Körper sind im Budget. Trotzdem einmal mit Grafikstufe Niedrig durch den Dunkelgang und die Quelle laufen: die triplanare Abfrage tastet mehrere Texturen ab. Wenn die Quelle ruckelt, `normal_strength` senken oder die Normalen-Abfrage auf die dominante Achse begrenzen. Die Sichtweite steht an den `MeshInstance3D`. Echte LOD-Stufen müsste ein Import oder Blender nachziehen, der Generator schreibt sie hier nicht in die Meshes.

## Nicht anfassen, wenn man nachzieht

Gameplay-Knoten, Checkpoints, Portale, Gegner, Schächte, Hebel, Eiswände, Wind und die Sprengstellen bleiben an ihrem Ort. Die Kollision der Kästen ist der Weg. Wer `build_act2.gd` ohne `ACT2_REBUILD_LEVELS=1` laufen lässt, lässt die Level in Ruhe. Wer die Schale neu baut, nimmt `build_cave_shells.gd`. Die Level-Szene bekommt davon nichts außer dem schon eingesetzten `FelsDressing`.
