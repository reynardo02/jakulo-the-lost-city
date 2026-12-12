# AGENTS.md - Arbeitsregeln fuer KI-Agenten

Gilt fuer: Cloud-Bot (Grok Bot), Claude Code, Cursor/Grok Build und alle weiteren Agenten in diesem Repo.
Projekt: **Jakulo The Lost City** (Godot 4.7, Forward Plus). Besitzer: Paul Meyer. Sprache: Deutsch (Kommentare/Commits duerfen deutsch sein).
Hinweis zur Nutzung: Claude Code liest AGENTS.md direkt, solange KEINE CLAUDE.md existiert (ab v2.1.277); gibt es eine CLAUDE.md, dort `@AGENTS.md` importieren.
Andere Agenten (z. B. Cursor) unterstuetzen AGENTS.md meist ebenfalls - fuer jede Version nicht geprueft.

## Projektstruktur (Stand 12.12.2026, aus dem Repo gelesen)
- `assets/<kategorie>/`: fertige Assets. Kategorien: animals, character, deco, elements, enemies, level3, music, nature, obstacle, plants, Plattform, prolog, props, ruins, terrain, traps, village. Neue Props: `assets/props/<name>.glb`.
- `assets/meshy_output/<yyyymmdd_hhmmss>_<name>_<taskid>/`: Meshy-Rohausgaben. Immer `metadata.json` und task-JSON; meist `preview.png`, teils `refined.png`, GLB und Referenzbilder. Daneben `assets/meshy_output/history.json`.
- `scenes/` (.tscn; Unterordner animals, dressing, ruins, traps, village), `scripts/` (.gd), `tools/` (meshy, blender, import, cutscenes, level3, Animations- und Level-Helfer), `docs/` (roadmap.md, level-polish.md).
- Wurzel: `project.godot`, `node_3d.tscn`, `icon.svg`, `default_bus_layout.tres`. `_backup/` ist versioniert (Sicherungen, nicht anfassen). Ebenfalls versioniert: `addons/`, `blender/`, `demo/`, `screenshots/`.
- `.import`-Dateien werden mit committet; `.godot/` nie. `.gitignore` enthaelt `.godot/`, `/android/`, `/addons/`, `/demo/`, `/blender/`; `addons/`, `demo/` und `blender/` sind bereits im Index. Zeilenenden: LF (`.gitattributes`: `* text=auto eol=lf`).

## Harte Regeln
1. Nie direkt auf `main` pushen. Branches: `asset/<name>`, `feat/<thema>`, `fix/<thema>`. Immer per Pull Request; Paul mergt.
2. Keine Geheimnisse committen (keine Keys/Secrets, `.env`, absolute Nutzerpfade). Pfade ueber Umgebungsvariablen (GODOT_PATH).
3. Blender-MCP fuehrt beliebigen Python-Code aus: vorher Szene speichern; nur lokal (127.0.0.1:9876); nie per Tunnel freigeben.
4. Meshy kostet Credits (Preview ~20, Refine ~10, image-to-3D 30, Remesh 5). Vor Refine/Retexture/Rigging die Vorschau zeigen und Freigabe abwarten. Guthaben nach jedem Lauf nennen.
5. Dateien > 25 MB nicht ungefragt committen; erst Decimate/Texturen verkleinern (vorhandene GLBs sind teils 8-12 MB).
6. Bestehende Szenen (`scenes/*.tscn`, `node_3d.tscn`) nur gezielt aendern; vorher Backup/Diff pruefen. Ordner `_backup/` nicht anfassen.
7. Nach Godot-Aenderungen: Projekt starten (Godot-MCP run_project) und get_debug_output auf Fehler pruefen.

## Hand-off Cloud-Bot <-> lokaler Agent (GitHub als gemeinsamer Ort)
Labels: `bot-task` (Auftrag fuer den Bot), `local-todo` (Auftrag fuer Claude Code/Cursor am PC), `needs-paul` (Entscheidung noetig), `done-by-bot`.

**Bot (Cloud):** Meshy generieren -> GLB herunterladen -> Branch `asset/<name>` -> Rohdatei nach `assets/meshy_output/...` + metadata.json (Prompt, task_id, Modell, Credits) -> PR "Asset: <name>" mit Checkliste `local-todo` -> Issue-Kommentar mit PR-Link und Restcredits. Keine .import-Dateien, keine Szenen.
**Lokal (Claude Code/Cursor):** `gh issue list --label local-todo --state open` -> `git fetch origin; git switch asset/<name>` -> Blender-Cleanup (Skalierung, Origin unten, Decimate, GLB-Export nach `assets/props/<name>.glb`) -> Godot importieren, `scenes/<name>.tscn` bauen/einbinden -> `.import` + Szene committen -> in denselben PR pushen -> Kommentar "erledigt" + Screenshot/Debug-Ausgabe.
**Konflikte:** Wer zuerst am Branch arbeitet, schreibt einen Kommentar "in Arbeit"; keine Force-Pushes auf fremde Branches.

## PR-Checkliste (Vorlage)
- [ ] Rohmodell committet (Bot)
- [ ] Blender: Skalierung (Hoehe in m), Origin Boden-Mitte, Decimate, Export GLB
- [ ] Godot: Import-Einstellungen geprueft, Kollision, Szene angelegt
- [ ] Spiel startet ohne neue Fehler (Debug-Ausgabe)
- [ ] .import-Dateien committet, Dateigroesse ok
