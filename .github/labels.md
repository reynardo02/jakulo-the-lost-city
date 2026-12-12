# Labels fuer den Agenten-Hand-off

Diese vier Labels steuern die Uebergabe zwischen Cloud-Bot und lokalem Agenten (siehe AGENTS.md).

| Label | Farbe | Beschreibung |
| --- | --- | --- |
| `bot-task` | `#1D76DB` | Auftrag fuer den Cloud-Bot |
| `local-todo` | `#FBCA04` | Auftrag fuer Claude Code/Cursor am PC |
| `needs-paul` | `#D93F0B` | Entscheidung von Paul noetig |
| `done-by-bot` | `#0E8A16` | Bot-Teil erledigt |

Anlegen im Repo-Root mit GitHub CLI (`winget install GitHub.cli`, danach `gh auth login`):

```powershell
gh label create bot-task    --color 1D76DB --description "Auftrag fuer den Cloud-Bot"
gh label create local-todo  --color FBCA04 --description "Auftrag fuer Claude Code/Cursor am PC"
gh label create needs-paul  --color D93F0B --description "Entscheidung von Paul noetig"
gh label create done-by-bot --color 0E8A16 --description "Bot-Teil erledigt"
```

`gh label create` lehnt ein Label ab, das schon existiert.
