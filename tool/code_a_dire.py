#!/usr/bin/env python3
"""Remplace ce qui ne se dit pas : commandes, chemins, adresses à rallonge.

Même règle que l'app (lib/ecoute/code_a_dire.dart). Les deux suivent les
exemples de test/code_a_dire.json :

    python3 tool/code_a_dire.py --verifier test/code_a_dire.json
"""

import html
import json
import re
import sys

LIGNES = "<p>Les lignes à recopier sont dans l’article.</p>"
ENCORE = "<p>À recopier depuis l’article.</p>"

_bloc = re.compile(
    r"<h[1-6]\b|<pre\b([^>]*)>(.*?)</pre>|"
    # Un paragraphe ou une puce qui n'est qu'une commande.
    r"<(p|li)\b[^>]*>\s*<code\b[^>]*>([^<]*)</code>\s*[.;:]?\s*</\3>",
    re.S,
)
_code = re.compile(r"((?:[\w’'-]+ ?(?:: ?)?)?)<code\b[^>]*>(.*?)</code>", re.S)
_balise = re.compile(r"<[^>]*>")

SIGNES = {
    "#": "dièse",
    ":": "deux-points",
    "/": "barre oblique",
    "\\": "barre oblique inverse",
    "_": "tiret bas",
    "-": "tiret",
    "*": "astérisque",
    "@": "arobase",
    ".": "point",
    "|": "barre verticale",
    "~": "tilde",
    "&": "et commercial",
    "$": "dollar",
}

# Le mot qui précède annonce déjà la chose : on ne la nomme pas deux fois.
FEMININS = "adresse|branche|clé|commande|erreur|instruction|ligne|option|valeur|variable"
MASCULINS = (
    "chemin|code|dépôt|dossier|fichier|nom|paquet|paramètre|port|processus|réglage|"
    "répertoire|script|serveur|site"
)
_annonce = re.compile(rf"(?:.*[’'])?(?:({FEMININS})|{MASCULINS})(s?)", re.I | re.S)

# « saisissez /dev/net/tun » : là, le dernier morceau ne suffit pas.
_a_taper = re.compile(
    r"(?:tapez|saisissez|entrez|ouvrez|indiquez|collez|copiez|(?:re)?cherchez)", re.I
)

_commande = re.compile(
    r"(?:sudo|apt|apt-get|dpkg|dnf|pacman|yay|snap|flatpak|brew|winget|choco|scoop|"
    r"npm|npx|pnpm|bun|pip|pipx|uv|uvx|cargo|go|docker|podman|kubectl|git|gh|"
    r"curl|wget|ssh|scp|rsync|dig|nslookup|ping|traceroute|netstat|ss|ip|"
    r"systemctl|journalctl|service|chmod|chown|cp|mv|rm|ls|cd|cat|grep|tail|"
    r"echo|export|nano|vim|bash|start|robocopy|python3?|node|ollama|adb|fastboot|"
    r"defaults|powershell|pwsh|reg|sfc|dism|chkdsk|diskutil|softwareupdate)\s"
)
_adresse = re.compile(r"[a-z][a-z0-9+.-]*://([^/\s:?#]+)(/?)(.*)", re.S | re.I)
_domaine = re.compile(r"\.(?:be|eu|fr|com|org|net|io|app|dev|gov|works)$")
_plage = re.compile(r"(\d+(?:\.(?:\d+|x)){2,3})/(\d+)")


def _nom(t):
    """Un nom court, tel qu'il se dit."""
    t = re.sub(r"^(?:--?|:)(?=\w)|:$|\(\)$", "", t)
    t = re.sub(r"_|(?<=\w):(?=\w)", " ", t)
    t = re.sub(r"\*", "astérisque", t)
    t = re.sub(r"^\.(?=\w)", "point ", t)
    if _domaine.search(t) or "@" in t:
        return t
    return re.sub(r"(?<=\w)\.(?=[^\W\d]{2})", " point ", t)


def _rallonge(t):
    """Un identifiant que personne ne lirait à voix haute."""
    return (
        t.count("_") > 1
        or len(t) > 28
        or len(re.findall(r"\.(?=[^\W\d])", t)) > 2
        or (t.count("-", 1) > 1 and re.search(r"\d", t))
        or re.fullmatch(r"0x[0-9a-fA-F]{5,}", t)
    )


def _dire(t, avant):
    """Ce qu'on dit à la place, et son genre ; sans genre, on le lit."""
    if t in SIGNES:
        return SIGNES[t], None
    m = _adresse.fullmatch(t)
    if m:
        seul = not m[3] and "." in m[1] and not re.search(r"\.[xyz]\b|_", m[1])
        return (_nom(m[1]), None) if seul else ("adresse", "e")
    if _plage.fullmatch(t):
        return _plage.sub(r"\1, barre oblique, \2", t), None
    if not re.search(r"\w", t) or re.search(r"[{}\[\];]|^\$\(", t):
        return "code", ""
    if _commande.match(t) or re.search(r"\s--?\w|[|<>`]|&&|\$\(", t):
        return "commande", "e"
    if re.search(r"\w ?= ?\S", t):
        return "réglage", ""
    if "@" in t:
        return t, None
    if re.search(r"[/\\]", t) and " " not in t:
        morceaux = [x for x in re.split(r"[/\\]", t) if x]
        if _a_taper.fullmatch(avant) or not morceaux:
            return ("chemin" if re.match(r"[~.%]*[/\\]|\w:", t) else "nom"), ""
        # Un dossier se dit en entier, un fichier par son nom.
        dits = morceaux[:3] if t[-1] in "/\\" and len(morceaux) < 4 else morceaux[-1:]
        if any(_rallonge(x) or not re.fullmatch(r"[\w.-]+", x) for x in dits):
            return "nom", ""
        return " ".join(_nom(x) for x in dits), None
    if " " not in t and _rallonge(t):
        return "nom", ""
    return _nom(t), None


def _remplacer(m):
    avant, dit = m[1], html.unescape(_balise.sub("", m[2])).strip()
    if not dit:
        return avant
    mot = re.sub(r"[ :]+$", "", avant)
    nom, genre = _dire(dit, mot)
    if genre is None:
        return avant + html.escape(nom, quote=False)
    annonce = _annonce.fullmatch(mot)
    if annonce:
        return f"{mot} indiqué{'e' if annonce[1] else ''}{annonce[2]} dans l’article"
    suite = f"{nom} indiqué{genre} dans l’article"
    if mot.lower() == "ouvrez" and nom == "commande":
        avant = "Lancez " if mot[0].isupper() else "lancez "
    article = "l’" if nom[0] in "aeiou" else ("la " if genre else "le ")
    bas = mot.lower()
    if bas in ("un", "une"):
        remplace = ("une " if genre else "un ") + suite
    elif bas in ("le", "la"):
        remplace = article + suite
    elif bas in ("du", "de"):
        remplace = ("du " if article == "le " else "de " + article) + suite
    elif bas in ("au", "à"):
        remplace = ("au " if article == "le " else "à " + article) + suite
    else:
        return avant + article + suite
    return remplace[0].upper() + remplace[1:] if mot[0].isupper() else remplace


# « l'adresse indiquée dans l'article ou l'adresse indiquée dans l'article »
_deux_fois = re.compile(
    r"((\w+?)s? (indiquée?)s? dans l’article)"
    r"(?:(?:,| ou| et|, puis) (?:l’|la |le )\2 \3 dans l’article)+"
)


def code_a_dire(source):
    """Le même HTML, où chaque commande est remplacée par ce qu'on en dit."""
    annonces, etape = 0, False

    def bloc(m):
        """Une seule annonce par étape, donc entre deux intertitres."""
        nonlocal annonces, etape
        if m[0].startswith("<h"):
            etape = False
            return m[0]
        if m[3] and _dire(html.unescape(m[4]).strip(), "")[1] is None:
            return m[0]
        if not m[3] and "code" not in m[1] and "<code" not in m[2]:
            return f"<p>{m[2]}</p>"
        if etape:
            return ""
        etape = True
        annonces += 1
        return LIGNES if annonces == 1 else ENCORE

    source = _code.sub(_remplacer, _bloc.sub(bloc, source))
    return _deux_fois.sub(r"\1", source)


_url = re.compile(
    r"(?<![\w@/])(?:https?://)?(?:www\.)?"
    r"((?:[\w-]+\.)+(?:be|eu|com|org|net|gov|fr|io|app|dev))(/[^\s,;)»]*)?(?!\w)"
)


def adresses(texte):
    """« lebienheureux.be/une » : le nom, puis un mot court, jamais plus."""

    def une(m):
        suite = (m[2] or "").rstrip(".!?…")
        point = (m[2] or "")[len(suite) :]
        mot = suite.strip("/")
        if re.fullmatch(r"[a-zà-ÿ-]{2,14}", mot):
            return f"{m[1]}, barre oblique, {mot}{point}"
        return m[1] + point

    return _url.sub(une, texte)


if __name__ == "__main__":
    if sys.argv[1:2] == ["--verifier"]:
        cas = json.load(open(sys.argv[2], encoding="utf-8"))
        rates = 0
        for c in cas:
            dit = adresses(c["texte"]) if "texte" in c else code_a_dire(c["html"])
            if dit != c["dit"]:
                rates += 1
                print("ATTENDU", c["dit"], "\nOBTENU ", dit, "\n")
        sys.exit(f"{rates} exemple(s) sur {len(cas)} à revoir" if rates else 0)
    print(code_a_dire(sys.stdin.read()))
