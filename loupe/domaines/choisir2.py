#!/usr/bin/env python3
"""Assemble connus.txt : Wikidata vérifié (gardes + organismes publics relus à la main) et sites belges très visités (crux-be.txt)."""
import re, collections, valider as v
from valider import D, R, juge, base, plat, sans, LOUCHE
for l in open(D + 'resultat-2.tsv', encoding='utf8'):
    c = l.rstrip('\n').split('\t'); c += [''] * (10 - len(c)); R[c[0]] = c
src = open(D + 'trier.py', encoding='utf8').read(); ns = {}; exec(src[src.index('G={'):src.index('T={')], ns)
PUBLIC = {t for k in ('commune', 'police', 'secours', 'hopital', 'public') for t in ns['G'][k].split()}
PASPUBLIC = set('efn.be ziekeren.be heuppraktijk.be avn.be publifin.be fefb.be vik.be ewea.org leru.org agentschapmdk.be sada.be zwijndrecht.be cesw.be mscenter.be toerismebaarle.com flemish-ai-academy.be cremabru.be'.split())
AJOUT = 'azturnhout.be beauvallon.be mslux.be dela.be beaumont.be butgenbach.be ham-sur-heure-nalinnes.be marche.be marchin.be sport-adeps.be mc.be cm.be'.split()
ERREUR = re.compile(r'origin dns error|dns resolution error|error \d{3}|ssl handshake|web server is|unknown host|not installed|non installe|cname cross|iis windows|identification$|erreur|onderhoud|parkpage|site en construction', re.I)
connus = {}; refus = []
for l in open(D + 'wd-domaines.txt', encoding='utf8'):
    d, n, s, ty = l.rstrip('\n').split('|'); c = R.get(d); j = juge(d, n); t = set(ty.split(','))
    titre = sans(' '.join(c[4:7])) if c else ''
    if d in AJOUT: connus[d] = n; continue
    if t & PUBLIC and d not in PASPUBLIC and not LOUCHE.search(titre) and (j[:2] == 'ok' or j == 'autre' or j.startswith(('ailleurs', 'bloqué 403', 'bloqué 429', 'bloqué 401', 'bloqué 503'))): connus[d] = n; continue
    if ERREUR.search(titre): refus.append((d, n, 'erreur')); continue
    if j in ('ok nom', 'ok mots') and (c[2][:1] in '23' or c[2] in ('403', '429')): connus[d] = n
    elif j in ('ok mot', 'ok domaine') and c[2][:1] in '23': connus[d] = n if j == 'ok mot' else ''
    elif j == 'autre' and len(plat(d.rsplit('.', 1)[0])) > 3 and plat(d.rsplit('.', 1)[0]) in plat(' '.join(c[4:10])): connus[d] = ''
    else: refus.append((d, n, j))
wd = len(connus)
# Les sites belges les plus visités : ni jeux d'argent, ni charme, ni piratage, ni domaines repris.
SALE = re.compile(r"\bsex|sexe?\b|xxx|porn|porno|nude|erotic|erotiek|erotique|escort|milf|\bgay\b|swing|libertin|coquin|massage|dating|rencontre|casino|dice|\bbet\b|betting|wedden|gokk|poker|bingo|lotto (online|resultats)|jackpot|slots?\b|turf|streaming|\bstream|watch (online|free|anime)|anime|torrent|warez|mp3|iptv|manga|film complet|films? gratuit|voir film|download|telecharger|converter|convertisseur|crypto|bitcoin|forex|trading|kansspel|jeux de hasard|\bapk\b|crack|vape|cbd|replica|zoekertjes voor volwassenen|18\+|adult|\beros|flirt|diziler|youtube views|abonnes instagram|followers", re.I)
MOTS = re.compile(r"sex|porn|xxx|escort|casino|dice|bet|gok|poker|bingo|slot|redlight|quartier-rouge|nude|tube|69|anime|manga|movie|film|stream|torrent|iptv|mp3|turf|ladbrokes|unibet|starcasino|luck|jackpot|royale?slot|vivastreet|swing|dating|kuku|bithumen|audiobookbay|hentai|cam4|erot|massage|apk|crack|wallpaper", re.I)
OUBLIES = set('beterbed.be druglijn.be king-jouet.be treatwell.be laurastar.be cyrillus.be sodastream.be supersaas.be salonkee.lu cashconverters.be isabel.be iccbxl.be'.split())
# Listes publiques de domaines signalés : Google Safe Browsing et arnaques à la vente.
SIGNALES = set(open(D + 'signales.txt', encoding='utf8').read().split())
connus = {d: n for d, n in connus.items() if d not in SIGNALES}
nets, sales, morts = [], [], []
for l in open(D + 'crux-be.txt', encoding='utf8'):
    d, r = l.split('|'); c = R.get(d)
    if d in connus: continue
    if not c or c[1] != 'ok': morts.append(d); continue
    titre = sans(' '.join([c[4], c[5], c[6], c[9]]))
    if d in SIGNALES or (MOTS.search(d) or SALE.search(titre)) and d not in OUBLIES: sales.append(d); continue
    if LOUCHE.search(titre) or ERREUR.search(titre): morts.append(d); continue
    if base(c[3]) != d and not (plat(base(c[3]).rsplit('.', 1)[0]) in plat(d) or plat(d.rsplit('.', 1)[0]) in plat(c[3])): morts.append(d + '>' + base(c[3])); continue
    if c[2][:1] not in '23' and c[2] not in ('403', '429'): morts.append(d); continue
    nets.append((d, c[4]))
for d, t in nets: connus.setdefault(d, '')
open(D + 'connus.txt', 'w', encoding='utf8').write('\n'.join(d + '|' + n for d, n in sorted(connus.items())))
if __name__ == '__main__':
    print('Wikidata', wd, 'refusés', len(refus), '; très visités', len(nets), 'écartés', len(sales), 'muets ou repris', len(morts))
    print('ÉCARTÉS', ' '.join(sales)[:3500]); print('REPRIS', ' '.join(morts)[:3000])
    import random; print('GARDÉS', ' | '.join(f'{a}={b[:34]}' for a, b in random.Random(3).sample(nets, 130)))
