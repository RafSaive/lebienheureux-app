#!/usr/bin/env python3
"""Garde d'une liste de domaines ceux dont le site répond ET porte le nom attendu.
resultat.tsv (visites du 28 décembre 2026) + wd-domaines.txt (Wikidata) -> connus.txt, et la liste des refus."""
import re, unicodedata, collections, os, sys
D = os.path.dirname(os.path.abspath(__file__)) + '/'
def sans(s): return unicodedata.normalize('NFD', s.lower().replace('œ', 'oe').replace('æ', 'ae').replace('ß', 'ss')).encode('ascii', 'ignore').decode()
def plat(s): return re.sub(r'[^a-z0-9]', '', sans(s))
def base(h):
    p = h.split('.'); n = 3 if re.search(r'\.(co|com|org|ac|gov|net)\.[a-z]{2}$', h) else 2
    return '.'.join(p[-n:])
LOUCHE = re.compile(r"for sale|a vendre|te koop|zu verkaufen|koop (dit|deze)|domain (name|is|for|has|parking|not)|domein(naam)?\b.*(koop|geregistreerd|gereserveerd|beschikbaar)|(nom de )?domaine .*(vendre|reserve|enregistre|disponible|expire)|parked|parking page|sedo|dovendi|dan\.com|afternic|hugedomains|undeveloped|casino|\bbet(ting|s)?\b|gokken|gokkast|\bslots?\b|togel|poker|viagra|cialis|porn|escort|coming soon|under construction|en construction|in opbouw|onder constructie|index of /|welcome to nginx|apache2? .*(default|test) page|default (web )?(site|page)|it works|placeholder|website (is )?(expired|suspended|offline)|account suspended|suspendu|combell|one\.com|hosted by|ispconfig|plesk|cpanel|just another wordpress|hello world|bitcoin|crypto|loan|credit rapide|paris sportif|site not found|page not found|404|buy (this )?domain|replica|cbd\b|vape", re.I)
VIDES = set('van von the les des der den het een voor aux sur sous dans avec and und for pour of vzw asbl aisbl nv sa srl bv sprl belgium belgique belgie belgian belge belgisch brussels bruxelles brussel vlaanderen wallonie centre center centrum club association vereniging federation federatie group groupe groep museum musee koninklijke royal royale saint sint sainte notre dame school ecole institute institut instituut international national nationaal commune gemeente stad ville district police zone'.split())
R = {}
for l in open(D + 'resultat.tsv', encoding='utf8'):
    c = l.rstrip('\n').split('\t'); c += [''] * (10 - len(c)); R[c[0]] = c
def juge(dom, nom):
    c = R.get(dom)
    if not c: return 'non contrôlé'
    if c[1] != 'ok': return 'muet'
    texte = ' '.join(c[4:10])
    if LOUCHE.search(sans(' '.join(c[4:7]))): return 'louche'
    fin = base(c[3]) if c[3] else dom
    t = plat(texte); n = plat(nom)
    mots = [w for w in re.split(r'[^a-z0-9]+', sans(nom)) if len(w) > 2 and w not in VIDES]
    tete = plat(dom.rsplit('.', 1)[0])
    sigle = ''.join(w[0] for w in re.split(r'[^a-z0-9]+', sans(nom)) if w and w not in ('de', 'du', 'des', 'la', 'le', 'les', 'l', 'd', 'et', 'en', 'van', 'voor', 'the', 'of', 'and', 'het'))
    # le nom, ou les mots qui le distinguent, figurent sur la page
    if n and n in t: r = 'nom'
    elif mots and all(w in t for w in mots): r = 'mots'
    elif mots and any(len(w) > 4 and w in t for w in mots): r = 'mot'
    # à défaut, le domaine est lui-même le nom, et la page le répète
    elif len(tete) > 3 and tete in t and (tete in n or n in tete or (len(sigle) > 2 and sigle in tete)): r = 'domaine'
    else: r = ''
    if fin != dom:
        # la visite finit ailleurs : on ne garde que si ce nouveau domaine ressemble à l'ancien, ou porte tout le nom
        f = plat(fin.rsplit('.', 1)[0])
        if not (f in tete or tete in f or r in ('nom', 'mots')): return 'ailleurs ' + fin
    if r: return 'ok ' + r
    if c[2][:1] not in '23': return 'bloqué ' + c[2]
    return 'autre'
if __name__ == '__main__':
    compte = collections.Counter(); garde = []; refus = []
    for l in open(D + 'wd-domaines.txt', encoding='utf8'):
        d, n, s, ty = l.rstrip('\n').split('|')
        v = juge(d, n); compte[v.split()[0] + (' ' + v.split()[1] if v.startswith('ok') else '')] += 1
        (garde if v.startswith('ok') else refus).append((d, n, v, s, ty, R.get(d, [''] * 10)[4][:70]))
    print(compte)
    open(D + 'gardes.txt', 'w', encoding='utf8').write('\n'.join('|'.join(x) for x in garde))
    open(D + 'refus.txt', 'w', encoding='utf8').write('\n'.join('|'.join(x) for x in refus))
