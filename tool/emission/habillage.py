"""La musique de l'édition lue : ouverture, virgule entre deux cahiers, fin.

Tout est calculé ici, note par note : aucun son repris ailleurs, donc aucun
droit à demander. L'ouverture reste en suspens sur une note qui attend une
suite ; la fin est la même phrase, qui retombe enfin sur ses pattes.

    python3 tool/emission/habillage.py DOSSIER   # écrit les trois sons en WAV
"""

import sys
import wave
from pathlib import Path

import numpy as np

HZ = 44100
NOIRE = 60 / 92  # tempo de promenade


def _note(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def _temps(duree):
    return np.arange(int(duree * HZ), dtype=np.float32) / HZ


def _attaque(t, secondes):
    return np.minimum(t / secondes, 1)


def marimba(midi, force=1.0):
    t = _temps(1.6)
    f = _note(midi)
    son = (
        np.sin(2 * np.pi * f * t) * np.exp(-t / 0.42)
        + 0.22 * np.sin(2 * np.pi * f * 3.98 * t) * np.exp(-t / 0.09)
        + 0.05 * np.sin(2 * np.pi * f * 9.3 * t) * np.exp(-t / 0.03)
    )
    return force * son * _attaque(t, 0.002)


def piano_doux(midi, duree=3.0, force=1.0):
    """Un piano électrique feutré : le timbre se referme en s'éteignant."""
    t = _temps(duree)
    f = _note(midi)
    brillance = 0.9 * np.exp(-t / 0.5) + 0.12
    son = np.sin(2 * np.pi * f * t + brillance * np.sin(2 * np.pi * f * t))
    tremblement = 1 + 0.06 * np.sin(2 * np.pi * 4.6 * t)
    chute = np.minimum((duree - t) / 0.25, 1)
    return force * son * np.exp(-t / 1.5) * tremblement * _attaque(t, 0.012) * chute


def basse(midi, force=1.0):
    t = _temps(1.2)
    f = _note(midi)
    son = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t)
    return force * son * np.exp(-t / 0.45) * _attaque(t, 0.008)


def balai(force=1.0):
    t = _temps(0.09)
    bruit = np.diff(np.random.default_rng(7).standard_normal(len(t) + 1))
    return force * bruit.astype(np.float32) * np.exp(-t / 0.022) * _attaque(t, 0.004)


def _poser(piste, son, debut):
    i = int(debut * HZ)
    fin = min(i + len(son), len(piste))
    if fin > i:
        piste[i:fin] += son[: fin - i]


def _piece(son, dose=0.16):
    """La même petite pièce autour de tous les instruments."""
    t = _temps(0.9)
    bruit = np.random.default_rng(3).standard_normal(len(t))
    echo = np.convolve(bruit, np.ones(9) / 9, mode="same") * np.exp(-t / 0.2)
    echo /= np.sqrt(np.sum(echo**2))
    n = 1 << int(np.ceil(np.log2(len(son) + len(echo))))
    mouille = np.fft.irfft(np.fft.rfft(son, n) * np.fft.rfft(echo, n), n)
    return son + dose * mouille[: len(son)]


# Ré majeur, avec des accords qui ne concluent jamais tout à fait.
_ACCORDS = [
    (38, (57, 61, 64, 66)),  # ré, neuvième majeure
    (43, (59, 62, 64, 69)),  # sol, sixte et neuvième
    (40, (55, 59, 62, 66)),  # mi mineur, neuvième
    (45, (55, 59, 62, 64)),  # la, suspendu
]
_PHRASE = [(0, 69), (0.5, 71), (1, 74), (1.5, 78), (2.5, 76)]


def _accompagner(piste, depuis, mesures, force):
    for m in range(mesures):
        debut = depuis + m * 4 * NOIRE
        grave, notes = _ACCORDS[m % len(_ACCORDS)]
        for n in notes:
            _poser(piste, piano_doux(n, 4 * NOIRE, 0.16 * force), debut)
        _poser(piste, basse(grave, 0.5 * force), debut)
        _poser(piste, basse(grave, 0.3 * force), debut + 2.5 * NOIRE)
        for temps in (1, 3):
            _poser(piste, balai(0.05 * force), debut + temps * NOIRE)


ENTREE = 6 * NOIRE  # la voix arrive quand la phrase s'est posée


def ouverture(duree_voix):
    """La phrase d'ouverture, puis un tapis discret sous la voix."""
    mesure = 4 * NOIRE
    mesures = int(np.ceil((ENTREE + duree_voix) / mesure))
    piste = np.zeros(int((mesures * mesure + 3.5) * HZ), dtype=np.float32)
    _accompagner(piste, 0, mesures, 1.0)
    for temps, midi in _PHRASE:
        _poser(piste, marimba(midi, 0.55), temps * NOIRE)
    # Un dernier accord, sans la note qui conclurait.
    fin = mesures * mesure
    for n in _ACCORDS[3][1]:
        _poser(piste, piano_doux(n, 3.2, 0.16), fin)
    _poser(piste, marimba(76, 0.4), fin)
    return _egaliser(_piece(piste))


def virgule():
    """Entre deux cahiers : trois notes, une demi-seconde d'air."""
    piste = np.zeros(int(2.4 * HZ), dtype=np.float32)
    for temps, midi in [(0, 74), (0.5, 78), (1, 76)]:
        _poser(piste, marimba(midi, 0.5), temps * NOIRE * 0.8)
    for n in (55, 59, 62):
        _poser(piste, piano_doux(n, 2.2, 0.15), 0)
    return _egaliser(_piece(piste))


def fin():
    """La phrase d'ouverture, et cette fois elle conclut."""
    piste = np.zeros(int(6.5 * HZ), dtype=np.float32)
    grave, notes = _ACCORDS[3]
    for n in notes:
        _poser(piste, piano_doux(n, 3 * NOIRE, 0.16), 0)
    _poser(piste, basse(grave, 0.5), 0)
    for temps, midi in [(0, 69), (0.5, 71), (1, 74), (1.5, 76), (2.5, 74)]:
        _poser(piste, marimba(midi, 0.55), temps * NOIRE)
    for n in (57, 61, 64, 66, 74):
        _poser(piste, piano_doux(n, 4.5, 0.15), 2.5 * NOIRE)
    _poser(piste, basse(38, 0.6), 2.5 * NOIRE)
    return _egaliser(_piece(piste))


def _egaliser(son):
    son = np.asarray(son, dtype=np.float32)
    return son * (0.5 / np.max(np.abs(son)))


def ecrire(chemin, son):
    with wave.open(str(chemin), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(HZ)
        w.writeframes((np.clip(son, -1, 1) * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    dossier = Path(sys.argv[1])
    dossier.mkdir(parents=True, exist_ok=True)
    ecrire(dossier / "ouverture.wav", ouverture(20))
    ecrire(dossier / "virgule.wav", virgule())
    ecrire(dossier / "fin.wav", fin())
