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

# Andere Stimmlage derselben Figur: Beginn der Zeile -> Referenz (<name>.wav im Referenzordner)
MOOD = {
    "Leo, ich flehe dich an.": "james_flehend", "Leo! Meine Beine!": "james_flehend",
    "Hilf mir. Bitte!": "james_flehend", "Leo, bitte! Die Säule!": "james_flehend",
    "Lass mich nicht hier liegen!": "james_flehend",
}

# Zeilen, die nicht als say("Figur", "Text") im Code stehen: Figur -> Texte (Sprechtext nach "=>")
EXTRA = {
    "leo": [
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
        "Leo! Meine Beine! Zieh mich hier raus!", "Leo, bitte! Die Säule!", "Lass mich nicht hier liegen!",
        "Leo, ich flehe dich an. Rette mich. Bitte!=>Leo... ich flehe dich an! Rette mich! Bitte!",
        "Du... du hast mich rausgezogen. Ich halte dir den Rücken frei!",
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

    def add(who, text, spoken=None):
        key = key_of(text)
        if key and key not in SKIP and key not in found and not key.startswith("%"):
            say = key_of(spoken or text).replace("Mr. ", "Mister ")
            found[key] = {"who": who, "text": key, "spoken": say}
            for start, mood in MOOD.items():
                if key.startswith(start):
                    found[key]["ref"] = mood

    for who, texts in EXTRA.items():
        for text in texts:
            shown, _, spoken = text.partition("=>")
            add(who, shown, spoken or None)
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
