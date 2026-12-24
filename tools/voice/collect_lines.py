"""Sammelt alle Dialogzeilen des Spiels in tools/voice/lines.json (Schlüssel, Figur, Sprechtext).

Aufruf aus dem Projektordner: python3 tools/voice/collect_lines.py
Zeilen aus _say()/say() und "James: …"-Meldungen findet das Skript selbst. Was erst zur Laufzeit
zusammengesetzt wird, steht unten in EXTRA. Der Schlüssel muss zu VoiceOver.key_of() passen.
"""
import collections
import json
import re
import subprocess

STR = r'"((?:[^"\\]|\\.)*)"'
WHO = {
    "James": "james", "Leo": "leo", "Baro": "baro", "Prinzessin": "prinzessin",
    "Die Prinzessin": "prinzessin", "Kapitän": "kapitaen", "Der Häuptling": "haeuptling",
    "Amaru": "amaru", "Decisions.VILLAGER_NAME": "amaru", "Jori": "jori", "Mara": "mara",
    "Der Spielleiter": "spielleiter", "Wächter": "priester", "Wache": "priester",
}
NAMES = "|".join(sorted(WHO, key=len, reverse=True))
# Im Spiel nie als gesprochene Zeile zu hören
SKIP = {"…", "Danke, Fremder! Das werde ich dir nicht vergessen."}

# Stimmlage: Beginn der Zeile -> Spielvorlage (refs/spiel/<name>.wav), sonst <figur>.wav
MOOD = {
    "Leo, ich flehe dich an.": "james_flehend", "Leo! Meine Beine!": "james_flehend",
    "Leo! Du kannst mich nicht hier liegen lassen!": "james_flehend",
    "Jetzt, da der Steinjaguar": "james_bitter", "Weil ich klüger": "james_bitter", "Ohne deine Pfeile": "leo",
    "Freunde? Du warst immer": "james_bitter", "Ich habe die Karten gelesen": "james_bitter",
    "Du hast immer alles bekommen": "james_bitter", "Du hättest auf mich hören": "james_bitter",
    "Du hast mir nie getraut": "james_bitter", "Du hast mir vertraut": "james_bitter",
    "Das ist ein Fehler": "james_bitter", "Das wirst du": "james_bitter", "Jetzt reicht": "james_bitter",
    "Hör auf, mir": "james_bitter", "Ich hoffe, du verrottest": "james_bitter",
    "Aber das Auge teile": "james_bitter", "Diesmal nicht.": "james_bitter",
    "Du hast mich schreien": "james_bitter", "Leo?! Bleib endlich": "james_bitter", "Leo? Leo!": "james_bitter",
    "Meine Beine! Du": "james_bitter", "Bleib weg von mir": "james_bitter", "Lass mich in Ruhe": "james_bitter",
    "Fall endlich": "james_bitter", "Keinen Schritt": "james_bitter", "Schon wieder du": "james_bitter",
    "Dann eben": "james_bitter", "Ich habe das Schiff": "james_bitter", "Und der Kapitän hat": "james_bitter",
    "Du bist losgelaufen": "james_bitter", "Das mit dem Gedächtnis": "james_bitter",
    "Jetzt gehört es mir": "james_bitter", "Ich komme hier raus": "james_bitter",
    "Bleib, wo du bist": "james_bitter", "Das Auge gehört mir": "james_bitter",
    "Danke, Leo. Wie immer": "james_bitter",
    "Leo... ich war": "james_leise", "Leo … ich war": "james_leise", "Du... du hast mich": "james_leise",
    "Du … du hast mich rausgezogen": "james_leise", "Du hast mich rausgezogen": "james_leise",
    "Du bist zurückgekommen": "james_leise", "Und du hättest mich": "james_leise", "Und hier. Dein Geld": "james_leise",
    "Meine Karte.": "james_leise", "Du kommst mit mir": "leo_leise", "Halt still": "leo_leise",
    "Hier gehörst du hin": "leo_leise", "Schlaf weiter": "leo_leise", "Es ist offen": "leo_leise",
    "Die verlorene Stadt. Sie": "leo_leise", "James, dein Geheimnis": "leo_leise", "Bleib wach": "leo_leise",
    "Du hast mich auch liegen": "leo_leise", "Mein Kopf": "leo_leise", "Wo … bin": "leo_leise",
    "Amarus Volk soll": "leo_leise", "Das goldene Auge. Und": "leo_leise",
}
# Figuren, deren Zeilen in EXTRA alle dieselbe Stimmlage haben (Leos Epilog)
EXTRA_MOOD = {"leo": "leo_leise"}

# Zeilen, die nicht als say("Figur", "Text") im Code stehen: Figur -> Texte (Sprechtext nach "=>")
EXTRA = {
    "leo": [
        "Ohne deine Pfeile wäre ich jetzt tot. Danke, James.", "Wieso hast du mich wieder verraten?",
        "Tief unten im Tal liegt sie. Das ist Jakulo, die verlorene Stadt.",
        "Unter den Steinen der Pyramide liegt ein Bogen. Die roten Federn sind grau vom Staub.",
        "James war mein ältester Freund. Am Ende war er es wieder.",
        "James war einmal mein Freund. Ich hätte zu ihm gehen sollen.",
        "Das goldene Auge liegt neben mir im Schnee. Hinter mir ist es still geworden.",
        "Erst fror der Kanal. Dann die Gärten. Am Abend war Jakulo nur noch ein weißer Fleck im Tal.",
        "Ich bin reich, reicher als jeder König. Und jede Nacht träume ich vom Eis.",
        "Meine Hände sind leer. Meine Taschen auch.",
        "Aber unten im Tal liegt Jakulo in der Morgensonne, warm und grün. Niemand wird je erfahren, wo es steht.",
        "Manche Schätze findet man, um sie liegen zu lassen.",
        "Im Dorf von Amarus Volk wartete eine alte Fassung aus Stein. Das Auge passte, als wäre es nie fort gewesen.",
        "Von dort wärmt es das ganze Tal. Und eines Morgens stieg wieder Rauch über Jakulo auf.",
        "Boote auf dem Kanal, Kinder auf den Treppen. Eine Stadt ist kein Schatz. Sie ist ein Zuhause.",
        "Baro hat das Wasser aus dem Schrein getrunken. Er geht wieder auf zwei Beinen.",
        "Er stolpert noch genauso oft.",
        "Amaru fragt mich, warum der Winter so früh kommt. Ich sage nichts.",
        "Amaru weiß als Einziger, was ich getan habe. „Unser Feuer ist immer auch deins, Leo Hunter.“",
        "Amaru steht vor seinem neuen alten Haus. „Willkommen daheim, Leo Hunter.“",
    ],
    "james": [
        "Du hast immer alles bekommen!", "Das Auge gehört mir!", "Bleib weg von mir!", "Fall endlich um, Leo!",
        "Leo! Du kannst mich nicht hier liegen lassen!", "Ich komme hier raus, Leo. Und dann komme ich zu dir!",
        "Meine Beine! Du elender Feigling!",
        "Leo, ich flehe dich an. Rette mich. Bitte!=>Leo... ich flehe dich an! Rette mich! Bitte!",
        "Leo! Wir haben es geschafft! Der Steinjaguar ist besiegt!",
        "Glückwunsch, mein Freund! Das hätte kein anderer geschafft als du!",
        "Jetzt, da der Steinjaguar tot ist, gehört das Auge mir.",
        "Weil ich klüger als du bin, weil ich stärker als du bin und weil ich es verdient habe, endlich meinen Ruhm zu erlangen, der mir zusteht.",
        "Schwimm schön, Leo! Ich nehme den trockenen Weg.", "Schon wieder du? Verschwinde aus meiner Stadt!",
        "Hier unten riecht es nach dir, Leo. Nach Verlierer.", "Lass mich in Ruhe! Ich war zuerst hier!",
        "Schöne Aussicht von hier oben. Schade, dass du unten stehst.", "Hör auf, mir zu folgen, Leo!",
    ],
    "amaru": [
        "Fremder! Hier oben – nimm die Liane!",
        "Die Truhe war dir also wichtiger. Geh nur, Fremder.", "Ich komme hier auch ohne dich heraus.",
        "Du hast mich im Dorf befreit – und ich halte mein Wort.",
        "Du … du hast mich im Käfig sitzen lassen. Ich kam auch allein heraus.",
        "Das Wasser hat zwischen den Wurzeln einen alten Gang freigespült.",
        "Trotzdem: Zwischen den Wurzeln liegt jetzt ein Gang frei.",
        "Er führt tief unter den Dschungel. Dort beginnt der Weg zur Stadt. Viel Glück!",
        "Geh schon. Was dich da unten erwartet, ist nicht mehr meine Sache.",
        "Wir sehen uns wieder, Fremder. Darauf kannst du dich verlassen.",
        "Aber glaub nicht, dass du mich los bist. Wir sehen uns wieder.",
        "Hörst du das? Hinter den Wurzeln antwortet etwas aus der Tiefe.",
        "Die Stufen führen in die Dunkelheit. Warte unten auf mein Licht!",
        "Da bist du ja. Ich habe doch gesagt, wir sehen uns wieder.",
        "Schau nicht so. Ich habe doch gesagt, wir sehen uns wieder.",
        "Hier, nimm meine Fackel. Sie geht nicht aus.",
        "Ich warte hier, unter der Erde kenne ich mich nicht aus.",
    ],
    "baro": ["Erst der Hebel! Sonst ertrinken wir beide in diesem Käfig!"],
    "prinzessin": [
        "Der Schild hat meiner Mutter gehört. Pass gut auf dich auf, Fremder.",
        "Du hast Amaru aus dem Käfig geholt? Danke, Fremder. Hier, 3 Münzen für unterwegs.=>Du hast Amaru aus dem Käfig geholt? Danke, Fremder. Hier, drei Münzen für unterwegs.",
        "Man erzählt, du hättest einen von uns im Käfig gelassen … Hilf mir trotzdem.",
        "Noch 5 blaue Falter. Und nicht rennen, sonst fliegen sie weg!=>Noch fünf blaue Falter. Und nicht rennen, sonst fliegen sie weg!",
        "Noch 4 blaue Falter. Und nicht rennen, sonst fliegen sie weg!=>Noch vier blaue Falter. Und nicht rennen, sonst fliegen sie weg!",
        "Noch 3 blaue Falter. Und nicht rennen, sonst fliegen sie weg!=>Noch drei blaue Falter. Und nicht rennen, sonst fliegen sie weg!",
        "Noch 2 blaue Falter. Und nicht rennen, sonst fliegen sie weg!=>Noch zwei blaue Falter. Und nicht rennen, sonst fliegen sie weg!",
        "Noch 1 blaue Falter. Und nicht rennen, sonst fliegen sie weg!=>Noch ein blauer Falter. Und nicht rennen, sonst fliegt er weg!",
    ],
    "kapitaen": ["Und nimm meine Karte von der Mine. Ich habe eingezeichnet, was ich gefunden habe."],
    "haeuptling": [
        "Du hast meiner Tochter geholfen und unseren Bruder aus dem Käfig geholt. Dann sollst du auch die Wahrheit hören.",
        "Du hast meiner Tochter geholfen. Dass du unseren Bruder im Käfig gelassen hast, vergesse ich nicht. Trotzdem sollst du die Wahrheit hören.",
        "Du hast meiner Tochter geholfen. Dann sollst du auch die Wahrheit hören.",
    ],
    "schamane": [
        "Du kommst über den Pass? Dann brauchst du mehr als Pickel. Ich gebe dir, was ich habe, für Münzen der alten Stadt.",
        "Die Kräuter für meine Tränke wachsen unter den Palmen. Wenn dir Münzen fehlen, versuch dein Glück am Schießstand!",
    ],
    "priester": [
        "Du hast Amaru aus dem Käfig geholt. Dann gehörst du zu uns, fast. Womit kann ich dir helfen?",
        "Noch ein Fremder in der Stadt der Ahnen. Wer zahlt, wird bedient. Wer Gold stiehlt, wird begraben.",
        "Schaltet ihn aus, bevor er den Geheimweg findet! Macht schnell!",
    ],
    # Tastennamen stehen nur im Untertitel (* = beliebiger Text)
    "spielleiter": ["Halte * zum Zielen und lass zum Schießen los. Für den ersten Sieg jeder Runde gibt es fünf Münzen.=>Halten zum Zielen, loslassen zum Schießen. Für den ersten Sieg jeder Runde gibt es fünf Münzen."],
}


def key_of(text):
    """Wie VoiceOver.key_of(): ohne Anführungszeichen, Klammern und Zeilenumbrüche."""
    text = text.replace("\\n", " ").replace("\\\"", "\"")
    text = re.sub(r"\s*\([^)]*\)", "", text)
    text = text.replace("„", "").replace("“", "")
    return re.sub(r"\s+", " ", text).strip()


def slug(text):
    table = str.maketrans({"ä": "ae", "ö": "oe", "ü": "ue", "ß": "ss"})
    words = re.sub(r"[^a-z0-9]+", " ", text.lower().translate(table)).split()
    out = ""
    for word in words:
        if len(out) + len(word) > 36:
            break
        out += ("_" if out else "") + word
    return out


def main():
    found = collections.OrderedDict()

    def add(who, text, spoken=None, ref=None):
        key = key_of(text)
        if key and key not in SKIP and key not in found and not key.startswith("%"):
            say = key_of(spoken or text).replace("Mr. ", "Mister ")
            found[key] = {"who": who, "text": key, "spoken": say}
            if ref:
                found[key]["ref"] = ref
            for start, mood in MOOD.items():
                if key.startswith(start):
                    found[key]["ref"] = mood

    for who, texts in EXTRA.items():
        for text in texts:
            shown, _, spoken = text.partition("=>")
            add(who, shown, spoken or None, EXTRA_MOOD.get(who))
    files = subprocess.check_output(["git", "ls-files", "scripts", "scenes"], text=True).split("\n")
    for path in files:
        if not path.endswith((".gd", ".tscn")):
            continue
        source = open(path, encoding="utf8").read()
        hits = []
        for m in re.finditer(r'"args": \[' + STR + ", " + STR, source):
            hits.append((m.start(), m[1], m[2]))
        for m in re.finditer(r'say\(\s*"(' + NAMES + r')",\s*' + STR + r'(?:\s+if [^\n]*? else ' + STR + ")?", source):
            hits.append((m.start(), m[1], m[2]))
            if m[3]:
                hits.append((m.start(), m[1], m[3]))
        for m in re.finditer(r'\[\s*("(?:' + NAMES + r')"|Decisions\.VILLAGER_NAME),\s*' + STR, source):
            hits.append((m.start(), m[1].strip('"'), m[2]))
        for m in re.finditer(r'"(' + NAMES + r')(?: \([^)]*\))?: ((?:[^"\\]|\\.)*)"', source):
            hits.append((m.start(), m[1], m[2]))
        for _, name, text in sorted(hits):
            if name in WHO and text and "%" not in key_of(text):
                add(WHO[name], text)
    used, lines = set(), []
    for entry in found.values():
        base = slug(entry["spoken"]) or "zeile"
        name, n = base, 2
        while (entry["who"], name) in used:
            name, n = "%s_%d" % (base, n), n + 1
        used.add((entry["who"], name))
        lines.append({"id": "%s/%s" % (entry["who"], name), **entry})
    lines.sort(key=lambda l: l["id"])
    json.dump(lines, open("tools/voice/lines.json", "w", encoding="utf8"), ensure_ascii=False, indent=1)
    count = collections.Counter(l["who"] for l in lines)
    print(len(lines), "Zeilen", sum(len(l["spoken"]) for l in lines), "Zeichen", dict(count))


main()
