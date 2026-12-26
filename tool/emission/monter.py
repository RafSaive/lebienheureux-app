#!/usr/bin/env python3
"""Monte l'édition lue : ouverture, transitions, articles, fin.

    python3 tool/emission/monter.py tool/emission/2026-12-26.json \\
        --voix DOSSIER --articles DOSSIER --sortie DOSSIER

- `--voix` contient les textes du conducteur lus par Estelle : `accueil-1.wav`,
  `accueil-2.wav`…, `sujet-4982.wav`…, `fin-1.wav`… ;
- `--articles` contient les lectures des articles : `article-4982.m4a`.

Trois fichiers sortent :
- `edition-DATE.m4a`, l'émission entière ;
- `liaisons-DATE.m4a`, l'accueil, les transitions et la fin seulement, avec
  `liaisons-DATE.txt` qui dit où commence chacun : l'app les intercale entre
  les lectures déjà en ligne ;
- `apercu-DATE.m4a`, l'ouverture, toutes les transitions et la fin, avec
  quelques secondes d'article de part et d'autre.

Rien ne reste en mémoire plus longtemps qu'un article : le Mac a 8 Go.
"""

import argparse
import json
import shutil
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np
import pyloudnorm

import habillage
from habillage import HZ

VOLUME = -16.0  # LUFS, le niveau habituel d'une émission parlée
SOUS_LA_VOIX = 10 ** (-15 / 20)  # la musique se fait oublier quand on parle


# Le Mac a afconvert d'origine ; ailleurs, ffmpeg fait la même chose.
AFCONVERT = shutil.which("afconvert")


def _lancer(*args):
    subprocess.run([str(a) for a in args], capture_output=True, check=True)


def lire(chemin):
    with tempfile.TemporaryDirectory() as d:
        copie = Path(d) / "son.wav"
        if AFCONVERT:
            _lancer(AFCONVERT, "-f", "WAVE", "-d", f"LEI16@{HZ}", "-c", 1,
                    chemin, copie)
        else:
            _lancer("ffmpeg", "-y", "-i", chemin, "-ac", 1, "-ar", HZ, copie)
        with wave.open(str(copie)) as w:
            brut = w.readframes(w.getnframes())
    return np.frombuffer(brut, dtype="<i2").astype(np.float32) / 32768


def encoder(entree, sortie, debit=64000):
    if AFCONVERT:
        _lancer(AFCONVERT, "-f", "m4af", "-d", "aac", "-b", debit, "-q", 127,
                entree, sortie)
    else:
        _lancer("ffmpeg", "-y", "-i", entree, "-c:a", "aac", "-b:a", debit,
                "-movflags", "+faststart", sortie)


def silence(secondes):
    return np.zeros(int(secondes * HZ), dtype=np.float32)


def rogner(son, marge=0.06):
    """Enlève les blancs du début et de la fin : le rythme se règle ici."""
    pas = HZ // 100
    n = len(son) // pas
    if n == 0:
        return son
    force = np.sqrt(np.mean(son[: n * pas].reshape(n, pas) ** 2, axis=1))
    plein = np.flatnonzero(force > 0.004)
    if len(plein) == 0:
        raise SystemExit("Un enregistrement est vide.")
    debut = max(0, int(plein[0] * pas - marge * HZ))
    fin = min(len(son), int((plein[-1] + 1) * pas + 2 * marge * HZ))
    return son[debut:fin]


def arrondir(son, seuil=0.6, plafond=0.8):
    """Au-dessus du seuil, le son s'arrondit au lieu de saturer."""
    fort = np.abs(son) > seuil
    reste = plafond - seuil
    son[fort] = np.sign(son[fort]) * (
        seuil + reste * np.tanh((np.abs(son[fort]) - seuil) / reste)
    )
    return son


def niveler(son):
    """Tout le monde parle à la même hauteur."""
    mesure = pyloudnorm.Meter(HZ).integrated_loudness(son)
    return son * np.float32(10 ** ((VOLUME - mesure) / 20))


def enchainer(sons, blanc):
    morceaux = []
    for i, s in enumerate(sons):
        if i:
            morceaux.append(silence(blanc))
        morceaux.append(s)
    return np.concatenate(morceaux)


def ouvrir(voix):
    """La phrase musicale, puis la voix, la musique baissée dessous."""
    son = habillage.ouverture(len(voix) / HZ)
    debut = int(habillage.ENTREE * HZ)
    fin = debut + len(voix)
    niveau = np.interp(
        np.arange(len(son)),
        [debut - 0.5 * HZ, debut + 0.1 * HZ, fin, fin + 0.9 * HZ],
        [1.0, SOUS_LA_VOIX, SOUS_LA_VOIX, 0.8],
    ).astype(np.float32)
    son = son * niveau
    son[debut:fin] += voix
    return rogner(son)


def fermer(voix):
    musique = habillage.fin() * 0.8
    recouvre = int(0.5 * HZ)
    son = np.zeros(len(voix) + len(musique) - recouvre, dtype=np.float32)
    son[: len(voix)] = voix
    son[len(voix) - recouvre :] += musique
    return son


def liaison(sujet, dossier):
    voix = niveler(rogner(lire(dossier / f"sujet-{sujet['article']}.wav")))
    if not sujet.get("virgule"):
        return voix
    return np.concatenate([habillage.virgule() * 0.7, voix])


def article(numero, dossier):
    return niveler(rogner(lire(dossier / f"article-{numero}.m4a")))


def fondre(son, entree=0.0, sortie=0.0):
    son = son.copy()
    if entree:
        n = int(entree * HZ)
        son[:n] *= np.linspace(0, 1, n, dtype=np.float32)
    if sortie:
        n = int(sortie * HZ)
        son[-n:] *= np.linspace(1, 0, n, dtype=np.float32)
    return son


class Bande:
    """Une bande qui s'écrit au fur et à mesure sur le disque."""

    def __init__(self, chemin):
        self.chemin = chemin
        self._fichier = wave.open(str(chemin), "wb")
        self._fichier.setnchannels(1)
        self._fichier.setsampwidth(2)
        self._fichier.setframerate(HZ)
        self._longueur = 0

    @property
    def temps(self):
        return self._longueur / HZ

    def poser(self, *sons):
        for s in sons:
            self._fichier.writeframes(
                (arrondir(s.copy()) * 32767).astype("<i2").tobytes()
            )
            self._longueur += len(s)

    def finir(self, sortie):
        self._fichier.close()
        encoder(self.chemin, sortie)
        self.chemin.unlink()


def monter(conducteur, voix, articles, sortie):
    date = conducteur["edition"]
    sujets = conducteur["sujets"]
    sortie.mkdir(parents=True, exist_ok=True)
    edition = Bande(sortie / "edition.wav")
    apercu = Bande(sortie / "apercu.wav")
    liaisons = Bande(sortie / "liaisons.wav")
    chapitres, reperes = [], []

    def lier(nom, son):
        # Un blanc de garde : un lecteur ne se place pas toujours au millième.
        liaisons.poser(silence(0.5))
        debut = liaisons.temps
        liaisons.poser(son)
        reperes.append((nom, debut, liaisons.temps))
        liaisons.poser(silence(0.5))

    def textes(nom, blanc):
        n = len(conducteur[nom])
        return enchainer(
            [niveler(rogner(lire(voix / f"{nom}-{i}.wav"))) for i in range(1, n + 1)],
            blanc,
        )

    accueil = ouvrir(textes("accueil", 0.55))
    chapitres.append((0.0, "Ouverture"))
    edition.poser(accueil, silence(0.5))
    apercu.poser(accueil, silence(0.5))
    lier("accueil", accueil)

    for i, sujet in enumerate(sujets):
        texte = liaison(sujet, voix)
        lu = article(sujet["article"], articles)
        chapitres.append((edition.temps, sujet["chapitre"]))
        edition.poser(texte, silence(0.65), lu, silence(0.9))
        apercu.poser(texte, silence(0.65), fondre(lu[: 7 * HZ], sortie=1.2),
                     silence(0.35))
        if i + 1 < len(sujets):
            apercu.poser(fondre(lu[-5 * HZ :], entree=0.8), silence(0.9))
        lier(str(sujet["article"]), texte)
        print(f"{sujet['chapitre']} : {len(lu) / HZ:.0f} s", flush=True)

    adieu = fermer(textes("fin", 0.5))
    chapitres.append((edition.temps, "Fin"))
    edition.poser(adieu)
    apercu.poser(adieu)
    lier("fin", adieu)

    duree = edition.temps
    edition.finir(sortie / f"edition-{date}.m4a")
    apercu.finir(sortie / f"apercu-{date}.m4a")
    liaisons.finir(sortie / f"liaisons-{date}.m4a")
    (sortie / f"liaisons-{date}.txt").write_text(
        f"Édition lue : {date}. "
        + ", ".join(f"{n} {a:.2f}-{b:.2f}" for n, a, b in reperes)
        + ". Voix de synthèse : Estelle (Kyutai, CC BY 4.0).\n",
        encoding="utf-8",
    )
    print(f"Durée : {int(duree // 60)} min {duree % 60:02.0f} s")
    for t, nom in chapitres:
        print(f"{int(t // 60):3d}:{t % 60:02.0f}  {nom}")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("conducteur", type=Path)
    p.add_argument("--voix", type=Path, required=True)
    p.add_argument("--articles", type=Path, required=True)
    p.add_argument("--sortie", type=Path, required=True)
    a = p.parse_args()
    monter(json.loads(a.conducteur.read_text(encoding="utf-8")),
           a.voix, a.articles, a.sortie)
