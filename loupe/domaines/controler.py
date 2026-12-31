#!/usr/bin/env python3
"""Contrôle des domaines de la loupe anti-arnaque : une seule visite de la page d'accueil de chaque site.
Usage : python3 -I controler.py liste.txt resultat.tsv
Lit un domaine par ligne (ce qui suit « | » est ignoré). N'écrit que resultat.tsv. N'envoie rien d'autre que la requête."""
import sys, ssl, gzip, zlib, re, html, socket, threading, time
import http.client
from urllib.parse import urljoin, urlparse
from concurrent.futures import ThreadPoolExecutor, as_completed

UA = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.1 Safari/605.1.15'
MAX = 70000
ctx = ssl.create_default_context()

def une(url):
    p = urlparse(url)
    port = p.port or (443 if p.scheme == 'https' else 80)
    cert = {}
    if p.scheme == 'https':
        c = http.client.HTTPSConnection(p.hostname, port, timeout=12, context=ctx)
    else:
        c = http.client.HTTPConnection(p.hostname, port, timeout=12)
    try:
        c.request('GET', (p.path or '/') + ('?' + p.query if p.query else ''), headers={'User-Agent': UA, 'Accept': 'text/html,*/*;q=0.8', 'Accept-Language': 'fr-BE,fr;q=0.9,nl;q=0.7,en;q=0.5', 'Accept-Encoding': 'gzip', 'Connection': 'close'})
        if p.scheme == 'https':
            cert = c.sock.getpeercert() or {}
        r = c.getresponse()
        loc = r.getheader('Location')
        corps = b'' if (r.status in (301, 302, 303, 307, 308) and loc) else r.read(MAX)
        if r.getheader('Content-Encoding', '') == 'gzip' and corps:
            try: corps = zlib.decompressobj(31).decompress(corps, 400000)
            except Exception: pass
        cs = re.search(r'charset=["\']?([\w-]+)', r.getheader('Content-Type', '') + ' ' + corps[:2000].decode('latin-1'))
        try: t = corps.decode(cs.group(1) if cs else 'utf-8', 'replace')
        except LookupError: t = corps.decode('utf-8', 'replace')
        return r.status, loc, t, cert
    finally:
        c.close()

def propre(s): return re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', s or ''))).replace('\t', ' ').strip()[:220]
def meta(t, nom):
    m = re.search(r'<meta[^>]+(?:property|name)=["\']' + nom + r'["\'][^>]*>', t, re.I)
    if not m: return ''
    m = re.search(r'content=(["\'])(.*?)\1', m.group(0), re.I | re.S)
    return propre(m.group(2)) if m else ''

def visite(dom):
    dernier = ''
    for depart in ('https://www.' + dom + '/', 'https://' + dom + '/', 'http://www.' + dom + '/', 'http://' + dom + '/'):
        url = depart; org = ''
        try:
            for _ in range(8):
                st, loc, t, cert = une(url)
                if cert:
                    for bloc in cert.get('subject', ()):
                        for k, v in bloc:
                            if k == 'organizationName': org = v
                if loc and st in (301, 302, 303, 307, 308):
                    url = urljoin(url, loc); continue
                m = re.search(r'<meta[^>]+http-equiv=["\']?refresh["\']?[^>]*url=([^"\'>\s]+)', t, re.I)
                if m and len(t) < 3000:
                    url = urljoin(url, html.unescape(m.group(1))); continue
                break
            titre = re.search(r'<title[^>]*>(.*?)</title>', t, re.I | re.S)
            copie = re.search(r'(?:©|&copy;|copyright)(.{0,120})', t, re.I | re.S)
            return [dom, 'ok', str(st), urlparse(url).hostname or '', propre(titre.group(1)) if titre else '', meta(t, 'og:site_name'), meta(t, 'og:title')[:120], propre(org), propre(copie.group(1))[:80] if copie else '', meta(t, 'description')[:120]]
        except Exception as e:
            dernier = type(e).__name__ + ' ' + str(e)[:80].replace('\t', ' ').replace('\n', ' ')
            if isinstance(e, socket.gaierror) and depart.startswith('https://' + dom): break
    try: socket.getaddrinfo(dom, 443); dns = 'dns'
    except Exception: dns = 'absent'
    return [dom, dns, '', '', '', '', '', '', '', dernier]

def main():
    liste = [l.split('|')[0].strip() for l in open(sys.argv[1], encoding='utf8')]
    liste = list(dict.fromkeys(d for d in liste if d))
    t0 = time.time(); fait = 0; verrou = threading.Lock()
    with open(sys.argv[2], 'w', encoding='utf8') as f, ThreadPoolExecutor(48) as ex:
        for fu in as_completed([ex.submit(visite, d) for d in liste]):
            with verrou:
                f.write('\t'.join(fu.result()) + '\n'); fait += 1
                if fait % 500 == 0: f.flush(); print(fait, 'sur', len(liste), round(time.time() - t0), 's', flush=True)
    print('fini', fait, round(time.time() - t0), 's')

main()
