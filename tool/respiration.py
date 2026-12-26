#!/usr/bin/env python3
"""Fait respirer les longues phrases avant de les donner à Estelle.

Même règle que l'app (lib/ecoute/respiration.dart). Les deux suivent les
exemples de test/respiration.json :

    python3 tool/respiration.py --verifier test/respiration.json
"""

import json
import re
import sys

PHRASE_LONGUE = 22  # au-delà, une phrase peut être coupée en deux
SOUFFLE = 12  # mots dits d'affilée, sans pause

_mot = re.compile(r"[\w’'-]+")
_fin_de_phrase = re.compile(r"(?<=[.!?…]) (?=[A-ZÀ-ÖØ-Þ«\d])")
_coupure = re.compile(r", (et|mais|puis|or|donc) (?=\w)")
_sans_pause = re.compile(r"[^,;:.!?…()«»]+")

# Là où l'on reprend son souffle le plus naturellement.
_fort = re.compile(
    r" (?=(?:"
    r"avant (?:de |d[’']|qu)|après (?:avoir|être|qu|le |la |les |un |une )|"
    r"parce qu|alors qu|tandis qu|lorsqu|puisqu|ainsi qu|plutôt qu|afin d|"
    r"pendant |depuis |malgré (?!tout)|selon (?!le(?:quel|squel)|laquelle)|"
    r"jusqu[’']?(?:au|en) |jusqu[’']aux |jusqu[’']à ce qu|au lieu d|grâce (?:à|au)|"
    r"à partir d|quand (?!même)|dont |qui |"
    r"(?:sans|pour) (?!votre|notre|autre|quatre)\w+(?:er|ir|re) |"
    r"en (?!avant)\w+ant ))"
)
# « la commande indiquée dans l’article » se dit d'une traite.
_faible = re.compile(r" (?=dans (?!l[’']article))")

# Un groupe glissé entre le sujet et son verbe se referme avant le verbe.
_verbe = re.compile(
    r" (?=(?:a|ont|est|sont|avait|avaient|était|étaient|sera|seront|fait|font|"
    r"peut|peuvent|pourrait|pourraient|doit|doivent|devrait|devraient|va|vont) \w)"
)

_subordonnee = re.compile(r"(?<!\w)(?:qu[ei’']|dont|où|si|quand|lorsqu)")

# Des mots qu'on ne sépare pas de ce qui les suit.
_lies = set(
    "le la les l un une des du de d à au aux en et ou ni ce cet cette ces celui "
    "celle ceux celles là cas moment jour plus moins pas très si aussi bien même "
    "juste peu tout tous toutes que qu qui ne n se s il elle ils elles on y "
    "dès non est sont était sur sous avec pour sans chez par vers "
    "entre dans comme mais car or donc deux trois quatre cinq dont où me te lui "
    "leur nous vous "
    # Des verbes qui appellent « dans » : « entrer dans », « tenir dans ».
    "entrent entrer entré entrés tient tiennent tenir arrive arrivent arriver "
    "arrivé met mettent mettre mis mise passe passent passer passé tombe tombent "
    "tomber tombé reste restent rester resté vit vivent vivre enferme enferment "
    "range rangent ranger rangé glisse glissent intègre intègrent intégré "
    "installe installé installée cache cachent caché figure figurent".split()
)


def _nombre(texte):
    return len(_mot.findall(texte))


def _dernier(texte):
    """Le dernier mot, sans ce qui s'y élide : « qu'ils » donne « ils »."""
    mots = _mot.findall(texte)
    return re.split(r"[’']", mots[-1].lower())[-1] if mots else ""


def _a_son_verbe(texte):
    """Le verbe principal est déjà passé ; « qui a », « dont est » ne comptent pas."""
    return any(
        _dernier(texte[: m.start()]) not in ("qui", "dont", "où")
        for m in _verbe.finditer(texte)
    )


def _plus_central(motif, texte, mini_avant, mini_apres):
    choix = None
    for m in motif.finditer(texte):
        avant, apres = texte[: m.start()], texte[m.end() :]
        a, b = _nombre(avant), _nombre(apres)
        if a < mini_avant or b < mini_apres or _dernier(avant) in _lies:
            continue
        if choix is None or abs(a - b) < choix[0]:
            choix = (abs(a - b), avant, apres, m)
    return choix


def _souffler(texte):
    if _nombre(texte) <= SOUFFLE:
        return texte
    choix = _plus_central(_fort, texte, 5, 3)
    if choix:
        return f"{_souffler(choix[1])}, {_souffler(choix[2])}"
    choix = _plus_central(_faible, texte, 5, 5)
    if not choix:
        return texte
    avant, apres = choix[1], choix[2]
    if not _a_son_verbe(avant):
        verbe = _plus_central(_verbe, apres, 4, 2)
        # « que votre NAS est concerné » : ce sujet-là reste avec son verbe.
        if verbe and not _subordonnee.search(verbe[1]):
            return f"{avant}, {verbe[1]}, {_souffler(verbe[2])}"
    return f"{_souffler(avant)}, {_souffler(apres)}"


def _phrase(phrase):
    if _nombre(phrase) > PHRASE_LONGUE:
        choix = _plus_central(_coupure, phrase, 8, 8)
        if choix:
            liaison = choix[3].group(1).capitalize()
            return f"{_phrase(choix[1] + '.')} {_phrase(liaison + ' ' + choix[2])}"
    return _sans_pause.sub(lambda m: _souffler(m.group(0)), phrase)


def respirer(texte):
    """Le même texte, avec les pauses d'un présentateur."""
    return " ".join(_phrase(p) for p in _fin_de_phrase.split(texte))


if __name__ == "__main__":
    if sys.argv[1:2] == ["--verifier"]:
        cas = json.load(open(sys.argv[2], encoding="utf-8"))
        rates = [c for c in cas if respirer(c["ecrit"]) != c["dit"]]
        for c in rates:
            print("ATTENDU", c["dit"], "\nOBTENU ", respirer(c["ecrit"]), "\n")
        sys.exit(f"{len(rates)} exemple(s) sur {len(cas)} à revoir" if rates else 0)
    for ligne in sys.stdin:
        print(respirer(ligne.rstrip("\n")))
