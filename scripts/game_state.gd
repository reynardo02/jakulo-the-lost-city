extends Node
## Spielstand über alle Level hinweg (Autoload "GameState").
## Hält Leben, Münzen, Punkte, Items, Notizen, freigeschaltete Level und den
## letzten Checkpoint, zeigt das HUD an und übernimmt Tod (Leben abziehen,
## am Checkpoint neu starten), Game Over (Neustart am Anfang des Levels) und Levelwechsel.

signal lives_changed(lives: int)
signal bottle_changed(is_full: bool)
signal torch_changed(is_lit: bool)
## Etwas hat die brennende Fackel gelöscht (Fledermäuse). Kommt nach torch_changed(false).
signal torch_snuffed
signal coins_changed(coins: int)
signal score_changed(score: int)
signal items_changed(items: Dictionary)
signal note_unlocked(id: String)
signal level_unlocked(id: String)
signal checkpoint_changed(id: String)
signal flag_set(id: String)
signal input_device_changed(gamepad: bool)

const MAX_LIVES := 3
const JewelSpots := preload("res://scripts/jewel_spots.gd")
const DRINK_SOUND := preload("res://assets/music/sounds/land_water.wav")
const DENY_SOUND := preload("res://assets/music/sounds/tap.wav")
const FIRST_LEVEL := "res://scenes/level_1.tscn"
const COIN_SCORE := 100
const LEVEL_SCORE := 1000

## Alle Level der Reise zur Lost City, in Spielreihenfolge.
## "scene" bleibt leer, solange es das Level noch nicht gibt.
const LEVELS: Array[Dictionary] = [
	{
		"id": "level_1",
		"name": "Der Dschungelpfad",
		"scene": "res://scenes/level_1.tscn",
		"description": "Baumstämme, Gruben, Lianen und Krokodile – der Weg zur alten Ruine.",
	},
	{
		"id": "level_2",
		"name": "Das Dorf im Dschungel",
		"scene": "res://scenes/level_2.tscn",
		"description": "Ein Dschungelpfad, eine Schlucht voller schlafender Affen, Krokodile und ein Dorf feindlicher Ureinwohner. Hier hilft nur Schleichen.",
	},
	{
		"id": "green_path",
		"name": "Der Grüne Pfad",
		"scene": "res://scenes/green_path.tscn",
		"description": "Ein See voller Trittsteine mit Baro, dem sprechenden Puma, dann ein Blütenpfad, auf dem die Tochter des Häuptlings auf ihre Schmetterlinge wartet.",
	},
	{
		"id": "level_3",
		"name": "Sumpf und der große Baum",
		"scene": "res://scenes/level_3.tscn",
		"description": "Schlafende Affen im Sumpf, dann eine Flut – und ein Baum, der höher ist als alles Wasser.",
	},
	{
		"id": "forgotten_temple",
		"name": "Der vergessene Tempel",
		"scene": "res://scenes/forgotten_temple.tscn",
		"description": "Ein Tempelhof mit einer wachsamen Gorillamutter, schwebende Steine um eine riesige Statue und eine Ebene voller Jaguare.",
	},
	{
		"id": "inside_temple",
		"name": "Inside the Temple",
		"scene": "res://scenes/inside_temple.tscn",
		"description": "Lege die Hebel um und bahne dir einen Weg über die drei Abgründe. Zwischen den Hallen liegt ein verborgener Schatz.",
	},
	{
		"id": "peaceful_village",
		"name": "Das friedliche Dorf",
		"scene": "res://scenes/peaceful_village.tscn",
		"description": "Im Schutz der Palmen wartet die Prinzessin. Ihr Vater kennt den Geheimweg. Am Schießstand kannst du Münzen gewinnen.",
	},
	{
		"id": "sulfur_gorge",
		"name": "Die Schwefelklamm",
		"scene": "res://scenes/sulfur_gorge.tscn",
		"description": "Eine Vulkanschlucht voller Schwefelgas: Geysire, kochende Säure, Steinschlag und heiße Rauchwellen. Die Gasmaske des Häuptlings hilft nur gegen das Gas.",
	},
	{
		"id": "tree_return",
		"name": "Rückkehr zum großen Baum",
		"scene": "res://scenes/level_3_return.tscn",
		"description": "Die Affen sind fort, dafür lauern feindliche Dorfleute mit Pfeil und Bogen, unten im Sumpf und oben im Baum. Schild hoch, und ein Tritt zur rechten Zeit.",
	},
	{
		"id": "level_4",
		"name": "Die Höhlen",
		"scene": "res://scenes/level_4.tscn",
		"description": "Unterirdische Tunnel in völliger Dunkelheit. Eine Fackel wäre hilfreich.",
	},
	{
		"id": "level_5",
		"name": "Die verlassene Mine",
		"scene": "res://scenes/level_5.tscn",
		"description": "Ein verletzter Kapitän, eine Kiste Dynamit und ein Labyrinth aus verschütteten Gängen.",
	},
	{
		"id": "switch_chamber",
		"name": "Die Schaltkammer",
		"scene": "res://scenes/switch_chamber.tscn",
		"description": "Hinter der Mine wartet ein alter Freund. Er erinnert sich an nichts, kennt aber angeblich einen Weg. Folgst du ihm?",
	},
	{
		"id": "cave_factory",
		"name": "Die Höhlenfabrik",
		"scene": "res://scenes/cave_factory.tscn",
		"description": "Eine alte Fabrik tief im Berg: Förderbänder, Stampfer, Treibsand und Ketten über der Glut. James hat drei Werke sabotiert, erst dann öffnet sich das Haupttor.",
	},
	{
		"id": "level_6",
		"name": "Der Bergpass",
		"scene": "res://scenes/level_6.tscn",
		"description": "Eiswände und Gletscher – dahinter der erste Blick auf die Lost City.",
	},
	{
		"id": "level_7",
		"name": "Die Tempelruinen",
		"scene": "res://scenes/level_7.tscn",
		"description": "Vom Schnee hinunter ins grüne Tal von Jakulo. Ein Fallgitter, eine Halle voller Druckplatten und eine Treppe, auf der man besser nicht stehen bleibt.",
	},
	{
		"id": "level_8",
		"name": "Die verlorene Stadt",
		"scene": "res://scenes/level_8.tscn",
		"description": "Jakulo: ein Platz vor der Pyramide und drei Viertel in beliebiger Reihenfolge. In jedem liegt ein Sonnensiegel, und nur alle drei öffnen das Tor.",
	},
	{
		"id": "level_9",
		"name": "Das Herz der Pyramide",
		"scene": "res://scenes/level_9.tscn",
		"description": "Der Steinjaguar, James und die Entscheidung über das goldene Auge.",
	},
]

## Texte der Notizen im Buch. Freigeschaltet werden sie über unlock_note(), sobald der
## Spieler etwas zum ersten Mal trifft: Krokodil und Liane melden sich selbst (Export
## `note_id`), für alles andere gibt es scenes/note_trigger.tscn.
## Neue Notiz = neuer Eintrag hier plus ein Auslöser mit derselben ID.
const NOTES := {
	# Logbuchblätter des Kapitäns (scenes/props/field_letter.tscn), nur in Level 1 bis 5.
	# Der Kapitän ist nach dem Schiffbruch vorausgegangen. Den Namen des Verräters schreibt er
	# nirgends auf: Den erfährt der Spieler erst in der Schaltkammer.
	"log_beach": {
		"title": "Logbuch I · Letzte Wache",
		"text": "Einundvierzigster Tag auf See. Kurs Südwest, die Karte nach El Dorado liegt verschlossen im Kartentisch. Seit wir die Küste aus den Augen verloren haben, ist die Mannschaft unruhig. Unser Passagier, Mr. Hunter, fragt jeden Abend nach der Karte und lacht über die Seeleute, die sich vor dem Dschungel fürchten. Heute Nacht brannte Licht in meiner Kajüte, obwohl ich sie abgeschlossen hatte. Den Schlüssel trage ich jetzt an einer Kette um den Hals.",
	},
	"log_village": {
		"title": "Logbuch II · Das Dorf am Brunnen",
		"text": "Ans Ufer gespült, die Seiten nass, aber lesbar. Von der Mannschaft keine Spur. Die Dorfleute empfingen mich mit Speeren und ließen mich doch laufen. Am Brunnen zeigten mir Kinder eine Muschel, ein Tor ist in die Innenseite geritzt. Alle zeigten zum Gipfel. Wer sich im Dorf bewegt, sollte es geduckt tun. Ihre Wachen sehen nur, was vor ihnen liegt.",
	},
	"log_swamp": {
		"title": "Logbuch III · Im Sumpf",
		"text": "Zwei Tage im Sumpf. Die Krokodile liegen wie Steine im Wasser, und wer auf sie tritt, sollte nicht stehen bleiben. Die Riffe, auf die wir aufgelaufen sind, stehen auf keiner meiner Karten. Ich bin den Kurs im Kopf hundertmal abgefahren. Er war richtig, als ich mich schlafen legte. Jemand hat ihn in der Nacht geändert.",
	},
	"log_cave": {
		"title": "Logbuch IV · Unter dem Baum",
		"text": "Unter dem großen Baum öffnet sich ein Schlund. Derselbe Stein wie in der Ruine, dieselben Augen in den Glyphen. Wo die Decke knirscht, kommen Steine herunter: hinhören, warten, dann rennen. Hinter der Quelle ist der Lehm weich wie Brei. Wer darauf stehen bleibt, versinkt. Ich habe eine Leiter an den Absatz gestellt, falls einer der Jungs mir folgt.",
	},
	"log_mine": {
		"title": "Logbuch V · Die alte Mine",
		"text": "Die Mine der Vorgänger. In ihren Kisten lag Dynamit, die roten Kreuze an den Verschüttungen stammen von ihnen. Seit Tagen höre ich Schritte, die stehen bleiben, wenn ich stehen bleibe. Sollte ich es nicht schaffen: Der Schiffbruch war kein Unglück. Den Namen schreibe ich erst auf, wenn ich sicher bin. Ich will keinem Unschuldigen das Leben ruinieren.",
	},
	"vine": {
		"title": "Lianen",
		"text": "Hängen über Gruben und Wasser. Im Sprung greift man sie von selbst, schwingt hinüber und lässt mit SPRINGEN wieder los. Am meisten Schwung hat man am vorderen Umkehrpunkt. Mit ZURÜCK klettert man an der Liane nach unten und schwingt dann weiter aus, mit VOR wieder nach oben.",
	},
	"crocodile": {
		"title": "Krokodile",
		"text": "Liegen reglos im Wasser und eignen sich als Trittsteine. Berührt man sie, zucken sie kurz und reißen dann das Maul auf. Wer gepackt wird, muss sich mit aller Kraft befreien (SPRINGEN).",
	},
	"jaguar": {
		"title": "Der Jaguar",
		"text": "Der Jaguar bewacht den Tempel. Er folgt mir sogar, wenn ich im Lauf die Richtung wechsle. Sobald er knurrt und der rote Ring erscheint, muss ich vor seinem Sprung wegrollen (V oder Kreis am Controller). Nach drei gelungenen Rollen zieht er sich ins Dickicht zurück und der Weg ist frei.",
	},
	"natives": {
		"title": "Die Wachen im Dorf",
		"text": "Sie sehen nur, was vor ihnen liegt – der helle Kegel am Boden zeigt ihr Blickfeld. Wer schleicht, wird langsamer entdeckt und nicht gehört. Geduckt im hohen Gras ist man unsichtbar, solange man ihnen nicht direkt vor die Füße läuft.",
	},
	"lily_pad": {
		"title": "Seerosen",
		"text": "Tragen einen Menschen nur für einen Augenblick. Wer stehen bleibt, versinkt mit ihnen im Wasser – also zügig von Blatt zu Blatt springen.",
	},
	"sling": {
		"title": "Die Schlinge",
		"text": "Trifft, was man mit der Hand nicht erreicht. Ziele in Reichweite tragen einen goldenen Ring. Zum Zielen F, die linke Maustaste oder R2 gedrückt halten – das Fadenkreuz wird golden, wenn es auf einem Ziel liegt. Loslassen schießt. Sie durchtrennt Seile, verscheucht Tiere und lässt ein Krokodil für ein paar Sekunden das Maul geschlossen halten.",
	},
	"archers": {
		"title": "Bogenschützen",
		"text": "Die feindlichen Dorfleute haben den großen Baum besetzt. Bevor sie schießen, glüht die Pfeilspitze am Bogen auf. Schild hoch und dem Schützen zugewandt bleiben, dann prallen die Pfeile ab. Wer nah genug herankommt, schickt sie mit einem Tritt zu Boden.",
	},
	"monkey": {
		"title": "Affen",
		"text": "Schlafen am liebsten am Wasser und haben ein feines Gehör. Wer aufrecht an ihnen vorbeiläuft, ins flache Wasser platscht oder auf einen hellen, trockenen Ast tritt, weckt sie – und dann fliegen Früchte. Geduckt schleichen, über trockene Äste springen. Ein Wespennest über ihrem Kopf vertreibt sie ganz.",
	},
	"big_tree": {
		"title": "Der große Baum",
		"text": "Der älteste Baum des Dschungels steht mitten auf einer Lichtung, die sich mit Schleusen fluten lässt. Jemand hat Plattformen und Stege in seinen Stamm gebaut – und ganz oben in der Krone einen Hebel, der die Schleusen wieder schließt.",
	},
	"baro_cage": {
		"title": "Baro im Käfig",
		"text": "Die feindlichen Dorfleute hatten Baro oben in der Krone in einen Käfig gesperrt. Zum Dank zeigte er mir einen geheimen Pfad durch die Felswand, den nur die Dorfleute kennen. Sie schützen ihn mit Pfeilfallen: Schild hoch und den Pfeilen entgegengehen.",
	},
	"gas_path": {
		"title": "Der Gaspfad",
		"text": "Hinter der rechten Felswand am großen Baum hängt grünes Gas zwischen den Felsen. Schon ein Atemzug brennt in der Lunge. Ohne Gasmaske komme ich da nicht hinein.",
	},
	"sulfur_gorge": {
		"title": "Die Schwefelklamm",
		"text": "Hinter dem Dorf öffnet sich eine Schlucht aus gelbem Fels. Das Gas brennt in den Augen, aber mit der Maske vor dem Gesicht atme ich ruhig. Gegen heißen Dampf, Säure und fallende Steine hilft sie nicht. Hier zählt der richtige Moment.",
	},
	"stone_jaguar": {
		"title": "Der Steinjaguar",
		"text": "Am Ende der Klamm steht eine Tafel mit einem Jaguar aus Stein, durchzogen von Adern aus Gold. Die Zeichen erzählen: Er schläft unter der großen Pyramide und erwacht, sobald ein Fremder das goldene Auge berührt. Kein Schlag dringt durch seinen Panzer, nur dort, wo das Gold durch den Stein scheint. Und er springt höher als jede Mauer der Stadt.",
	},
	"super_jump": {
		"title": "Der Supersprung",
		"text": "Als ich die goldenen Adern der Steintafel berührte, fuhr mir eine Wärme in die Beine. Seitdem springe ich aus der Hocke so hoch wie ein Jaguar, gut vier Meter. Ducken, stillhalten, springen. In den ersten Gebieten des Dschungels gab es Vorsprünge, die viel zu hoch für mich waren. Jetzt nicht mehr.",
	},
	"driftwood": {
		"title": "Treibholz",
		"text": "Treibt auf dem Wasser hin und her und trägt einen Menschen. Am besten aufspringen, wenn es gerade am nächsten ist, und mitfahren.",
	},
	"cave": {
		"title": "Die Höhlen",
		"text": "Unter dem großen Baum liegt älteres Mauerwerk, derselbe Stein wie in der Ruine. Die verlorene Stadt steht auf dieser Unterwelt. Am Brunnen lässt sich die Trinkflasche wieder füllen, und wer hineinspringt, kommt mit vollen Kräften heraus.",
	},
	"torch": {
		"title": "Fackeln",
		"text": "Der Dorfbewohner hat sie mir am Höhleneingang gegeben. Sie geht nicht aus und wird nicht nass, ich kann sie nur selbst an- und ausmachen. Ihr Licht reicht wenige Meter. Wandfackeln bleiben an, wenn man sie anzündet.",
	},
	"scorpion": {
		"title": "Skorpione",
		"text": "Groß wie ein Hund. Sobald sie mich sehen, kriechen sie langsam auf mich zu, auch wenn ich schleiche. Wer zu nahe kommt, wird gestochen. Ein Treffer mit der Schlinge, dann sind sie weg.",
	},
	"quicksand": {
		"title": "Treibsand",
		"text": "Hinter der Quelle wird der Boden weich und glänzt nass. Wer stehen bleibt, sinkt ein, und selbst im Laufen zieht er an den Stiefeln. Von Stein zu Stein springen und nie lange auf dem Sand bleiben.",
	},
	"spider": {
		"title": "Spinnen",
		"text": "Hängen über dem Weg und fallen, wenn man unter ihnen steht. Am Rand kommt man vorbei. Ein Treffer mit der Schlinge reißt den Faden.",
	},
	"mine": {
		"title": "Die Mine",
		"text": "Ein alter Stollen der anderen Expedition. Holzrahmen, Lampen, und dahinter ein Gewirr aus Gängen, von denen viele verschüttet sind.",
	},
	"dynamite": {
		"title": "Dynamit",
		"text": "Vom Kapitän. Zum Zielen G, die rechte Maustaste oder R1 gedrückt halten, loslassen wirft. Die Lunte brennt kurz, dann kracht es. Geröll mit rotem Kreuz lässt sich wegsprengen, und Skorpione überleben es auch nicht. Nicht danebenstehen!",
	},
	"rival": {
		"title": "Der Kapitän",
		"text": "Ich habe den Kapitän in der Mine gefunden. Er lag an der Wand, schwer verletzt, und gab mir sein Dynamit. Er sagte, der Schiffbruch war kein Unglück: Jemand hat uns absichtlich auf die Riffe geführt. Er wusste, wer. Bevor er den Namen sagen konnte, traf ihn ein Pfeil aus dem Dunkel. Im Gang stand nur ein Schatten, und dann war er fort.",
	},
	"captain_log": {
		"title": "Logbuch des Kapitäns",
		"text": "Eine nasse Seite, hastig geschrieben: \"Seit dem Schiffbruch allein. Kein Zeichen von der Mannschaft. Die Gänge führen nach unten, dort soll eine alte Mine sein. Seit gestern höre ich Schritte hinter mir, aber wenn ich mich umdrehe, ist da niemand. Ich lasse das Feuer nicht lange brennen.\" Die Asche ist noch warm. Er kann nicht weit sein.",
	},
	"mine_map": {
		"title": "Die Grubenkarte",
		"text": "Die Karte des Kapitäns von der alten Mine, voller Bleistiftstriche. Ein paar Stellen tief unten hat er eingekreist, dort, wo die Stollen auf etwas viel Älteres treffen. Am Rand steht: »Alte Fabrik, erste große Halle, rechte Wand, unter dem großen Zahnrad. Drei Kerben im Stein, dahinter klingt es hohl. Ein kräftiger Tritt müsste reichen, eine Stange Dynamit erst recht.«",
	},
	"baro": {
		"title": "Baro",
		"text": "Ein Puma, der spricht. Er sagt, er war einmal ein Mensch, bis ihn ein Zauber in diesen Pelz gesteckt hat. Seitdem stolpert er über seine eigenen Pfoten und fällt ständig ins Wasser. Er kennt den Weg über den See.",
	},
	"lake": {
		"title": "Der See",
		"text": "Klares Wasser, viel zu tief zum Waten. Graue Steine tragen immer, Seerosen sinken langsam, wenn man stehen bleibt, und das Treibholz fährt hin und her. An der Liane über der breiten Stelle schwingt man am besten vom vorderen Umkehrpunkt ab.",
	},
	"butterflies": {
		"title": "Die blauen Falter",
		"text": "Die Prinzessin wünscht sich fünf blaue Falter. Sie sitzen auf den Blüten am Pfad und fliegen auf, sobald jemand rennt oder springt. Geduckt anschleichen und mit BENUTZEN fangen.",
	},
	"shield": {
		"title": "Der Schild",
		"text": "Ein Geschenk der Prinzessin, der Tochter des Häuptlings. Gedrückt halten (X, Controller: L1) hebt ihn vor den Körper: Steine, Stiche und Hiebe von vorn prallen ab. Mit erhobenem Schild gehe ich nur langsam und kann nicht springen. Schleichen ist am Controller jetzt L1 + R1.",
	},
	"ice_axe": {
		"title": "Der Eispickel",
		"text": "Blankes Eis hält keine Liane. Zwei Pickel, einer pro Hand. Vor der Wand R (Controller: R3) drücken: Jeder Druck schlägt abwechselnd den linken oder rechten Pickel über dem anderen ins Eis und zieht mich einen Zug höher, oben geht es über die Kante. Springen lässt los. Der Pickel greift nur im Eis.",
	},
	"pass": {
		"title": "Der Pass",
		"text": "Hinter der ersten Eiswand führt ein verschneiter Hang zum Grat. Oben am Brunnen lohnt sich ein Blick auf die Spuren im Schnee.",
	},
	"shaman_hint": {
		"title": "Spuren im Schnee",
		"text": "Beim Brunnen führen halb verwehte Fußspuren vom Weg weg, zu einem verschütteten Durchgang in der Felswand. Jemand hat ein rotes Kreuz auf das Geröll gemalt, durch die Ritzen flackert es warm, und Rauch quillt heraus. Wohnt da oben jemand? Ein Kreuz heißt: Hier hilft Dynamit.",
	},
	"shaman": {
		"title": "Der Schamane",
		"text": "Hinter dem gesprengten Geröll am Brunnen wohnt ein alter Schamane an seinem Feuer. Er nimmt Münzen und gibt dafür Tränke und lehrt mich Dinge. Was ich kaufe, behalte ich.",
	},
	"spin_attack": {
		"title": "Der Pickel-Wirbel",
		"text": "Pickel-Taste R gedrückt halten und loslassen (Controller: Viereck lang halten): Ich drehe mich einmal mit beiden Pickeln im Kreis und treffe alles, was nah um mich steht. Danach kurz verschnaufen. An Eiswänden bleibt der Druck ein Kletterzug.",
	},
	"ice_wraith": {
		"title": "Eiswichte",
		"text": "Sie stecken in den Eissäulen und brechen heraus, wenn man nahe kommt. Langsam, aber vor jedem Hieb holen sie aus: dann zurück! Schlinge und Dynamit betäuben sie nur. Vor dem Hieb und bevor sie Eiszapfen werfen, zeigt ein roter Ring, wo es einschlägt: raus da! Schlinge und Dynamit betäuben sie nur. Wer im Ring steht, rollt sich weg (V, Controller: Kreis). Drei Tritte (C, Controller: Viereck) zerschlagen einen Eiswicht, am besten, während er sich nach dem Hieb aufrichtet. Der Pickel-Wirbel schafft es mit einem Treffer.",
	},
	"lost_city_story": {
		"title": "Die verlorene Stadt",
		"text": "Der Schamane nennt die Stadt im Tal bei ihrem alten Namen: Jakulo. Ihre Leute trugen Münzen mit einem Auge darauf, wie die, die ich finde. Als das Eis kam, gingen sie hinunter, nicht hinauf. Wer die Tore öffnen will, braucht die Juwelen, die sie auf dem Weg versteckt haben.",
	},
	"jewel_gates": {
		"title": "Die Juwelentore",
		"text": "Sechs Juwelen, und alle tragen dasselbe eingeritzte Auge wie die Münzen. Halte ich zwei aneinander, summen sie leise. Der Häuptling sagt, die alten Bewohner hätten sie auf dem Weg zur Stadt versteckt, damit nur findet, wer genau hinsieht.",
	},
	"jewel_eye": {
		"title": "Das Auge des Steinjaguars",
		"text": "Alle Juwelen des Dschungels zusammen ergeben ein Auge, so groß wie meine Faust. Es glüht, sobald ich an den Steinjaguar denke. Vielleicht findet es die Stelle, an der das Gold durch seinen Panzer scheint.",
	},
	"captain_log_2": {
		"title": "Logbuch, zweite Hälfte",
		"text": "Die andere Hälfte der Seite, mit einem Pfeil an die Wand geheftet: „… Kurs war richtig, als ich mich schlafen legte. Am Morgen stand J. am Steuer, und die Nadel zeigte zwei Strich zu weit nach Westen. Er sagte, der Sturm habe sie verdreht. Ich glaube ihm nicht mehr.“",
	},
	"sk_numbers": {
		"title": "Zahlen an der Käfigwand",
		"text": "In der Schaltkammer hat jemand am Käfig Striche in die Wand geritzt: erst vier, dann zwei, dann sieben. Also [b]4 – 2 – 7[/b]. Darunter ein kleines Schloss. Das passt zum Zahlenschloss an der Truhe, in der meine Ausrüstung liegt.",
	},
	"james_confession": {
		"title": "James",
		"text": "James hat es mir ins Gesicht gesagt: Er hat das Schiff auf die Klippen gesteuert, und er hat den Kapitän erschossen. Aus Neid. Immer war ich der, den alle gefeiert haben, sagt er. Er hat mich im Käfig verrotten lassen wollen. Er ist mit meinem Werkzeug im Kopf weiter, Richtung Lost City.",
	},
	"james_trail": {
		"title": "Rote Federn",
		"text": "Hinter der Schaltkammer liegen Fußspuren im Staub und eine rote Feder, wie an seinen Pfeilen. James ist vorausgegangen, bergauf. Ich hole ihn ein.",
	},
	"cf_james": {
		"title": "James in der Fabrik",
		"text": "James läuft vor mir her durch die Höhlenfabrik und legt unterwegs an jeder Maschine einen Hebel um. Was er mir dabei zuruft, klingt nach Spott, verrät aber oft, was er angestellt hat.",
	},
	"cf_secret": {
		"title": "Die Kammer hinter der Wand",
		"text": "Ein Zettel in der Handschrift des Kapitäns: »Die Fabrik ist jünger als der Berg. Diese Kammer war lange vorher da. Ich habe alles so gelassen, wie es lag.« Er war also schon hier, lange vor mir.",
	},
	"cf_foreman": {
		"title": "Werkbuch des Vorarbeiters",
		"text": "Die Werkstatt unter dem Berg hat der Stadt gedient, solange das Schmelzwasser die Räder trieb. Drei Werke halten das große Tor: das Zahnradwerk, das Kesselhaus und die Sandschleuse. Steht eines still, bleibt das Tor zu, und der Aufzug zum Pass fährt nicht. Wer hier unten Durst hat, trinkt am Brunnen. Wer oben den falschen Gang nimmt, findet nur Schutt.",
	},
	"james_map": {
		"title": "James' Karte",
		"text": "In einem leeren Lager am Bach lag eine Karte in James' Handschrift. Die Pyramide in der Mitte von Jakulo hat er dreimal eingekreist und daneben geschrieben: »Das goldene Auge. Diesmal bin ich der Erste.« Die Glut war noch warm.",
	},
	"golden_eye": {
		"title": "Das goldene Auge",
		"text": "Unter dem Tempelschatz steht eine Inschrift, die nur liest, wer das Gold liegen lässt: »Das Auge in der Tiefe wärmt das Tal. Darum gingen wir hinunter und bauten ihm einen Wächter aus Stein. Nimmt es jemand fort, holt sich das Eis zurück, was es uns geliehen hat.«",
	},
	"letter_embers": {
		"title": "Feldpost · Vor der Glut",
		"text": "Mara, der Stein unter mir ist warm wie ein Ofen. Die Alten haben hier Schuhe aus schwarzem Glas aufgehoben, mit denen sie über die Glut liefen. Ich habe sie angezogen und fest aufgestampft, da fingen die Sohlen an zu leuchten.\n\nDrei Atemzüge lang tragen sie, dann muss man wieder Stein unter den Füßen haben. Stehen bleiben darfst du nicht. Ich stelle sie zurück, falls du mir nachkommst, und nehme den langen Weg außen herum. Wenn du es dreimal kurz und zweimal lang klopfen hörst, bin ich schon auf der anderen Seite.\n\n— Jori",
	},
	"ice_golem": {
		"title": "Der Eisgolem",
		"text": "Größer und schneller als die Eiswichte am Pass. Auch er schläft in einer Eissäule, holt vor jedem Hieb aus und wirft mit Eiszapfen: raus aus dem roten Ring, dann ran. Erst vier Tritte oder drei Pickel-Wirbel zerschlagen ihn. Schlinge und Dynamit betäuben ihn nur kurz.",
	},
	"panther": {
		"title": "Der schwarze Panther",
		"text": "Er bewacht das verlassene Lager über dem Bach. Weicht man seinem Sprung mit einer Rolle aus, liegt er einen Moment am Boden. Nur dann trifft ihn ein Tritt. Nach dem dritten bricht er durchs Dickicht davon.",
	},
	"snake": {
		"title": "Tempelschlangen",
		"text": "Sie liegen im hohen Gras und in alten Krügen. Erst zischen sie, dann zeigt ein roter Ring, wohin sie beißen: raus da oder wegrollen. Ein Treffer mit der Schlinge oder ein Tritt verscheucht sie. Ein Biss kostet ein Leben.",
	},
	"jakulo": {
		"title": "Jakulo",
		"text": "Ich stehe in der verlorenen Stadt. Ein Platz, eine Pyramide mit goldener Spitze und drei Viertel ringsum: eins am Wasser, eins unter der Erde, eins oben in den Gärten. Hier wächst Mais in den Beeten, und die Brunnen laufen noch. Verloren war Jakulo nie. Nur vergessen.",
	},
	"pyramid_gate": {
		"title": "Das Tor der Pyramide",
		"text": "Drei leere Sockel, jeder mit einem Zeichen: Wasser, Auge, Sonne. In jedem Viertel lag früher ein Sonnensiegel, und nur alle drei zusammen öffnen das Tor. Im Stein sind frische Kratzer. Jemand hat es mit dem Messer versucht. Daneben liegt eine rote Feder.",
	},
	"city_priest": {
		"title": "Der Wächter-Priester",
		"text": "Er sitzt allein auf dem Markt und verkauft, was die Stadt noch hergibt. Er gehört zu Amarus Volk, dessen Vorfahren Jakulo gebaut haben. »Wir bewachen keinen Schatz«, sagt er. »Wir bewachen den Schlaf darunter.«",
	},
	"jakulo_people": {
		"title": "Die Menschen von Jakulo",
		"text": "Auf einem Tonscherben am Markt: »Als das Eis das Tal verschloss, verlernten wir den Winter. Wer hier geboren wurde, hat nie Schnee gesehen. Wenn die Pyramide warm bleibt, bleibt auch das Tal grün. Gebt dem Auge, was ihm gehört, und geht leise.«",
	},
	"jakulo_water": {
		"title": "Das Wasserviertel",
		"text": "Das Schmelzwasser vom Pass läuft hier durch die Kanäle, bevor es unter der Pyramide verschwindet. Zwei Schleusen hielten den Stand. Die Riegel hängen an Ketten, damit man sie im Notfall mit einem einzigen Stein lösen kann.",
	},
	"jakulo_gardens": {
		"title": "Die Gärten von Jakulo",
		"text": "Mais, Bohnen und Kürbis wachsen auf den Terrassen noch immer in denselben Reihen. Das Wasser dafür bringt der Aquädukt vom Berg, in Schüben, als würde oben jemand Eimer ausleeren. Der Priester sagt, das Schmelzwasser werde jedes Jahr weniger.",
	},
	"letter_home": {
		"title": "Feldpost · Angekommen",
		"text": "Mara, das ist mein letzter Brief, und ich gebe ihn dir selbst in die Hand. Ich bin durch Eis, Dampf und Glut gegangen, immer dem Klopfen nach. Heute Morgen habe ich an eine Tür in einer Stadt geklopft, die es nicht geben soll. Dreimal kurz, zweimal lang. Du hast aufgemacht, bevor ich fertig war.\n\nVater glaubt uns kein Wort. Die Suppe ist gut. Der Löffel hat gehalten.\n\n— Jori",
	},
	"dancing_stones": {
		"title": "Die tanzenden Steine",
		"text": "Unter dem See drückt das Schmelzwasser durch Rohre nach oben. Fällt der Spiegel, heben Fontänen runde Steine aus dem Grund und lassen sie wieder sinken, jeden in seinem eigenen Takt. Am leichtesten springt es sich, wenn zwei auf gleicher Höhe sind.",
	},
	"jakulo_fisher": {
		"title": "Das Haus des Fischers",
		"text": "Auf dem Boden liegt eine Liste, mit Kohle geschrieben: »Drei Boote verkauft, zwei verschenkt. Die Krokodile bekommen ihren Anteil, sonst holen sie ihn. Wenn der See fällt, nicht auf die Steine setzen. Mein Bruder hat dort zu Mittag gegessen und ist nass nach Hause gekommen.«",
	},
	"glyph_floor": {
		"title": "Der Glyphenboden",
		"text": "Ein Fries an der Wand: Sonne, Wasser, Auge, und dann wieder von vorn. Davor liegt ein Boden aus Platten, jede mit einem der drei Zeichen. In jeder Reihe trägt nur eine. Wer liest, kommt hinüber. Wer rät, fällt.",
	},
	"water_wheel": {
		"title": "Das Wasserrad",
		"text": "Früher schleppten die Gärtner ihre Körbe nicht, sie fuhren damit. Zieht man den Hebel, fällt Wasser aus dem Aquädukt auf das Rad, und seine Tritte tragen alles nach oben, was unten aufsteigt.",
	},
	"sun_gong": {
		"title": "Der Sonnengong",
		"text": "Schlägt man ihn, treten goldene Steine aus der Luft und tragen, solange er klingt. Wird das Ticken schneller, bleibt noch ein Sprung. Die Schlinge trifft ihn auch aus der Ferne.",
	},
	"jakulo_weavers": {
		"title": "Das Haus der Weberin",
		"text": "Auf dem Webstuhl hängt ein halb fertiges Tuch. Das Muster wiederholt drei Zeichen: Sonne, Wasser, Auge. Sie hat den Kindern so die Reihenfolge beigebracht, in der man bei den Ahnen auftreten darf.",
	},
	# Level 9
	"pyramid_reliefs": {
		"title": "Die Bilder auf der Treppe",
		"text": "Vier Bilder führen in die Tiefe. Das Eis kommt über die Berge. Ein ganzes Volk steigt mit Kindern und Feuer unter die Erde. Ein goldenes Auge taut das Tal auf. Und zuletzt bauen sie ihm einen Jaguar aus Stein, mit Gold in den Adern. Sie haben sich vor uns gefürchtet, lange bevor es uns gab.",
	},
	"pyramid_jaguar": {
		"title": "Der Wächter erwacht",
		"text": "James hat das Auge aus der Fassung gehoben, und der Steinjaguar hat die Augen geöffnet. Er springt, wohin ich gleich laufen will, also rolle ich erst im letzten Moment. Liegt er benommen da, scheint das Gold durch den Stein. Auf den Säulen hilft Dynamit, und wenn er erschöpft ist, spürt er sogar einen Tritt.",
	},
	"james_farewell": {
		"title": "James' letztes Geheimnis",
		"text": "Er war neidisch, sein ganzes Leben lang, und am Ende hat er es gesagt. Weil ich ihn unter der Säule hervorgezogen habe, hat er mir verraten, was auf seiner Karte steht: Im Dorf von Amarus Volk gibt es eine zweite Fassung für das Auge. Auch von dort würde es das Tal wärmen.",
	},
	"james_end": {
		"title": "James",
		"text": "Er lag unter der Säule und rief nach mir, und ich bin nicht zu ihm gegangen. Er hat sich selbst befreit und nach dem Auge gegriffen. Am Ende war er nur noch müde. Irgendetwas wollte er mir noch sagen. Ich werde nie erfahren, was es war.",
	},
	"jakulo_shrine": {
		"title": "Der Ursprungsschrein",
		"text": "In der tiefsten Gruft steht der erste Jaguarschrein. Hier haben die Priester gelernt, ein Tier zu werden, und auch den Weg zurück. Ich habe eine Schale von dem Wasser mitgenommen. Wenn einer sie braucht, dann Baro: Er war einmal ein Mensch und will es wieder sein.",
	},
	"light_mirrors": {
		"title": "Die Lichtspiegel",
		"text": "Die Gruftbauer von Jakulo arbeiteten bei Sonnenlicht. Durch ein Loch in der Decke fällt ein Strahl auf Bronzespiegel, und jeder Spiegel schickt ihn dorthin, wohin er schaut. Trifft das Licht das Auge auf einer Tür, geht sie auf. Der kleine Zeiger am Fuß zeigt die Richtung.",
	},
	"stone_guards": {
		"title": "Die Steinwächter",
		"text": "Statuen mit goldenen Augen. Solange sie schlafen, sehen sie nur, was sich in ihrem Blick bewegt, und wer schleicht, ist fast hindurch. Sind sie wach, gehen sie langsam, aber sie hören nicht auf. Tritte prallen ab. Dynamit nicht.",
	},
	"stone_archers": {
		"title": "Die Bogenschützen",
		"text": "Zwei Steinfiguren am Ende der Galerie schießen den ganzen Weg entlang, immer abwechselnd. Der Schild hält die Pfeile ab, und hinter den Steinblöcken kann man durchatmen.",
	},
	"lost_city_glimpse": {
		"title": "Die Stadt",
		"text": "Im Tal, hinter dem Nebel, stehen die Tore. Vom Pass führt ein Serpentinenpfad hinunter.",
	},
}

## Höchstzahl der Leben. Der Lebenstrank des Schamanen hebt sie auf 4 (bleibt bis reset()).
var max_lives: int = MAX_LIVES
var lives: int = MAX_LIVES
## Trinkflasche: erst am Ende von Level 2 (Podest vor dem Portal). Brunnenwasser ist eine
## Ladung, der Flaschentrank des Schamanen füllt sie auf 2. Jeder Schluck gibt ein Leben.
## Besitz und Füllstand bleiben über Tod und Levelwechsel erhalten. reset() nimmt sie weg.
const BOTTLE_POTION_CHARGES := 2
const MAX_LIVES_POTION := 4
var has_bottle := false
var bottle_charges := 0
var bottle_full: bool:
	get:
		return bottle_charges > 0
	set(value):
		bottle_charges = maxi(bottle_charges, 1) if value else 0
## Portal nach Level 2 ohne Flasche: kein stilles Nachreichen beim direkten Laden von Level 3.
var _skip_debug_bottle := false
## Fackel: Ausrüstung wie die Flasche, der Dorfbewohner gibt sie am Anfang von Level 4 (noch aus).
## torch_on ist der Schalter des Spielers. Sie geht nicht von selbst aus und wird nicht nass,
## nur Fledermäuse löschen sie (snuff_torch), danach zündet der Spieler sie neu an.
## Besitz und Schalter bleiben über Tod und Levelwechsel.
var has_torch := false
var torch_on := false
## Ausrüstung, die James in der Schaltkammer in die Truhe sperrt (take_gear/return_gear).
## Leer, solange nichts weggesperrt ist. Steht mit im Spielstand.
var stashed_gear: Dictionary = {}
var coins: int = 0
var score: int = 0
var items: Dictionary = {}           # Item-ID -> Anzahl
var notes: Array[String] = []        # freigeschaltete Notiz-IDs, in Fundreihenfolge
var unread_notes: Array[String] = [] # davon noch nicht im Buch gelesen
var unlocked_levels: Array[String] = ["level_1"]
var flags: Dictionary = {}           # einmalige Ereignisse, z. B. "book_read"
## Wie oft jedes Level betreten wurde (Level-ID -> Anzahl). Zählt beim Betreten über ein
## Portal oder beim ersten Laden, nicht beim Neustart nach Tod oder Game Over. Level 3 zeigt
## den Weg zur Höhle erst ab dem zweiten Besuch.
var level_visits: Dictionary = {}
## Bestzeit pro Level in Sekunden (Level-ID -> Zeit), level_time = laufende Zeit im aktuellen
## Level. Sie läuft, solange das Spiel nicht pausiert ist, auch über Tode hinweg, und beginnt
## beim Betreten des Levels von vorn.
var best_times: Dictionary = {}
var level_time := 0.0
## Schon vergebene Juwel-Belohnungen (IDs aus JEWEL_REWARDS und "level_full_<id>").
## Bleiben auch nach Game Over, damit nichts doppelt vergeben wird.
var jewel_rewards: Array[String] = []

# Letzter Checkpoint im aktuellen Level ("" = keiner, Start am Levelanfang)
var checkpoint_id: String = ""
var _checkpoint_position := Vector3.ZERO

# Stand beim Betreten des Levels: Nach einem Tod liegen die Münzen wieder im Level,
# also zählt nur, was man vor diesem Level schon hatte.
var _level_start_coins: int = 0
var _level_start_score: int = 0
## Checkpoint am Levelanfang: Stand beim Betreten des Levels. Game Over setzt
## Ausrüstung, Items und Flags hierauf zurück und startet nur dieses Level neu.
var _level_start_id: String = ""
var _level_start_state: Dictionary = {}
var _transitioning := false

## true, sobald zuletzt ein Controller benutzt wurde - Hinweise zeigen dann dessen Tasten.
var using_gamepad := false
## Bild, in dem zuletzt ein Menü, Buch oder Dialog zuging (ui_just_closed).
var ui_closed_frame := -100

## Ein Menü, das Buch oder ein Dialog geht zu (Kreis bzw. Kreuz am Controller).
func note_ui_closed() -> void:
	ui_closed_frame = Engine.get_process_frames()


## true kurz nachdem ein Menü zuging: Derselbe Tastendruck (Kreis = Rolle, Kreuz = Sprung)
## soll im Spiel nicht noch einmal zählen.
func ui_just_closed() -> bool:
	return Engine.get_process_frames() - ui_closed_frame <= 3


## Anzeigenamen der Tasten je Aktion: [Tastatur, PS5-Controller]
const ACTION_LABELS := {
	"jump": ["LEERTASTE", "KREUZ"],
	"interact": ["E", "DREIECK"],
	"open_book": ["B", "TOUCHPAD / CREATE"],
	"close": ["E", "KREIS"],
	"crouch": ["STRG", "L1 + R1"],
	"block": ["X", "L1"],
	"use_item": ["Q", "L2"],
	"torch": ["T", "DREIECK HALTEN"],
	"pages": ["A / D", "L1 / R1"],
	"sling": ["F", "R2"],
	"dynamite": ["G", "R1"],
	"ice_axe": ["R", "R3"],
	"kick": ["C", "VIERECK"],
	"spin": ["R HALTEN", "VIERECK HALTEN"],
	"dodge": ["V", "KREIS"],
	"sprint": ["ALT", "L3"],
	"gas_mask": ["M", "STEUERKREUZ OBEN"],
	"lava_boots": ["H", "STEUERKREUZ UNTEN"],
}

var hud_layer: CanvasLayer         # ganze Anzeige; Level 9 blendet sie in Szenen aus
var _hud_label: Label
var _status_label: Label
var _detection_bar: ProgressBar
var _detections := {}   # Wache (Instanz-ID) -> Entdeckungsanzeige 0 .. 1
var _player_status := ""
var _message_label: Label
var _bottle_box: HBoxContainer
var _bottle_icon: BottleIcon
var _bottle_label: Label
var _torch_box: HBoxContainer
var _torch_icon: TorchIcon
var _torch_label: Label
var _sling_box: HBoxContainer
var _sling_label: Label
var _dynamite_box: HBoxContainer
var _dynamite_label: Label
var _ice_axe_box: HBoxContainer
var _ice_axe_label: Label
var _shield_box: HBoxContainer
var _shield_label: Label
var _mask_box: HBoxContainer
var _mask_label: Label
var _boots_box: HBoxContainer
var _boots_label: Label
var _seal_box: HBoxContainer
var _seal_label: Label
var _flash_id := 0
var _seen_hints: Dictionary = {}
var _info_label: Label
var _info_timer: Timer

const BLACKOUT_PHYSICS_FRAMES := 3
const BLACKOUT_FADE_TIME := 0.3
var _blackout: ColorRect
var _blackout_tween: Tween


var _ui_sound: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_sound = AudioStreamPlayer.new()
	_ui_sound.bus = &"Sounds"
	_ui_sound.volume_db = -4.0
	add_child(_ui_sound)
	_build_hud()
	_update_hud()
	input_device_changed.connect(func(_gamepad: bool) -> void:
		_update_bottle_hud()
		_update_torch_hud()
		_update_item_hud())
	items_changed.connect(func(_items: Dictionary) -> void: _update_item_hud())
	get_tree().node_added.connect(_on_node_added)
	get_tree().scene_changed.connect(_on_scene_changed)
	flag_set.connect(_on_flag_for_jewels)


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event.is_action_pressed("use_item"):
		drink()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("torch"):
		toggle_torch()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ice_axe") and has_item("ice_axe"):
		# Eine Eiswand in der Nähe nimmt den Druck vorher ab (ice_wall.gd).
		flash_message("Der Pickel greift nur im Eis.", 1.4)
		get_viewport().set_input_as_handled()


# ---------- Eingabegerät ----------

func _input(event: InputEvent) -> void:
	var gamepad := using_gamepad
	if event is InputEventJoypadButton:
		gamepad = true
		_log_pad_button(event as InputEventJoypadButton)
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) < 0.5:
			return   # Stick-Rauschen zählt nicht als Wechsel
		gamepad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		gamepad = false
	if gamepad != using_gamepad:
		using_gamepad = gamepad
		input_device_changed.emit(gamepad)


## Debug-Ausgabe: welche Taste der Controller wirklich meldet. Das Touchpad kommt je nach
## Treiber (SDL/HIDAPI, Steam Input, Bluetooth) nicht als Taste 20 an; dann steht hier,
## was stattdessen ankommt. Fürs Buch gibt es darum zusätzlich Create (Taste 4).
func _log_pad_button(pad: InputEventJoypadButton) -> void:
	if not pad.pressed or not OS.is_debug_build():
		return
	if pad.button_index == JOY_BUTTON_TOUCHPAD or pad.button_index == JOY_BUTTON_BACK:
		print("Controller: Buch-Taste %d (%s)" % [pad.button_index, Input.get_joy_name(pad.device)])
	elif not InputMap.event_is_action(pad, "ui_accept") and _pad_actions(pad).is_empty() \
			and pad.button_index != JOY_BUTTON_X and pad.button_index != JOY_BUTTON_Y:
		print("Controller: Taste %d ohne Aktion (%s)" % [pad.button_index, Input.get_joy_name(pad.device)])


func _pad_actions(pad: InputEventJoypadButton) -> Array[StringName]:
	var found: Array[StringName] = []
	for action in InputMap.get_actions():
		if InputMap.event_is_action(pad, action, true):
			found.append(action)
	return found


## Name der Taste für eine Aktion, passend zum zuletzt benutzten Eingabegerät.
func action_label(action: String) -> String:
	var labels: Array = ACTION_LABELS.get(action, [action, action])
	return labels[1] if using_gamepad else labels[0]


# ---------- Spielstand ----------

func add_coin(amount: int = 1) -> void:
	coins += amount
	score += COIN_SCORE * amount
	coins_changed.emit(coins)
	score_changed.emit(score)
	_update_hud()


## Füllt Leben auf (z. B. Trinkflasche), höchstens bis max_lives.
func heal(amount: int = 1) -> void:
	lives = mini(lives + amount, max_lives)
	lives_changed.emit(lives)
	_update_hud()


## Einmaliger Fund am Ende von Level 2. Gibt false zurück, wenn sie schon da ist.
func grant_bottle() -> bool:
	if has_bottle:
		return false
	has_bottle = true
	bottle_full = true
	bottle_changed.emit(true)
	_update_bottle_hud()
	return true


## Trinkt aus der Flasche: ein Leben, dann ist sie leer.
## Ohne Flasche, bei vollem Leben oder leer: nur ein kurzer Hinweis.
func drink() -> bool:
	if _transitioning or get_tree().paused:
		return false
	if not has_bottle:
		flash_message("Du hast keine Trinkflasche.", 1.2)
		return false
	if not bottle_full:
		flash_message("Die Flasche ist leer.", 1.4)
		_play_cue(DENY_SOUND, 1.0)
		return false
	if lives <= 0 or lives >= max_lives:
		flash_message("Leben ist schon voll.", 1.4)
		_play_cue(DENY_SOUND, 1.0)
		return false
	bottle_charges -= 1
	bottle_changed.emit(bottle_full)
	heal(1)
	flash_message("Getrunken.", 1.4)
	_play_cue(DRINK_SOUND, 1.15)
	return true


## Brunnen: füllt die eine Ladung wieder. false ohne Flasche oder wenn sie schon voll war
## (auch mit dem Trank des Schamanen darin: Wasser verdünnt ihn nicht).
func refill_bottle() -> bool:
	if not has_bottle:
		flash_message("Dafür brauchst du eine Trinkflasche.", 1.4)
		return false
	if bottle_full:
		flash_message("Die Flasche ist schon voll.", 1.4)
		_play_cue(DENY_SOUND, 0.9)
		return false
	bottle_full = true
	bottle_changed.emit(true)
	_update_bottle_hud()
	flash_message("Flasche aufgefüllt.", 1.6)
	_play_cue(DRINK_SOUND, 0.85)
	return true


# ---------- Fackel ----------

func is_torch_lit() -> bool:
	return has_torch and torch_on


## Einmalig vom Dorfbewohner in Level 4 (dort noch aus, lit = false). false, wenn schon da.
func grant_torch(lit: bool = true) -> bool:
	if has_torch:
		return false
	has_torch = true
	torch_on = lit
	_emit_torch()
	return true


## Taste "torch": an oder aus. Nass geht sie nicht an, dafür braucht es eine brennende Wandfackel.
func toggle_torch() -> bool:
	if _transitioning or get_tree().paused:
		return false
	if not has_torch:
		flash_message("Du hast keine Fackel.", 1.2)
		return false
	if get_tree().get_nodes_in_group("player_torch").is_empty():
		flash_message("Hier ist es hell genug.", 1.2)
		return false
	torch_on = not torch_on
	_emit_torch()
	flash_message("Fackel an." if torch_on else "Fackel aus.", 1.0)
	return true


## Löscht die brennende Fackel. Sie bleibt aus, bis der Spieler sie wieder anzündet.
func snuff_torch() -> bool:
	if not is_torch_lit():
		return false
	torch_on = false
	_emit_torch()
	torch_snuffed.emit()
	return true


func _emit_torch() -> void:
	torch_changed.emit(is_torch_lit())
	_update_torch_hud()


func _play_cue(stream: AudioStream, pitch: float) -> void:
	if _ui_sound == null or stream == null:
		return
	_ui_sound.stream = stream
	_ui_sound.pitch_scale = pitch
	_ui_sound.play()


func reset() -> void:
	_seen_hints.clear()
	_info_timer.stop()
	_info_label.hide()
	max_lives = MAX_LIVES
	lives = MAX_LIVES
	has_bottle = false
	bottle_charges = 0
	_skip_debug_bottle = false
	bottle_changed.emit(false)
	has_torch = false
	torch_on = false
	_emit_torch()
	coins = 0
	score = 0
	items.clear()
	stashed_gear = {}
	notes.clear()
	unread_notes.clear()
	unlocked_levels = ["level_1"]
	flags.clear()
	level_visits.clear()
	best_times.clear()
	level_time = 0.0
	jewel_rewards.clear()
	_level_start_coins = 0
	_level_start_score = 0
	_level_start_id = ""
	_level_start_state = {}
	clear_checkpoint()
	lives_changed.emit(lives)
	coins_changed.emit(coins)
	score_changed.emit(score)
	items_changed.emit(items)
	_update_hud()


# ---------- Laden (Schamane) ----------

const SPIN_ITEM := "spin_attack"
## Schild der Prinzessin (Grüner Pfad). Blockt Treffer aus diesem Kegel vor dem Spieler.
const SHIELD_ITEM := "shield"
## Gasmaske vom Häuptling im Dorf: mit Taste "gas_mask" (M / Steuerkreuz oben) aufsetzen und absetzen
## (scripts/gas_mask_hand.gd). Nur aufgesetzt schützt sie im Giftgas.
const GAS_MASK_ITEM := "gas_mask"
## Supersprung, Belohnung der Schwefelklamm (Steintafel am Ende, scripts/super_jump_tablet.gd):
## geduckt springen = etwa 4 m hoch (scripts/super_jump.gd). Erreicht die hohen Vorsprünge in Level 1–3.
const SUPER_JUMP_ITEM := "super_jump"
## Lavaschuhe aus dem Tempel in Level 7 (scripts/lava_boots.gd): tragen kurz über Lava.
const LAVA_BOOTS_ITEM := "lava_boots"
## Sonnensiegel der drei Viertel von Jakulo (Level 8, scripts/act3/level_8.gd).
const CITY_SEALS := ["l8_seal_water", "l8_seal_tomb", "l8_seal_terrace"]
const BLOCK_COS := 0.35   # etwa 70° zu jeder Seite

## Münzen aus einer Entscheidung (Tempelschatz, Level 7): Sie bleiben auch nach einem Tod, weil
## man die Wahl nur einmal trifft.
func add_kept_coins(amount: int) -> void:
	_level_start_coins += amount
	add_coin(amount)


## Bezahlt `price` Münzen. Gekauft ist gekauft: Auch nach einem Tod oder Game Over (beide
## setzen die Münzen auf den Levelanfang zurück) bleibt das Geld ausgegeben.
func spend_coins(price: int) -> bool:
	if price < 0 or coins < price:
		return false
	coins -= price
	_level_start_coins = maxi(0, _level_start_coins - price)
	coins_changed.emit(coins)
	_update_hud()
	return true


## Gekaufte Fähigkeit (z. B. der Pickel-Wirbel): bleibt auch nach einem Game Over.
func grant_purchase(id: String) -> void:
	add_item(id)
	if _level_start_state.has("items"):
		var start_items: Dictionary = _level_start_state.items
		start_items[id] = maxi(int(start_items.get(id, 0)), 1)
	_update_item_hud()


## Flaschentrank: Flasche auf 2 Schlucke. Bleibt auch nach einem Game Over gefüllt.
func fill_bottle_potion() -> bool:
	if not has_bottle or bottle_charges >= BOTTLE_POTION_CHARGES:
		return false
	bottle_charges = BOTTLE_POTION_CHARGES
	if _level_start_state.has("bottle_charges"):
		_level_start_state.bottle_charges = maxi(int(_level_start_state.bottle_charges), BOTTLE_POTION_CHARGES)
	bottle_changed.emit(true)
	_update_bottle_hud()
	_play_cue(DRINK_SOUND, 0.7)
	return true


## Lebenstrank: höchstens 4 Leben, und gleich alle voll.
func raise_max_lives() -> bool:
	var target := MAX_LIVES_POTION + (1 if "jewel_heart" in jewel_rewards else 0)
	if max_lives >= target:
		return false
	max_lives = target
	lives = max_lives
	lives_changed.emit(lives)
	_update_hud()
	return true


# ---------- Items ----------

func add_item(id: String, amount: int = 1) -> void:
	items[id] = get_item_count(id) + amount
	items_changed.emit(items)


func get_item_count(id: String) -> int:
	return items.get(id, 0)


func has_item(id: String) -> bool:
	return get_item_count(id) > 0


## Verbraucht ein Item. Gibt false zurück, wenn keins da ist.
func use_item(id: String, amount: int = 1) -> bool:
	if get_item_count(id) < amount:
		return false
	items[id] -= amount
	if items[id] <= 0:
		items.erase(id)
	items_changed.emit(items)
	return true


## Nimmt dem Spieler die Ausrüstung weg (Schaltkammer: James sperrt sie in eine Truhe).
## Fähigkeiten aus dem Laden (Wirbel, Supersprung) bleiben, sie sind keine Gegenstände.
## Mit coin_share > 0 nimmt James auch diesen Anteil der Münzen; die liegen als Item
## "james_coin_bag" (Anzahl = Münzen) im Gepäck von James und kommen nicht in die Truhe.
func take_gear(coin_share := 0.0) -> void:
	if not stashed_gear.is_empty():
		return
	var kept := {}
	var taken := {}
	for id: String in items:
		if id in [SPIN_ITEM, SUPER_JUMP_ITEM, "james_coin_bag"]:
			kept[id] = items[id]
		else:
			taken[id] = items[id]
	stashed_gear = {
		"items": taken,
		"has_bottle": has_bottle,
		"bottle_charges": bottle_charges,
		"has_torch": has_torch,
		"torch_on": torch_on,
	}
	items = kept
	var bag := int(floor(coins * coin_share))
	if bag > 0:
		coins -= bag
		_level_start_coins = mini(_level_start_coins, coins)
		items["james_coin_bag"] = int(items.get("james_coin_bag", 0)) + bag
		coins_changed.emit(coins)
	has_bottle = false
	bottle_charges = 0
	has_torch = false
	torch_on = false
	items_changed.emit(items)
	bottle_changed.emit(false)
	_emit_torch()
	_update_hud()


## Gibt die weggesperrte Ausrüstung zurück. false, wenn nichts weggesperrt war.
func return_gear() -> bool:
	if stashed_gear.is_empty():
		return false
	for id: String in stashed_gear.get("items", {}):
		items[id] = int(items.get(id, 0)) + int(stashed_gear.items[id])
	has_bottle = has_bottle or bool(stashed_gear.get("has_bottle", false))
	bottle_charges = maxi(bottle_charges, int(stashed_gear.get("bottle_charges", 0)))
	has_torch = has_torch or bool(stashed_gear.get("has_torch", false))
	torch_on = has_torch and bool(stashed_gear.get("torch_on", false))
	stashed_gear = {}
	items_changed.emit(items)
	bottle_changed.emit(bottle_full)
	_emit_torch()
	_update_hud()
	return true


# ---------- Notizen ----------

## Briefe und persönliche Erlebnisse gehören ins Tagebuch, Sachthemen ins Wissen.
func is_journal_entry(id: String) -> bool:
	return id.begins_with("log_") or id.begins_with("letter_") or id in ["lost_city_story", "lost_city_glimpse", "rival", "captain_log", "shaman_hint", "stone_jaguar", "jewel_gates", "jewel_eye", "captain_log_2", "sk_numbers", "james_confession", "james_trail", "cf_james", "cf_foreman", "cf_secret", "james_map", "golden_eye", "jakulo", "pyramid_gate", "city_priest", "jakulo_people", "jakulo_water", "jakulo_gardens", "jakulo_shrine", "jakulo_fisher", "jakulo_weavers", "pyramid_reliefs", "pyramid_jaguar", "james_farewell", "james_end"]


## Schaltet eine Notiz frei. Gibt true zurück, wenn sie neu ist.
func unlock_note(id: String) -> bool:
	if id in notes or not NOTES.has(id):
		return false
	notes.append(id)
	unread_notes.append(id)
	note_unlocked.emit(id)
	# Vor dem Fund des Buchs wird still mitgeschrieben - die Einträge stehen dann schon drin.
	if has_flag("book_found") or id.begins_with("log_") or id.begins_with("letter_"):
		var section := "Notizen" if is_journal_entry(id) else "Wissen"
		flash_message("%s · %s" % [section, NOTES[id].title])
	return true


func has_note(id: String) -> bool:
	return id in notes


func is_note_unread(id: String) -> bool:
	return id in unread_notes


## Andere Buchseiten behalten ihre ungelesenen Einträge.
func mark_notes_read(journal: bool) -> void:
	for i in range(unread_notes.size() - 1, -1, -1):
		if is_journal_entry(unread_notes[i]) == journal:
			unread_notes.remove_at(i)


# ---------- Level ----------

func unlock_level(id: String) -> void:
	if id in unlocked_levels:
		return
	unlocked_levels.append(id)
	level_unlocked.emit(id)


func is_level_unlocked(id: String) -> bool:
	return id in unlocked_levels


## Index eines Levels in LEVELS nach seiner ID, -1 wenn es sie nicht gibt.
func level_index(id: String) -> int:
	for i in LEVELS.size():
		if LEVELS[i].id == id:
			return i
	return -1


## Index des gerade geladenen Levels in LEVELS, -1 wenn es keins davon ist.
func current_level_index() -> int:
	var scene := get_tree().current_scene
	if scene == null:
		return -1
	for i in LEVELS.size():
		if LEVELS[i].scene == scene.scene_file_path:
			return i
	return -1


## Wie oft das Level `id` bisher betreten wurde, der laufende Besuch zählt mit. Gezählt wird
## erst kurz nach dem Laden (_consider_debug_bottle, verzögert); in _ready() eines Levels
## steht der neue Besuch also noch nicht in level_visits. Darum hier mitzählen, solange
## das Level noch nicht als Levelanfang gemerkt ist.
func visit_count(id: String) -> int:
	var count := int(level_visits.get(id, 0))
	return count if _level_start_id == id else count + 1


func set_flag(id: String, value: bool = true) -> void:
	if flags.get(id, false) == value:
		return
	flags[id] = value
	flag_set.emit(id)


func has_flag(id: String) -> bool:
	return flags.get(id, false)


# ---------- Checkpoints ----------

## Merkt sich den Checkpoint als Startpunkt nach einem Tod.
## Gibt true zurück, wenn er neu aktiviert wurde.
func set_checkpoint(id: String, spawn_position: Vector3) -> bool:
	if id == checkpoint_id:
		return false
	checkpoint_id = id
	_checkpoint_position = spawn_position
	checkpoint_changed.emit(id)
	save_game()
	return true


## Checkpoint, der auch ein Game Over übersteht: Er und die genannten Flags (z. B. eine
## Entscheidung) werden in den Levelanfang geschrieben. Schaltkammer: Die Wahl, ob man James
## folgt, soll man nur einmal treffen müssen (Paul, 23.12.).
func pin_checkpoint(id: String, spawn_position: Vector3, keep_flags: Array = []) -> void:
	if not _level_start_state.is_empty():
		var start_flags: Dictionary = _level_start_state.get("flags", {})
		for flag: String in keep_flags:
			if flags.has(flag):
				start_flags[flag] = flags[flag]
		_level_start_state.flags = start_flags
		_level_start_state["pinned_checkpoint"] = [id, spawn_position.x, spawn_position.y, spawn_position.z]
	if not set_checkpoint(id, spawn_position):
		save_game()


func clear_checkpoint() -> void:
	checkpoint_id = ""
	checkpoint_changed.emit("")


func has_checkpoint() -> bool:
	return checkpoint_id != ""


## Wo der Spieler nach dem Laden des Levels startet (nur gültig mit has_checkpoint()).
func get_respawn_position() -> Vector3:
	return _checkpoint_position


## Checkpoint am Levelanfang: merkt sich, womit der Spieler das Level betreten hat.
## Läuft einmal pro Level, sobald es geladen ist (nach einem Tod oder Game Over nicht erneut).
func _capture_level_start(level_id: String, count_visit := true) -> void:
	_level_start_id = level_id
	level_time = 0.0
	if count_visit:
		level_visits[level_id] = int(level_visits.get(level_id, 0)) + 1
	_level_start_coins = coins
	_level_start_score = score
	_level_start_state = {
		"has_bottle": has_bottle,
		"bottle_charges": bottle_charges,
		"has_torch": has_torch,
		"torch_on": torch_on,
		"items": items.duplicate(true),
		"flags": flags.duplicate(true),
	}
	if count_visit:
		save_game()


## Game Over: zurück auf den Stand beim Betreten des aktuellen Levels. Leben voll,
## Münzen, Punkte, Flasche, Fackel, Items (z. B. Dynamit) und Level-Flags wie damals,
## Zwischen-Checkpoints gelöscht. Notizen und freigeschaltete Level bleiben.
## false, wenn kein Levelanfang bekannt ist (dann Neustart bei Level 1).
func restore_level_start() -> bool:
	var index := current_level_index()
	if index < 0 or LEVELS[index].id != _level_start_id or _level_start_state.is_empty():
		return false
	var start := _level_start_state
	lives = max_lives
	coins = _level_start_coins
	score = _level_start_score
	has_bottle = start.has_bottle
	bottle_charges = start.bottle_charges
	has_torch = start.has_torch
	torch_on = start.torch_on
	items = (start.items as Dictionary).duplicate(true)
	stashed_gear = {}
	flags = (start.flags as Dictionary).duplicate(true)
	clear_checkpoint()
	# Ein festgeschriebener Checkpoint (pin_checkpoint) gilt auch nach dem Game Over.
	var pinned: Array = start.get("pinned_checkpoint", [])
	if pinned.size() == 4:
		set_checkpoint_silently(str(pinned[0]), Vector3(float(pinned[1]), float(pinned[2]), float(pinned[3])))
	_detections.clear()
	report_detection(self, 0.0)
	lives_changed.emit(lives)
	coins_changed.emit(coins)
	score_changed.emit(score)
	items_changed.emit(items)
	bottle_changed.emit(bottle_full)
	_emit_torch()
	_update_hud()
	return true


# ---------- Spielstand ----------

## Datei des Spielstands. Gespeichert wird automatisch: beim Betreten eines Levels, an jedem
## Checkpoint, nach einem Tod, beim Levelwechsel und beim Verlassen über das Menü.
## "Weiterspielen" lädt das Level und setzt den Spieler an den letzten Checkpoint, wie nach
## einem Tod: Münzen und Punkte gelten wie beim Betreten des Levels (die Münzen liegen dort
## wieder), Items, Flags und Notizen wie beim Speichern.
const SAVE_VERSION := 1
var save_path := "user://savegame.json"
## Werkzeug- und Testskripte (godot -s ...) laufen mit eigenem SceneTree-Skript: Dort wird nicht
## gespeichert, damit ein Test nie den echten Spielstand überschreibt. Tests zum Spielstand
## schalten es mit eigener save_path wieder ein.
var saving_enabled := Engine.get_main_loop() == null or Engine.get_main_loop().get_script() == null


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


## Kurzinfo zum Spielstand fürs Menü: {"level": Name, "jewels": n, ...}, leer ohne Spielstand.
func save_summary() -> Dictionary:
	var data := _read_save()
	if data.is_empty():
		return {}
	var index := level_index(str(data.get("level_id", "")))
	var flags_saved: Dictionary = data.get("flags", {})
	return {
		"level": LEVELS[index].name if index >= 0 else "",
		"coins": int(data.get("coins", 0)),
		"jewels": JewelSpots.all_flags().filter(func(f: String) -> bool: return bool(flags_saved.get(f, false))).size(),
		"unlocked": (data.get("unlocked_levels", []) as Array).size(),
		"all_completed": all_levels_completed(data.get("unlocked_levels", [])),
	}


## true, wenn alle spielbaren Level (mit Szene) geschafft sind: Dann ist das Level nach dem
## letzten spielbaren freigeschaltet (z. B. Level 8, das es noch nicht gibt). Erst dann gibt es
## im Hauptmenü die Levelwahl. `unlocked` leer = aktueller Stand statt Spielstand.
func all_levels_completed(unlocked: Array = []) -> bool:
	var list: Array = unlocked if not unlocked.is_empty() else unlocked_levels
	var last := -1
	for i in LEVELS.size():
		if str(LEVELS[i].scene) != "":
			last = i
	if last < 0:
		return false
	if last + 1 < LEVELS.size():
		return LEVELS[last + 1].id in list
	return has_flag("game_completed")


## Freigeschaltete Level laut Spielstand (für die Levelwahl im Hauptmenü).
func saved_unlocked_levels() -> Array:
	return _read_save().get("unlocked_levels", [])


func save_game() -> bool:
	if not saving_enabled or _level_start_id == "" or _level_start_state.is_empty():
		return false
	var index := level_index(_level_start_id)
	if index < 0 or str(LEVELS[index].scene) == "":
		return false
	var data := {
		"version": SAVE_VERSION,
		"level_id": _level_start_id,
		"checkpoint_id": checkpoint_id,
		"checkpoint_position": [_checkpoint_position.x, _checkpoint_position.y, _checkpoint_position.z],
		"lives": lives,
		"max_lives": max_lives,
		"has_bottle": has_bottle,
		"bottle_charges": bottle_charges,
		"skip_debug_bottle": _skip_debug_bottle,
		"has_torch": has_torch,
		"torch_on": torch_on,
		"coins": _level_start_coins,
		"score": _level_start_score,
		"items": items,
		"stashed_gear": stashed_gear,
		"notes": notes,
		"unread_notes": unread_notes,
		"unlocked_levels": unlocked_levels,
		"flags": flags,
		"level_visits": level_visits,
		"seen_hints": _seen_hints.keys(),
		"level_start_state": _level_start_state,
		"best_times": best_times,
		"level_time": level_time,
		"jewel_rewards": jewel_rewards,
		"saved_at": Time.get_datetime_string_from_system(),
	}
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("Spielstand nicht gespeichert: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	# Erst fertig schreiben, dann ersetzen: Ein Absturz beim Speichern lässt den alten Stand heil.
	DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path + ".tmp"), ProjectSettings.globalize_path(save_path))
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


func _read_save() -> Dictionary:
	if not has_save():
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if parsed is Dictionary and int((parsed as Dictionary).get("version", 0)) == SAVE_VERSION:
		return parsed
	push_warning("Spielstand %s ist unlesbar oder zu alt." % save_path)
	return {}


## Lädt den Spielstand und startet das gespeicherte Level am letzten Checkpoint.
## `level_id` gesetzt: stattdessen dieses (schon freigeschaltete) Level von vorn, mit allem,
## was man bisher gesammelt hat (Levelwahl im Hauptmenü).
func continue_game(level_id: String = "") -> bool:
	var data := _read_save()
	if data.is_empty():
		return false
	_apply_save(data)
	if level_id != "" and level_id != _level_start_id:
		if not is_level_unlocked(level_id) or level_index(level_id) < 0:
			return false
		clear_checkpoint()
		_level_start_id = ""   # das gewählte Level merkt sich beim Laden seinen Anfang
		_level_start_state = {}
		lives = max_lives
		lives_changed.emit(lives)
		_reload_behind_black(str(LEVELS[level_index(level_id)].scene))
		return true
	if lives <= 0:
		lives = max_lives
	_reload_behind_black(str(LEVELS[level_index(_level_start_id)].scene))
	return true


func _apply_save(data: Dictionary) -> void:
	reset()
	max_lives = int(data.get("max_lives", MAX_LIVES))
	lives = clampi(int(data.get("lives", max_lives)), 1, max_lives)
	has_bottle = bool(data.get("has_bottle", false))
	bottle_charges = int(data.get("bottle_charges", 0))
	_skip_debug_bottle = bool(data.get("skip_debug_bottle", false))
	has_torch = bool(data.get("has_torch", false))
	torch_on = bool(data.get("torch_on", false))
	coins = int(data.get("coins", 0))
	score = int(data.get("score", 0))
	_level_start_coins = coins
	_level_start_score = score
	items = _int_values(data.get("items", {}))
	stashed_gear = (data.get("stashed_gear", {}) as Dictionary).duplicate(true)
	if stashed_gear.has("items"):
		stashed_gear.items = _int_values(stashed_gear.items)
	# Unbekannte IDs (z. B. die alten Feldpost-Briefe, ersetzt durch Logbuchblätter) fallen weg.
	for id: Variant in data.get("notes", []):
		if NOTES.has(str(id)):
			notes.append(str(id))
	for id: Variant in data.get("unread_notes", []):
		if NOTES.has(str(id)):
			unread_notes.append(str(id))
	unlocked_levels.clear()
	for id: Variant in data.get("unlocked_levels", ["level_1"]):
		unlocked_levels.append(str(id))
	flags = (data.get("flags", {}) as Dictionary).duplicate(true)
	level_visits = _int_values(data.get("level_visits", {}))
	for key: Variant in data.get("seen_hints", []):
		_seen_hints[str(key)] = true
	var saved_times: Dictionary = data.get("best_times", {})
	for id: Variant in saved_times:
		best_times[str(id)] = float(saved_times[id])
	level_time = float(data.get("level_time", 0.0))
	for id: Variant in data.get("jewel_rewards", []):
		jewel_rewards.append(str(id))
	_level_start_id = str(data.get("level_id", ""))
	var start: Dictionary = (data.get("level_start_state", {}) as Dictionary).duplicate(true)
	if not start.is_empty():
		start.bottle_charges = int(start.get("bottle_charges", 0))
		start.items = _int_values(start.get("items", {}))
	_level_start_state = start
	var cp: Array = data.get("checkpoint_position", [0, 0, 0])
	if str(data.get("checkpoint_id", "")) != "" and cp.size() == 3:
		set_checkpoint_silently(str(data.checkpoint_id), Vector3(cp[0], cp[1], cp[2]))
	lives_changed.emit(lives)
	coins_changed.emit(coins)
	score_changed.emit(score)
	items_changed.emit(items)
	bottle_changed.emit(bottle_full)
	_emit_torch()
	_update_hud()


## Checkpoint setzen, ohne gleich wieder zu speichern (beim Laden des Spielstands).
func set_checkpoint_silently(id: String, spawn_position: Vector3) -> void:
	checkpoint_id = id
	_checkpoint_position = spawn_position
	checkpoint_changed.emit(id)


## JSON kennt nur Kommazahlen: Anzahlen wieder zu int machen.
func _int_values(source: Variant) -> Dictionary:
	var result := {}
	if source is Dictionary:
		for key: Variant in source:
			result[str(key)] = int(source[key])
	return result


func _level_index_for_scene(scene_path: String) -> int:
	for i in LEVELS.size():
		if LEVELS[i].scene == scene_path:
			return i
	return -1


# ---------- Juwelen und Bestzeiten ----------

## Belohnungen für gefundene Juwelen (zählt alle Juwelen, Akt 1 und 2).
const JEWEL_REWARDS := [
	{"count": 6, "id": "jewel_note", "text": "Notiz „Die Juwelentore“"},
	{"count": 12, "id": "jewel_heart", "text": "Ein Herz mehr (höchstens Leben +1)"},
	{"count": 18, "id": "jewel_compass", "text": "Juwelenkompass: Das Buch verrät, wo die fehlenden Juwelen liegen"},
	{"count": 24, "id": "jewel_eye", "text": "Das Auge des Steinjaguars (für das Finale) und 5000 Punkte"},
]
const LEVEL_FULL_SCORE := 500


func _process(delta: float) -> void:
	if not get_tree().paused and not _transitioning and _level_start_id != "":
		level_time += delta


func _on_scene_changed() -> void:
	var index := current_level_index()
	if index >= 0:
		JewelSpots.spawn(get_tree().current_scene, LEVELS[index].id)


## Anzahl gefundener Juwelen (alle Level).
func jewel_count() -> int:
	var count := 0
	for f in JewelSpots.all_flags():
		if has_flag(f):
			count += 1
	return count


## [gefunden, gesamt] für ein Level.
func level_jewels(level_id: String) -> Vector2i:
	var list: Array = JewelSpots.LEVEL_JEWELS.get(level_id, [])
	var found := 0
	for f: String in list:
		if has_flag(f):
			found += 1
	return Vector2i(found, list.size())


func _on_flag_for_jewels(id: String) -> void:
	if not id.begins_with("jewel_") or not has_flag(id) or not (id in JewelSpots.all_flags()):
		return
	var total := jewel_count()
	var lines: Array[String] = ["Juwel %d" % total]
	for level_id: String in JewelSpots.LEVEL_JEWELS:
		if not (id in JewelSpots.LEVEL_JEWELS[level_id]):
			continue
		var n := level_jewels(level_id)
		lines[0] = "Juwel %d / %d in diesem Level  ·  %d insgesamt" % [n.x, n.y, total]
		var full_id := "level_full_" + level_id
		if n.x == n.y and not (full_id in jewel_rewards):
			jewel_rewards.append(full_id)
			score += LEVEL_FULL_SCORE
			score_changed.emit(score)
			_update_hud()
			lines.append("Alle Juwelen dieses Levels!  +%d Punkte" % LEVEL_FULL_SCORE)
	for reward: Dictionary in JEWEL_REWARDS:
		if total >= int(reward.count) and not (str(reward.id) in jewel_rewards):
			jewel_rewards.append(str(reward.id))
			_grant_jewel_reward(str(reward.id))
			lines.append("%d Juwelen: %s" % [reward.count, reward.text])
	flash_event("\n".join(lines), 4.0)
	save_game()


func _grant_jewel_reward(id: String) -> void:
	match id:
		"jewel_note":
			unlock_note("jewel_gates")
		"jewel_heart":
			max_lives += 1
			lives = max_lives
			lives_changed.emit(lives)
		"jewel_eye":
			unlock_note("jewel_eye")
			score += 5000
			score_changed.emit(score)
	_update_hud()


## Merkt die Zeit des gerade geschafften Levels. Gibt eine Zeile für die Meldung zurück.
func _record_level_time() -> String:
	var index := current_level_index()
	if index < 0:
		return ""
	var id: String = LEVELS[index].id
	var best := float(best_times.get(id, INF))
	var text := "\nZeit %s" % format_time(level_time)
	if level_time < best:
		best_times[id] = level_time
		if best < INF:
			text += "  ·  neue Bestzeit!"
	else:
		text += "  ·  Bestzeit %s" % format_time(best)
	return text


static func format_time(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d" % [s / 60, s % 60]


# ---------- Schleichen und Entdeckung ----------

## Jede Wache meldet hier laufend ihre Entdeckungsanzeige (0 .. 1). Das HUD zeigt die höchste.
func report_detection(source: Object, value: float) -> void:
	if value <= 0.0:
		_detections.erase(source.get_instance_id())
	else:
		_detections[source.get_instance_id()] = value
	var highest := 0.0
	for v in _detections.values():
		highest = maxf(highest, v)
	if _detection_bar:
		_detection_bar.value = highest
		_detection_bar.get_parent().visible = highest > 0.01


## Der Spieler meldet, ob er schleicht oder versteckt ist ("" = normal). Steht unter den Leben.
func set_player_status(text: String) -> void:
	if text == _player_status:
		return
	_player_status = text
	if _status_label:
		_status_label.text = text


## Eine Wache hat den Spieler entdeckt: zurück zum letzten Checkpoint.
## Ohne `costs_life` kostet das kein Leben, nur die im Level gesammelten Münzen sind wieder weg.
func player_caught(player: Node3D = null, costs_life: bool = false, delay: float = 1.5) -> void:
	if costs_life:
		player_died(player, delay)
		return
	if _transitioning:
		return
	_transitioning = true
	_info_label.hide()
	_freeze(player)
	coins = _level_start_coins
	score = _level_start_score
	_update_hud()
	_show_message("Entdeckt!")
	await get_tree().create_timer(delay).timeout
	_detections.clear()
	report_detection(self, 0.0)
	_reload_behind_black()
	_show_message("")
	_transitioning = false


# ---------- Tod ----------

## Ein Treffer, der ein Leben kostet, ohne das Level neu zu laden (z. B. Frucht eines Affen).
## Ist es das letzte Leben, gilt es als Tod.
func hurt(player: Node3D = null, text: String = "Autsch!") -> void:
	if _transitioning:
		return
	if lives <= 1:
		player_died(player)
		return
	lives -= 1
	lives_changed.emit(lives)
	_update_hud()
	flash_message(text, 1.5)


## Schild: Hält der Spieler es hoch und kommt der Treffer von vorn (aus `from`, Weltposition),
## prallt er ab. Dann gibt es kein hurt(), nur einen kleinen Rückstoß und "Geblockt!".
## Gegner fragen das vor ihrem hurt() ab: `if GameState.try_block(player, pos): return`.
func try_block(player: Node3D, from: Vector3) -> bool:
	if player == null or not is_instance_valid(player) or not player.has_method("is_blocking"):
		return false
	if not player.call("is_blocking"):
		return false
	var to_source := from - player.global_position
	to_source.y = 0.0
	if to_source.length() < 0.01:
		return true
	var forward: Vector3 = player.call("get_visual_forward")
	forward.y = 0.0
	if forward.length() < 0.01 or forward.normalized().dot(to_source.normalized()) < BLOCK_COS:
		return false
	if player.has_method("block_impact"):
		player.call("block_impact", -to_source.normalized())
	flash_message("Geblockt!", 0.8)
	return true


## Spieler ist gestorben: ein Leben weniger, Level neu laden – der Spieler startet
## dann am letzten Checkpoint. Ohne Leben: Game Over und Neustart am Anfang des
## aktuellen Levels, mit vollen Leben und dem Stand von damals.
func player_died(player: Node3D = null, delay: float = 0.5) -> void:
	if _transitioning:
		return
	_transitioning = true
	_info_label.hide()
	_freeze(player)

	lives -= 1
	lives_changed.emit(lives)
	coins = _level_start_coins
	score = _level_start_score
	_update_hud()

	if lives <= 0:
		_show_message("Game Over")
		await get_tree().create_timer(maxf(delay, 2.0)).timeout
		if restore_level_start():
			_reload_behind_black()
		else:
			reset()
			_reload_behind_black(FIRST_LEVEL)
	else:
		await get_tree().create_timer(delay).timeout
		_reload_behind_black()

	_show_message("")
	_transitioning = false
	save_game()


# ---------- Levelwechsel ----------

## Level geschafft (Portal). next_scene leer = es gibt noch kein Folgelevel:
## Dann startet das Spiel mit frischem Spielstand wieder bei Level 1.
func level_completed(player: Node3D = null, next_scene: String = "", delay: float = 2.0) -> void:
	if _transitioning:
		return
	_transitioning = true
	_info_label.hide()
	_freeze(player)

	score += LEVEL_SCORE
	score_changed.emit(score)
	_update_hud()
	var time_text := _record_level_time()

	var index := current_level_index()
	if index >= 0 and index + 1 < LEVELS.size():
		unlock_level(LEVELS[index + 1].id)
		# Normaler Weg nach Level 2: die Flasche liegt auf dem Podest, nicht als Fallback.
		if index + 1 >= 2 and not has_bottle:
			_skip_debug_bottle = true

	var has_next := next_scene != "" and ResourceLoader.exists(next_scene)
	if not has_next or first_hint("level_complete"):
		_show_message(("Level geschafft!" if has_next else "Level geschafft!\nWeitere Level folgen …") + time_text)
	else:
		_show_message(time_text.strip_edges())
	await get_tree().create_timer(delay).timeout

	clear_checkpoint()
	if has_next:
		_level_start_coins = coins
		_level_start_score = score
		# Spielstand gleich auf das neue Level: "Weiterspielen" beginnt dort, nicht im alten.
		var next_index := _level_index_for_scene(next_scene)
		if next_index >= 0:
			_capture_level_start(LEVELS[next_index].id, false)
			save_game()
		else:
			# Abschluss ohne Folgelevel (z. B. Ende von Akt 2): freigeschaltetes Level sichern.
			if index >= 0 and index + 1 >= LEVELS.size():
				set_flag("game_completed")
			save_game()
		_level_start_id = ""   # das nächste Level merkt sich beim Laden seinen Anfang
		get_tree().change_scene_to_file(next_scene)
	else:
		reset()
		get_tree().change_scene_to_file(FIRST_LEVEL)

	_show_message("")
	_transitioning = false


## Lädt das Level hinter einem schwarzen Bild neu (oder wechselt zu `scene_path`).
## Das Bild bleibt, bis Spieler und Kamera am Checkpoint stehen und der Federarm der
## Kamera einmal gerechnet hat, und blendet dann aus. So sieht man beim Neustart
## nie den ersten Frame, in dem die Kamera noch im Kopf des Spielers steckt.
## Bild sofort schwarz werden lassen, noch bevor das Level neu lädt (z. B. im Treibsand).
func fade_to_black(time: float) -> void:
	if _transitioning:
		return   # Tod oder Levelwechsel läuft schon und kümmert sich selbst um das Bild
	if _blackout_tween != null:
		_blackout_tween.kill()
	_blackout.color.a = 0.0
	_blackout.visible = true
	_blackout_tween = create_tween()
	_blackout_tween.tween_property(_blackout, "color:a", 1.0, time)


func _reload_behind_black(scene_path: String = "") -> void:
	if _blackout_tween != null:
		_blackout_tween.kill()
	_blackout.color.a = 1.0
	_blackout.visible = true
	if scene_path == "":
		get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file(scene_path)
	_fade_in_after_reload()


func _fade_in_after_reload() -> void:
	# Szenenwechsel passiert am Ende des Frames; danach ein paar Physik-Ticks,
	# damit der SpringArm3D die Kamera an ihren Platz hinter dem Spieler setzt.
	await get_tree().process_frame
	for i in BLACKOUT_PHYSICS_FRAMES:
		await get_tree().physics_frame
	await get_tree().process_frame
	_blackout_tween = create_tween()
	_blackout_tween.tween_property(_blackout, "color:a", 0.0, BLACKOUT_FADE_TIME)
	_blackout_tween.tween_callback(func() -> void: _blackout.visible = false)


func _freeze(player: Node3D) -> void:
	if player == null or not is_instance_valid(player):
		return
	player.set_physics_process(false)
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO


# ---------- HUD ----------

func _build_hud() -> void:
	# Schwarzbild beim Neustart nach einem Tod: unter dem HUD, damit Leben und
	# Meldungen wie "Game Over" sichtbar bleiben.
	var black_layer := CanvasLayer.new()
	black_layer.name = "Blackout"
	black_layer.layer = 9
	add_child(black_layer)
	_blackout = ColorRect.new()
	_blackout.color = Color.BLACK
	_blackout.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blackout.visible = false
	black_layer.add_child(_blackout)

	var layer := CanvasLayer.new()
	hud_layer = layer
	layer.name = "HUD"
	layer.layer = 10
	add_child(layer)

	_hud_label = Label.new()
	_hud_label.position = Vector2(24, 16)
	_hud_label.add_theme_font_size_override("font_size", 28)
	_hud_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud_label.add_theme_constant_override("outline_size", 8)
	layer.add_child(_hud_label)

	_status_label = Label.new()
	_status_label.position = Vector2(24, 54)
	_status_label.add_theme_font_size_override("font_size", 24)
	_status_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.6))
	_status_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_status_label.add_theme_constant_override("outline_size", 8)
	layer.add_child(_status_label)

	# Entdeckungsanzeige: oben in der Mitte, nur sichtbar, solange eine Wache etwas bemerkt
	var detection_box := VBoxContainer.new()
	detection_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	detection_box.position = Vector2(-160, 20)
	detection_box.custom_minimum_size = Vector2(320, 0)
	detection_box.visible = false
	layer.add_child(detection_box)
	var detection_title := Label.new()
	detection_title.text = "Entdeckung"
	detection_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detection_title.add_theme_font_size_override("font_size", 22)
	detection_title.add_theme_color_override("font_outline_color", Color.BLACK)
	detection_title.add_theme_constant_override("outline_size", 8)
	detection_box.add_child(detection_title)
	_detection_bar = ProgressBar.new()
	_detection_bar.max_value = 1.0
	_detection_bar.step = 0.0
	_detection_bar.show_percentage = false
	_detection_bar.custom_minimum_size = Vector2(320, 18)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.3, 0.15)
	fill.set_corner_radius_all(4)
	_detection_bar.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.55)
	back.set_corner_radius_all(4)
	_detection_bar.add_theme_stylebox_override("background", back)
	detection_box.add_child(_detection_bar)

	_message_label = Label.new()
	_message_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.offset_left = 48
	_message_label.offset_right = -48
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message_label.add_theme_font_size_override("font_size", 64)
	_message_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_message_label.add_theme_constant_override("outline_size", 14)
	_message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_message_label)

	# Kurze Infos bleiben getrennt von Interaktionen und zeitkritischen Warnungen.
	_info_label = Label.new()
	_info_label.name = "Info"
	_info_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_info_label.offset_left = 48
	_info_label.offset_right = -48
	_info_label.offset_top = -126
	_info_label.offset_bottom = -30
	_info_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_info_label.add_theme_font_size_override("font_size", 23)
	_info_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_info_label.add_theme_constant_override("outline_size", 6)
	_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_label.hide()
	layer.add_child(_info_label)
	_info_timer = Timer.new()
	_info_timer.one_shot = true
	_info_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	_info_timer.timeout.connect(_info_label.hide)
	add_child(_info_timer)

	_bottle_box = HBoxContainer.new()
	var corner := _bottle_box
	corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	corner.offset_left = -210
	corner.offset_top = 14
	corner.offset_right = -18
	corner.offset_bottom = 72
	corner.alignment = BoxContainer.ALIGNMENT_END
	corner.add_theme_constant_override("separation", 8)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(corner)
	_bottle_icon = BottleIcon.new()
	_bottle_icon.custom_minimum_size = Vector2(26, 44)
	_bottle_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_child(_bottle_icon)
	_bottle_label = Label.new()
	_bottle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bottle_label.add_theme_font_size_override("font_size", 18)
	_bottle_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_bottle_label.add_theme_constant_override("outline_size", 6)
	_bottle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_child(_bottle_label)

	_torch_box = HBoxContainer.new()
	_torch_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_torch_box.offset_left = -210
	_torch_box.offset_top = 78
	_torch_box.offset_right = -18
	_torch_box.offset_bottom = 136
	_torch_box.alignment = BoxContainer.ALIGNMENT_END
	_torch_box.add_theme_constant_override("separation", 8)
	_torch_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_torch_box)
	_torch_icon = TorchIcon.new()
	_torch_icon.custom_minimum_size = Vector2(26, 44)
	_torch_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_torch_box.add_child(_torch_icon)
	_torch_label = Label.new()
	_torch_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_torch_label.add_theme_font_size_override("font_size", 18)
	_torch_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_torch_label.add_theme_constant_override("outline_size", 6)
	_torch_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_torch_box.add_child(_torch_label)

	# Schlinge (ab Level 3), Dynamit (Level 5) und Eispickel (Level 6) unter der Fackel.
	_sling_box = _item_box(layer, SlingIcon.new(), Color(0.95, 0.85, 0.55))
	_sling_label = _sling_box.get_child(1) as Label
	_dynamite_box = _item_box(layer, DynamiteIcon.new(), Color(1.0, 0.55, 0.45))
	_dynamite_label = _dynamite_box.get_child(1) as Label
	_ice_axe_box = _item_box(layer, IceAxeIcon.new(), Color(0.7, 0.9, 1.0))
	_ice_axe_label = _ice_axe_box.get_child(1) as Label
	_shield_box = _item_box(layer, ShieldIcon.new(), Color(0.95, 0.75, 0.5))
	_shield_label = _shield_box.get_child(1) as Label
	_mask_box = _item_box(layer, GasMaskIcon.new(), Color(0.7, 0.95, 0.6))
	_mask_label = _mask_box.get_child(1) as Label
	_boots_box = _item_box(layer, LavaBootsIcon.new(), Color(1.0, 0.62, 0.3))
	_boots_label = _boots_box.get_child(1) as Label
	_seal_box = _item_box(layer, SealIcon.new(), Color(1.0, 0.82, 0.4))
	_seal_label = _seal_box.get_child(1) as Label


## Goldene Scheibe mit Strahlen (Sonnensiegel in Level 8).
class SealIcon extends Control:
	func _draw() -> void:
		var c := Vector2(13, 24)
		for i in 8:
			var ray := Vector2.from_angle(TAU * i / 8)
			draw_line(c + ray * 8.0, c + ray * 13.0, Color(0.95, 0.7, 0.2), 3.0)
		draw_circle(c, 8.0, Color(0.95, 0.7, 0.2))
		draw_circle(c, 4.0, Color(0.55, 0.32, 0.08))


## Schwarzer Stiefel mit glühender Sohle (Lavaschuhe).
class LavaBootsIcon extends Control:
	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([Vector2(6, 10), Vector2(15, 10), Vector2(15, 24),
			Vector2(24, 28), Vector2(24, 33), Vector2(5, 33)]), Color(0.2, 0.17, 0.18))
		draw_rect(Rect2(4, 33, 21, 4), Color(1.0, 0.45, 0.08))
		draw_line(Vector2(7, 16), Vector2(14, 20), Color(1.0, 0.55, 0.12), 1.5)


## Lederne Gasmaske mit zwei Gläsern und Filter (Gasmasken-Anzeige).
class GasMaskIcon extends Control:
	func _draw() -> void:
		var leather := Color(0.38, 0.24, 0.14)
		draw_colored_polygon(PackedVector2Array([Vector2(4, 12), Vector2(22, 12), Vector2(24, 26),
			Vector2(18, 36), Vector2(8, 36), Vector2(2, 26)]), leather)
		for x in [8.5, 17.5]:
			draw_circle(Vector2(x, 20), 4.2, Color(0.75, 0.6, 0.3))
			draw_circle(Vector2(x, 20), 3.0, Color(0.55, 0.75, 0.75))
		draw_circle(Vector2(13, 35), 5.0, Color(0.35, 0.4, 0.3))
		draw_circle(Vector2(13, 35), 3.0, Color(0.2, 0.22, 0.18))


## Rundes Holzschild mit bemaltem Rand und Buckel (Schild-Anzeige).
class ShieldIcon extends Control:
	func _draw() -> void:
		var c := Vector2(13, 24)
		draw_circle(c, 12.0, Color(0.32, 0.18, 0.08))
		draw_circle(c, 10.0, Color(0.62, 0.4, 0.2))
		draw_arc(c, 7.0, 0.0, TAU, 24, Color(0.15, 0.45, 0.4), 2.0)
		draw_circle(c, 3.0, Color(0.78, 0.66, 0.42))


## Eine Zeile rechts oben: Symbol und zweizeiliger Text. Lage setzt _update_item_hud().
func _item_box(layer: CanvasLayer, icon: Control, color: Color) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.offset_left = -210
	box.offset_right = -18
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN   # lange Tastennamen wachsen nach links, nicht aus dem Bild
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.visible = false
	layer.add_child(box)
	icon.custom_minimum_size = Vector2(26, 44)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon)
	var label := Label.new()
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(label)
	return box


func _update_hud() -> void:
	if _hud_label:
		_hud_label.text = "Leben: %d    Münzen: %d    Punkte: %d" % [maxi(lives, 0), coins, score]
	_update_bottle_hud()
	_update_torch_hud()
	_update_item_hud()


## Schlinge, Dynamit und Eispickel: sichtbar, sobald man sie hat; rücken unter Flasche und
## Fackel nach oben. Schlinge und Dynamit hält man zum Zielen, den Pickel drückt man je Zug.
func _update_item_hud() -> void:
	if _sling_box == null or _dynamite_box == null or _ice_axe_box == null or _shield_box == null or _mask_box == null or _boots_box == null or _seal_box == null:
		return
	var top := 142.0
	for entry in [[_sling_box, _sling_label, "sling", "Schlinge", "halten"],
			[_dynamite_box, _dynamite_label, "dynamite", "Dynamit", "halten"],
			[_ice_axe_box, _ice_axe_label, "ice_axe", "Eispickel", "drücken"],
			[_shield_box, _shield_label, SHIELD_ITEM, "Schild", "halten"],
			[_mask_box, _mask_label, GAS_MASK_ITEM, "Gasmaske", "auf / ab"],
			[_boots_box, _boots_label, LAVA_BOOTS_ITEM, "Lavaschuhe", ""]]:
		var box: HBoxContainer = entry[0]
		box.visible = has_item(entry[2])
		if not box.visible:
			continue
		var how: String = entry[4]
		if entry[2] == "ice_axe" and has_item(SPIN_ITEM):
			how = "/ VIERECK halten: Wirbel" if using_gamepad else "/ halten: Wirbel"
		var key: String = {SHIELD_ITEM: "block", GAS_MASK_ITEM: "gas_mask"}.get(entry[2], entry[2])
		(entry[1] as Label).text = "%s\n%s %s" % [entry[3], action_label(key), how]
		box.offset_top = top
		box.offset_bottom = top + 58.0
		top += 64.0
	# Level 8: wie viele der drei Sonnensiegel schon gefunden sind
	var index := current_level_index()
	_seal_box.visible = index >= 0 and LEVELS[index].id == "level_8"
	if _seal_box.visible:
		var found := CITY_SEALS.filter(func(flag: String) -> bool: return has_flag(flag)).size()
		_seal_label.text = "Sonnensiegel\n%d von %d" % [found, CITY_SEALS.size()]
		_seal_box.offset_top = top
		_seal_box.offset_bottom = top + 58.0


func _on_node_added(node: Node) -> void:
	if node.scene_file_path == "":
		return
	call_deferred("_consider_debug_bottle")


## Was man beim normalen Durchspielen ab einem Level dabeihat: [Item, Level, in dem man es
## bekommt]. Startet man ein späteres Level direkt (Editor, F6), wird es nachgereicht.
## Gekaufte Extras (Pickel-Wirbel beim Schamanen) und Rätselteile fehlen hier mit Absicht.
const LEVEL_GEAR := [
	["sling", "level_3"],
	[SHIELD_ITEM, "green_path"],
	[GAS_MASK_ITEM, "peaceful_village"],
	[SUPER_JUMP_ITEM, "sulfur_gorge"],
	["dynamite", "level_5"],
	["mine_map", "level_5"],
	["ice_axe", "level_6"],
	[LAVA_BOOTS_ITEM, "level_7"],
]
## Levels, in denen die nachgereichte Fackel gleich brennt (dunkel unter der Erde).
const DARK_LEVELS := ["level_5", "switch_chamber"]
## Die Szene, für die die Ausrüstung schon nachgereicht wurde (einmal pro geladenem Level,
## sonst kämen verbrauchte Items wie das Dynamit mitten im Level zurück).
var _gear_scene_id := 0


## Ein Level direkt öffnen (Editor F6, ohne Portal): das Buch und die Ausrüstung der Level
## davor nachreichen, damit das Level so spielbar ist wie beim Durchspielen.
## Flasche ab Level 3 (nach einem echten Levelabschluss ohne Fund bleibt sie weg), Buch nach
## Level 1, Fackel nach Level 4, Items laut LEVEL_GEAR. Solange James die Ausrüstung in der
## Schaltkammer weggesperrt hat, wird nichts nachgereicht.
## Merkt sich außerdem den Checkpoint am Levelanfang, wenn ein neues Level geladen ist.
func _consider_debug_bottle() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var index := -1
	for i in LEVELS.size():
		if LEVELS[i].scene == scene.scene_file_path:
			index = i
			break
	if index >= 0 and scene.get_instance_id() != _gear_scene_id and stashed_gear.is_empty():
		_gear_scene_id = scene.get_instance_id()
		_grant_level_gear(index)
	if index >= 0 and LEVELS[index].id != _level_start_id:
		_capture_level_start(LEVELS[index].id)


func _grant_level_gear(index: int) -> void:
	var changed := false
	if index > level_index("level_1") and not has_flag("book_found"):
		set_flag("book_found")
	if index >= 2 and not has_bottle and not _skip_debug_bottle:
		grant_bottle()
	if index > level_index("level_4") and not has_torch:
		grant_torch(LEVELS[index].id in DARK_LEVELS)
	for entry in LEVEL_GEAR:
		if index > level_index(entry[1]) and not has_item(entry[0]):
			items[entry[0]] = 1
			changed = true
	if changed:
		items_changed.emit(items)
		_update_item_hud()


func _update_bottle_hud() -> void:
	if _bottle_box:
		_bottle_box.visible = has_bottle
	if not has_bottle:
		return
	if _bottle_icon:
		_bottle_icon.full = bottle_full
		_bottle_icon.queue_redraw()
	if _bottle_label:
		var fill := "leer"
		if bottle_charges >= 2:
			fill = "%d Schlucke" % bottle_charges
		elif bottle_full:
			fill = "voll"
		_bottle_label.text = "Flasche: %s\n%s" % [fill, action_label("use_item")]
		_bottle_label.add_theme_color_override(
			"font_color", Color(0.65, 0.88, 1.0) if bottle_full else Color(0.82, 0.82, 0.82))


func _update_torch_hud() -> void:
	if _torch_box:
		_torch_box.visible = has_torch
	if not has_torch:
		return
	var lit := is_torch_lit()
	if _torch_icon:
		_torch_icon.lit = lit
		_torch_icon.queue_redraw()
	if _torch_label:
		var state := "an" if lit else "aus"
		_torch_label.text = "Fackel: %s\n%s" % [state, action_label("torch")]
		_torch_label.add_theme_color_override(
			"font_color", Color(1.0, 0.72, 0.35) if lit else Color(0.82, 0.82, 0.82))


## Zeigt einen Hinweis in der Bildschirmmitte ("" blendet ihn aus).
func show_message(text: String) -> void:
	_flash_id += 1
	if not _transitioning:
		_show_message(text)


## Gilt über Respawns und Levelwechsel hinweg, bis ein neues Spiel beginnt.
func first_hint(key: String) -> bool:
	if key.is_empty() or _seen_hints.has(key):
		return false
	_seen_hints[key] = true
	return true


func flash_message(text: String, duration: float = 2.0) -> void:
	if _transitioning or not first_hint(text):
		return
	_info_label.text = text
	_info_label.show()
	_info_timer.start(maxf(duration, VoiceOver.play_message(text) + 0.3))


## Zeitkritische Signale und Dialoge müssen auch nach einem Fehlversuch lesbar bleiben.
func flash_event(text: String, duration: float = 2.0) -> void:
	show_message(text)
	var id := _flash_id
	await get_tree().create_timer(maxf(duration, VoiceOver.play_message(text) + 0.3)).timeout
	# nur ausblenden, wenn inzwischen kein anderer Hinweis kam
	if id == _flash_id:
		show_message("")


## In diesen Leveln stehen Hinweise und Zurufe unten, nicht in der Bildmitte (Paul, 23.12.).
## Game Over und "Level geschafft" bleiben groß in der Mitte.
const BOTTOM_MESSAGE_LEVELS := ["switch_chamber", "cave_factory", "level_7", "level_8", "level_9"]


func _place_message_label() -> void:
	var index := current_level_index()
	var bottom: bool = not _transitioning and index >= 0 and LEVELS[index].id in BOTTOM_MESSAGE_LEVELS
	if bottom:
		_message_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_message_label.offset_top = -190
		_message_label.offset_bottom = -72
		_message_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_message_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	else:
		_message_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		_message_label.offset_top = 0
		_message_label.offset_bottom = 0
		_message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message_label.offset_left = 48
	_message_label.offset_right = -48


func _show_message(text: String) -> void:
	if _message_label:
		_place_message_label()
		var long_message := text.length() > 28
		_message_label.add_theme_font_size_override("font_size", (32 if long_message else 64) if _transitioning else 26)
		_message_label.add_theme_constant_override("outline_size", (8 if long_message else 14) if _transitioning else 7)
		_message_label.text = text


## Kleine Flasche oben rechts: Leder und Korken wie die prozedurale Flasche, Wasser nur wenn voll.
class BottleIcon extends Control:
	var full := true

	func _draw() -> void:
		var leather := Color(0.45, 0.27, 0.13)
		var cork := Color(0.78, 0.62, 0.4)
		var water := Color(0.28, 0.62, 0.9)
		draw_rect(Rect2(9, 2, 8, 5), cork)
		draw_rect(Rect2(10, 6, 6, 6), leather)
		draw_rect(Rect2(5, 12, 16, 28), leather)
		if full:
			draw_rect(Rect2(7, 24, 12, 14), water)
		else:
			draw_rect(Rect2(7, 32, 12, 6), Color(0.25, 0.25, 0.25, 0.55))


## Astgabel mit Lederband (Schlingen-Anzeige).
class SlingIcon extends Control:
	func _draw() -> void:
		var wood := Color(0.55, 0.36, 0.18)
		draw_line(Vector2(13, 42), Vector2(13, 24), wood, 4.0)
		draw_line(Vector2(13, 25), Vector2(5, 8), wood, 3.5)
		draw_line(Vector2(13, 25), Vector2(21, 8), wood, 3.5)
		draw_line(Vector2(5, 9), Vector2(13, 18), Color(0.35, 0.22, 0.12), 2.0)
		draw_line(Vector2(21, 9), Vector2(13, 18), Color(0.35, 0.22, 0.12), 2.0)
		draw_circle(Vector2(13, 18), 2.5, Color(0.6, 0.58, 0.55))


## Drei rote Stangen mit Lunte (Dynamit-Anzeige).
class DynamiteIcon extends Control:
	func _draw() -> void:
		var paper := Color(0.75, 0.14, 0.1)
		draw_rect(Rect2(4, 16, 6, 24), paper)
		draw_rect(Rect2(10, 14, 6, 26), paper.lightened(0.1))
		draw_rect(Rect2(16, 16, 6, 24), paper)
		draw_rect(Rect2(3, 26, 20, 3), Color(0.62, 0.5, 0.32))
		draw_line(Vector2(13, 14), Vector2(17, 5), Color(0.78, 0.66, 0.42), 2.0)
		draw_circle(Vector2(17.5, 4.5), 2.2, Color(1.0, 0.75, 0.3))


## Eispickel: Holzstiel, Stahlkopf mit Haue und Schaufel.
class IceAxeIcon extends Control:
	func _draw() -> void:
		var wood := Color(0.5, 0.33, 0.17)
		var steel := Color(0.72, 0.76, 0.8)
		draw_line(Vector2(15, 42), Vector2(12, 8), wood, 3.5)
		draw_line(Vector2(15, 42), Vector2(16, 37), steel, 3.0)
		draw_colored_polygon(PackedVector2Array([Vector2(12, 6), Vector2(24, 9), Vector2(20, 16), Vector2(19, 11), Vector2(12, 10)]), steel)
		draw_colored_polygon(PackedVector2Array([Vector2(12, 6), Vector2(12, 10), Vector2(3, 10), Vector2(3, 6)]), steel.darkened(0.15))


## Kleine Fackel unter der Flasche: Holzstiel, Flamme nur wenn sie brennt.
class TorchIcon extends Control:
	var lit := true

	func _draw() -> void:
		var wood := Color(0.45, 0.27, 0.13)
		var wrap := Color(0.3, 0.22, 0.15)
		draw_rect(Rect2(10, 18, 6, 24), wood)
		draw_rect(Rect2(8, 14, 10, 7), wrap)
		if lit:
			draw_colored_polygon(PackedVector2Array([Vector2(13, 1), Vector2(20, 11), Vector2(17, 15), Vector2(9, 15), Vector2(6, 11)]), Color(1.0, 0.55, 0.15))
			draw_colored_polygon(PackedVector2Array([Vector2(13, 6), Vector2(16, 12), Vector2(13, 15), Vector2(10, 12)]), Color(1.0, 0.88, 0.45))
		else:
			draw_rect(Rect2(9, 11, 8, 3), Color(0.25, 0.25, 0.25, 0.7))
