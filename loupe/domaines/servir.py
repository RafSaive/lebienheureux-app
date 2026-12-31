#!/usr/bin/env python3
"""Rend UN fichier lisible sur cette machine seulement (127.0.0.1), pendant 30 minutes, puis s'arrête.
Usage : python3 -I servir.py resultat.tsv"""
import sys, threading
from http.server import BaseHTTPRequestHandler, HTTPServer
donnees = open(sys.argv[1], 'rb').read()
class R(BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200); self.send_header('Content-Type', 'text/plain; charset=utf-8'); self.send_header('Content-Length', str(len(donnees))); self.end_headers(); self.wfile.write(donnees)
    def log_message(self, *a): pass
s = HTTPServer(('127.0.0.1', 8377), R)
threading.Timer(1800, s.shutdown).start()
s.serve_forever()
