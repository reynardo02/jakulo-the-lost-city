# AGENTS.md - Arbeitsregeln fuer KI-Agenten

Gilt fuer: Cloud-Bot (Grok Bot), Claude Code, Cursor/Grok Build und alle weiteren Agenten in diesem Repo.
Projekt: **Jakulo The Lost City** (Godot 4.7, Forward Plus). Besitzer: Paul Meyer. Sprache: Deutsch (Kommentare/Commits duerfen deutsch sein).
Hinweis zur Nutzung: Claude Code liest AGENTS.md direkt, solange KEINE CLAUDE.md existiert (ab v2.1.277); gibt es eine CLAUDE.md, dort `@AGENTS.md` importieren.
Andere Agenten (z. B. Cursor) unterstuetzen AGENTS.md meist ebenfalls - fuer jede Version nicht geprueft.

## Projektstruktur (Stand 12.12.2026)
- `assets/<kategorie>/`: fertige Assets, die Szenen oder Skripte wirklich benutzen. Kategorien: animals, character, deco, elements, level3, music, nature, obstacle, plants, Plattform, prolog, props, ruins, terrain, traps, village. Neue Props: `assets/props/<name>.glb` (oder die passende Kategorie, nicht eine Sammel-Rohablage). Godot legt die Texturen eines GLB als Geschwisterdateien ab (`name_0.jpg`, `name_Image_0.jpg` und so weiter). Die importierte Szene haengt davon ab, auch wenn kein `.tscn` den Pfad nennt. Diese Dateien bleiben im Repo; fehlen sie, laedt das GLB nicht und der AnimationPlayer ist null.
- `scenes/` (.tscn; Unterordner animals, dressing, ruins, traps, village), `scripts/` (.gd), `tools/` (meshy, blender, import, cutscenes, level3, Animations- und Level-Helfer), `docs/` (roadmap.md, level-polish.md, meshy-assets.md).
- Wurzel: `project.godot`, `node_3d.tscn`, `icon.svg`, `default_bus_layout.tres`, `screenshots/`.
- Addons, die das Projekt einschaltet (`project.godot`, `editor_plugins`): `addons/terrain_3d`, `addons/GDQuest_GDScript_formatter`. Beide sind versioniert. `addons/terminal` und `addons/godot_ai` sind entfernt. `demo/` (Terrain3D-Beispiel) ist entfernt und steht in `.gitignore`, damit es nicht wieder eingecheckt wird.
- `blender/`: Quelldateien (`.blend`, plus kleine `.obj`/`.py`/`.glb`) fuer Boden- und Fallenkacheln. Bleibt im Repo, grosse Binaerdateien ueber Git LFS. Nicht loeschen.
- Kein `assets/meshy_output/` und kein `_backup/` als Dauerbestand. Meshy-Rohdaten (Vorschau, task-JSON, raw GLB, `history.json`) werden vor dem Merge geloescht. Prompt, task_id, Modell und Credits stehen in `docs/meshy-assets.md`.
- `.import`-Dateien werden mit committet; `.godot/` nie. `.gitignore`: `.godot/`, `/android/`, `/demo/`. `/addons/` und `/blender/` sind nicht ignoriert, sonst verschwinden neue Dateien in den genutzten Addons. Zeilenenden: LF (`.gitattributes`: `* text=auto eol=lf`).

## Git LFS
Modelle, Texturen, Audio und Blender-Dateien (`.glb`, `.gltf`, `.bin`, `.blend`, `.fbx`, `.png`, `.jpg`, `.jpeg`, `.webp`, `.tga`, `.tif`, `.exr`, `.hdr`, `.wav`, `.ogg`, `.mp3`) liegen in Git LFS. Ohne LFS holt ein Pull nur die Pointer-Textdatei und Godot zeigt kaputte Assets.

Auf einem neuen Rechner, auch Pauls Windows-PC, einmalig vor dem Pull:

```
git lfs install
git pull
```

Danach das Projekt in Godot 4.7 neu oeffnen (Import laeuft nach). Git for Windows bringt Git LFS mit; `git lfs install` einmal pro Benutzer reicht.

## Harte Regeln
1. Nie direkt auf `main` pushen. Branches: `asset/<name>`, `feat/<thema>`, `fix/<thema>`. Immer per Pull Request; Paul mergt.
2. Keine Geheimnisse committen (keine Keys/Secrets, `.env`, absolute Nutzerpfade). Pfade ueber Umgebungsvariablen (GODOT_PATH).
3. Blender-MCP fuehrt beliebigen Python-Code aus: vorher Szene speichern; nur lokal (127.0.0.1:9876); nie per Tunnel freigeben.
4. Meshy kostet Credits (Preview ~20, Refine ~10, image-to-3D 30, Remesh 5). Vor Refine/Retexture/Rigging die Vorschau zeigen und Freigabe abwarten. Guthaben nach jedem Lauf nennen.
5. Dateien > 25 MB nicht ungefragt committen; erst Decimate/Texturen verkleinern (vorhandene GLBs sind teils 8-12 MB). Grosse Binaerdateien, die bleiben, gehoeren in Git LFS (siehe oben), nicht als normale Git-Blobs.
6. Bestehende Szenen (`scenes/*.tscn`, `node_3d.tscn`) nur gezielt aendern; vorher Diff pruefen. Keinen `_backup/`-Ordner wieder anlegen.
7. Nach Godot-Aenderungen: Projekt starten (Godot-MCP run_project) und get_debug_output auf Fehler pruefen.

## Hand-off Cloud-Bot <-> lokaler Agent (GitHub als gemeinsamer Ort)
Labels: `bot-task` (Auftrag fuer den Bot), `local-todo` (Auftrag fuer Claude Code/Cursor am PC), `needs-paul` (Entscheidung noetig), `done-by-bot`.

**Bot (Cloud):** Meshy generieren -> GLB herunterladen -> Branch `asset/<name>`. Der rohe GLB darf auf diesem Branch liegen (Zwischenordner `assets/meshy_output/<ordner>/` ist nur Scratch waehrend der Aufgabe). Im PR und in `docs/meshy-assets.md` Prompt, task_id, Modell und Credits eintragen. PR "Asset: <name>" mit Checkliste `local-todo`. Issue-Kommentar mit PR-Link und Restcredits. Keine .import-Dateien, keine Szenen. Die Rohablage ist nicht der Dauerort.
**Lokal (Claude Code/Cursor):** `gh issue list --label local-todo --state open` -> `git fetch origin; git switch asset/<name>` -> Blender-Cleanup (Skalierung, Origin unten, Decimate, GLB-Export nach `assets/<kategorie>/<name>.glb`) -> Godot importieren, `scenes/<name>.tscn` bauen/einbinden -> `.import` + Szene committen. Vor dem Merge die Meshy-Rohdaten loeschen (Vorschau, task-JSON, raw GLB, `assets/meshy_output/`). Der bereinigte GLB bleibt in `assets/<kategorie>/`. In denselben PR pushen -> Kommentar "erledigt" + Screenshot/Debug-Ausgabe.
**Konflikte:** Wer zuerst am Branch arbeitet, schreibt einen Kommentar "in Arbeit"; keine Force-Pushes auf fremde Branches.

## PR-Checkliste (Vorlage)
- [ ] Roh-GLB liegt nur auf dem Asset-Branch (Zwischenstand), nicht als Dauerbestand
- [ ] Blender: Skalierung (Hoehe in m), Origin Boden-Mitte, Decimate, Export GLB nach `assets/<kategorie>/`
- [ ] Godot: Import-Einstellungen geprueft, Kollision, Szene angelegt
- [ ] Spiel startet ohne neue Fehler (Debug-Ausgabe)
- [ ] .import-Dateien committet, Dateigroesse ok
- [ ] Vor dem Merge: Meshy-Rohdaten geloescht; Prompt, task_id, Modell und Credits in `docs/meshy-assets.md`
