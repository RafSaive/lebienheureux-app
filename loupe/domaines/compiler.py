#!/usr/bin/env python3
"""Fabrique ../annuaire.js à partir d'organismes.txt (marques, choisies à la main) et de connus.txt (longue traîne vérifiée).
Usage : python3 compiler.py"""
import re, os
D = os.path.dirname(os.path.abspath(__file__)) + '/'
def propre(n): return re.sub(r'\s+', ' ', n.replace('|', ' ').replace(';', ',').replace('\u2014', '-').replace('&&', '&').replace('<', '').replace('>', '').replace('[', '').replace(']', '')).strip()
org, vus = [], set()
for l in open(D + 'organismes.txt', encoding='utf8'):
    if l.startswith('#') or '|' not in l: continue
    n, d, m = [x.strip() for x in l.rstrip('\n').split('|')]
    d = [x for x in d.split() if x not in vus]
    if not d: continue
    vus.update(d); org.append(propre(n) + '|' + ' '.join(d) + ('|' + m if m else ''))
par = {}
if os.path.exists(D + 'connus.txt'):
    for l in open(D + 'connus.txt', encoding='utf8'):
        d, n = l.rstrip('\n').split('|')[:2]
        if d in vus: continue
        vus.add(d); par.setdefault(propre(n)[:60].strip(), []).append(d)
# « .be » est sous-entendu : « liege » vaut « liege.be »
con = [n + '|' + ' '.join(re.sub(r'^([^.]+)\.be$', r'\1', x) for x in d) for n, d in sorted(par.items())]
def js(s): return "'" + s.replace('\\', '\\\\').replace("'", "\\'").replace('&', '\\x26') + "'"
open(D + '../annuaire.js', 'w', encoding='utf8').write('/* Fabriqué par domaines/compiler.py : ne pas modifier à la main. */\nvar ORGANISMES = ' + js(';'.join(org)) + ';\nvar CONNUS = ' + js(';'.join(con)) + ';\n')
print(len(org), 'organismes,', len(con), 'connus,', len(vus), 'domaines,', os.path.getsize(D + '../annuaire.js') // 1024, 'Ko')
