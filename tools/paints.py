import re, sys
src = r"C:\gta 6\vodka-win64\mods\Kerosene\vehicle_parts.txt"
BAD = re.compile(r"(?i)\b(bumper|exhaust|roof|spoiler|rim|wing|skirt|splitter|hood|bonnet|grille|mirror|door|fender|plate|tyre|tire|wheel|light|lamp|stripe|livery|wrap|sticker|decal|interior|seat|cage|rack|bar|bars|engine|brake|turbo|suspension|transmission|armou?r|horn|window|tint|trim|preset|config|layout|build|damaged|damage|wear|respray|boat|cargo|propset|mud|dirt|rust|rusty|overlay|steps?|guard|handguard|charm|frame|antenna|aerial|stock|custom|carbon|chrome|track|racer|mystery|paint job|sizing|spacing|height|offset|size|tow|number|banner|sign|route|flag|logo|badge|emblem|tag|tags|mount|box|bed|tank|vent|scoop|diffuser|canard|louvre|louver|panel|cover|intake|filter|pipe|pipes|bash|bag|bags|cab|camper|ladder|winch|snorkel|spotlights?|condensation|ribbons|stripes|outline|inverted|leather|fabric|cloth|velour|alcantara|swatch|material|colormatch|colorway|option|options|induction|nitrous|weight|drivetrain|tracker|key|keys|default|none|removal|remove|standard|basic|elite|street|sport|race|racing|drift|tuner|off-road|offroad|lowrider|hot rod|retro|modern|classic|vintage|twin|dual|triple|quad|side|front|rear|left|right|upper|lower|top|bottom|full|half|wide|narrow|large|small|plain|dry)\b")
out = []
seen = set()
for line in open(src, encoding="utf-8", errors="replace"):
    if not line.startswith("P|"):
        continue
    _, h, name = line.rstrip("\n").split("|", 2)
    name = name.strip()
    if not name or re.search(r"\d", name) or len(name) > 22 or len(name.split()) > 3:
        continue
    if BAD.search(name) or not re.fullmatch(r"[A-Za-z' \-&]+", name):
        continue
    key = name.lower()
    out.append((int(h, 16), name))
print(len(out), file=sys.stderr)
with open(sys.argv[1], "w", encoding="utf-8", newline="\n") as f:
    f.write("-- Made by tools\\paints.py from Kerosene's catalog of GTA VI 1.0.2.1 parts: names that may be paints.\n")
    f.write("-- The app keeps only those the game itself calls purchasable paint (VEHICLE::_GET_PURCHASABLE_PAINT_RGB).\n")
    f.write("return {\n")
    for h, n in out:
        f.write('    { 0x%08X, "%s" },\n' % (h, n.replace('"', "'")))
    f.write("}\n")
