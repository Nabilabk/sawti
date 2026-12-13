"""Crée les sons du coin musique et les mascottes animées (Lottie).

Lancer depuis la racine du projet :

    python tool/make_sensory_assets.py

Tout est calculé ici (aucun fichier téléchargé) :
- assets/sounds/{xylo,piano,flute}/*.wav : les 8 notes (do à do) de chaque
  instrument, sons doux (volume plafonné à 50 %) ;
- assets/sounds/percussion/*.wav : tambour, tambourin, maracas, triangle ;
- assets/animations/mascotte_*.json : chat, ours et lapin, qui respirent
  doucement et clignent des yeux.
"""

import json
import math
import os
import random
import struct
import wave

RATE = 22050


def _write_wav(path, samples):
    with wave.open(path, "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(
            b"".join(
                struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767))
                for s in samples
            )
        )


def _xylo_note(freq, seconds=0.9, level=0.5):
    """Lame de bois : fondamentale, 4e harmonique brève, déclin rapide."""
    n = int(RATE * seconds)
    attack = int(RATE * 0.004)
    samples = []
    for i in range(n):
        t = i / RATE
        env = math.exp(-t * 5.5)
        if i < attack:
            env *= i / attack
        tone = (
            math.sin(2 * math.pi * freq * t)
            + 0.35 * math.exp(-t * 18) * math.sin(2 * math.pi * freq * 4 * t)
            + 0.12 * math.exp(-t * 30) * math.sin(2 * math.pi * freq * 10 * t)
        )
        samples.append(level * env * tone / 1.47)
    return samples


def _drum(seconds=0.55, level=0.6):
    """Tambour de fanfare frappé à la baguette : une peau assez aiguë
    (vers 330 Hz, avec des modes jusqu'à 1,5 kHz), le « tac » de la
    baguette et le grésillement des fils sous la peau.

    Les haut-parleurs des téléphones jouent mal sous ~700 Hz : un tambour
    grave (djembé, bongo) ne s'y entend presque pas. Ici, une bonne part
    du son est entre 700 Hz et 4 kHz, là où le téléphone sonne fort."""
    rng = random.Random(8)
    base = 330.0
    # Modes d'une peau ronde : rapport de fréquence, force, déclin.
    modes = [
        (1.0, 1.0, 11.0),
        (1.59, 0.85, 12.0),
        (2.14, 0.7, 14.0),
        (2.65, 0.55, 16.0),
        (3.16, 0.45, 18.0),
        (3.65, 0.3, 22.0),
        (4.06, 0.25, 26.0),
    ]
    n = int(RATE * seconds)
    phases = [0.0] * len(modes)
    last = 0.0
    band = 0.0
    samples = []
    for i in range(n):
        t = i / RATE
        bend = 1 + 0.06 * math.exp(-t * 50)
        tone = 0.0
        for k, (ratio, amp, decay) in enumerate(modes):
            phases[k] += 2 * math.pi * base * ratio * bend / RATE
            tone += amp * math.exp(-t * decay) * math.sin(phases[k])
        x = rng.random() * 2 - 1
        # Le « tac » de la baguette : bruit aigu, très court.
        tone += 2.2 * (x - last) * math.exp(-t * 160)
        # Les fils : bruit filtré (2-5 kHz), qui grésille un peu plus
        # longtemps.
        band = 0.55 * band + 0.45 * (x - last)
        tone += 1.1 * band * math.exp(-t * 13)
        last = x
        env = min(1.0, i / 20)
        samples.append(math.tanh(2.0 * env * tone / 2.5))
    top = max(abs(s) for s in samples) or 1.0
    return _fade_out([s * level / top for s in samples])


def _fade_out(samples, seconds=0.05):
    """Fin douce, sans petit clic."""
    n = min(len(samples), int(RATE * seconds))
    for i in range(n):
        samples[-1 - i] *= i / n
    return samples


def _piano_note(freq, seconds=1.6, level=0.5):
    """Corde frappée : harmoniques un peu étirées, les aiguës s'éteignent
    plus vite, petit bruit de marteau au début."""
    rng = random.Random(int(freq))
    partials = [(1, 1.0, 2.6), (2, 0.45, 3.6), (3, 0.22, 5.0), (4, 0.1, 6.5),
                (5, 0.05, 8.0)]
    stretch = 0.0004
    n = int(RATE * seconds)
    attack = int(RATE * 0.005)
    samples = []
    for i in range(n):
        t = i / RATE
        tone = 0.0
        for k, amp, decay in partials:
            f = k * freq * math.sqrt(1 + stretch * k * k)
            tone += amp * math.exp(-t * decay) * math.sin(2 * math.pi * f * t)
        if t < 0.012:
            tone += 0.15 * (rng.random() * 2 - 1) * (1 - t / 0.012)
        env = i / attack if i < attack else 1.0
        samples.append(level * env * tone / 1.82)
    return _fade_out(samples)


def _flute_note(freq, seconds=1.1, level=0.45):
    """Flûte : son rond qui monte doucement, léger vibrato et souffle."""
    rng = random.Random(int(freq) + 7)
    n = int(RATE * seconds)
    attack = 0.07
    release = 0.2
    phase = 0.0
    breath = 0.0
    samples = []
    for i in range(n):
        t = i / RATE
        vibrato = 1 + 0.006 * math.sin(2 * math.pi * 5 * t) * min(1.0, t / 0.35)
        phase += 2 * math.pi * freq * vibrato / RATE
        env = min(1.0, t / attack) * min(1.0, (seconds - t) / release)
        # Souffle : bruit adouci, plus fort à l'attaque.
        breath = 0.85 * breath + 0.15 * (rng.random() * 2 - 1)
        air = breath * (0.25 + 0.75 * math.exp(-t * 12))
        tone = (
            math.sin(phase)
            + 0.22 * math.sin(2 * phase)
            + 0.07 * math.sin(3 * phase)
            + 0.5 * air
        )
        samples.append(level * env * tone / 1.3)
    return samples


def _noise_burst(env, seconds, level, seed):
    """Bruit aigu (grelots, graines) suivant l'enveloppe [env](t)."""
    rng = random.Random(seed)
    n = int(RATE * seconds)
    samples = []
    last = 0.0
    for i in range(n):
        t = i / RATE
        x = rng.random() * 2 - 1
        # Passe-haut simple : garde le « tchik », enlève le grave.
        samples.append(level * env(t) * (x - last) / 2)
        last = x
    return _fade_out(samples, 0.02)


def _tambourine(seconds=0.6, level=0.42):
    """Tambourin : grelots qui tintent et un petit coup sur la peau."""
    jingles = _noise_burst(lambda t: math.exp(-t * 9), seconds, 0.8, 11)
    skin = _drum(seconds, 0.25)
    out = []
    for i, (a, b) in enumerate(zip(jingles, skin)):
        t = i / RATE
        ring = 0.25 * math.exp(-t * 7) * (
            math.sin(2 * math.pi * 3150 * t) + math.sin(2 * math.pi * 4720 * t)
        ) / 2
        out.append(level * (a + ring) + b)
    return out


def _maracas(seconds=0.34, level=0.55):
    """Maracas : deux secousses de graines."""
    def env(t):
        return (math.exp(-((t - 0.03) / 0.022) ** 2)
                + 0.75 * math.exp(-((t - 0.19) / 0.028) ** 2))
    return _noise_burst(env, seconds, level, 23)


def _triangle(seconds=1.8, level=0.3):
    """Triangle : un tintement clair qui s'éteint lentement."""
    partials = [(1.0, 1.0), (2.76, 0.45), (5.4, 0.25), (8.93, 0.12)]
    n = int(RATE * seconds)
    samples = []
    for i in range(n):
        t = i / RATE
        env = math.exp(-t * 2.4) * min(1.0, i / 40)
        tone = sum(
            amp * math.sin(2 * math.pi * 1400 * ratio * t) * math.exp(-t * ratio)
            for ratio, amp in partials
        )
        samples.append(level * env * tone / 1.82)
    return _fade_out(samples)


# Les 8 notes, de do à do : xylophone et flûte une octave au-dessus du
# piano.
NOTES = [
    ("do", 523.25),
    ("re", 587.33),
    ("mi", 659.26),
    ("fa", 698.46),
    ("sol", 783.99),
    ("la", 880.00),
    ("si", 987.77),
    ("do_aigu", 1046.50),
]


def make_sounds(root):
    sounds = os.path.join(root, "assets", "sounds")
    instruments = {
        "xylo": _xylo_note,
        "piano": lambda f: _piano_note(f / 2),
        "flute": _flute_note,
    }
    for folder, make in instruments.items():
        os.makedirs(os.path.join(sounds, folder), exist_ok=True)
        for name, freq in NOTES:
            _write_wav(os.path.join(sounds, folder, f"{name}.wav"), make(freq))
    percussion = os.path.join(sounds, "percussion")
    os.makedirs(percussion, exist_ok=True)
    for name, make in (
        ("tambour", _drum),
        ("tambourin", _tambourine),
        ("maracas", _maracas),
        ("triangle", _triangle),
    ):
        _write_wav(os.path.join(percussion, f"{name}.wav"), make())


# --- Mascottes Lottie -------------------------------------------------------


def _static(value):
    return {"a": 0, "k": value}


def _ease(frames):
    """Images clés avec un mouvement doux (entrée et sortie lentes)."""
    keys = []
    for i, (t, value) in enumerate(frames):
        key = {"t": t, "s": value}
        if i < len(frames) - 1:
            key["o"] = {"x": [0.42], "y": [0]}
            key["i"] = {"x": [0.58], "y": [1]}
        keys.append(key)
    return {"a": 1, "k": keys}


def _ellipse(x, y, w, h):
    return {"ty": "el", "p": _static([x, y]), "s": _static([w, h])}


def _polygon(points):
    zero = [[0, 0] for _ in points]
    return {
        "ty": "sh",
        "ks": _static({"i": zero, "o": zero, "v": points, "c": True}),
    }


def _group(shapes, color):
    return {
        "ty": "gr",
        "it": shapes
        + [
            {"ty": "fl", "c": _static(color + [1]), "o": _static(100), "r": 1},
            {
                "ty": "tr",
                "p": _static([0, 0]),
                "a": _static([0, 0]),
                "s": _static([100, 100]),
                "r": _static(0),
                "o": _static(100),
            },
        ],
    }


def _layer(index, name, groups, anchor, bob, scale=None):
    x, y = anchor
    return {
        "ddd": 0,
        "ind": index,
        "ty": 4,
        "nm": name,
        "sr": 1,
        "ks": {
            "o": _static(100),
            "r": _static(0),
            "p": _ease([(0, [x, y, 0]), (45, [x, y - bob, 0]), (90, [x, y, 0])]),
            "a": _static([x, y, 0]),
            "s": scale or _static([100, 100, 100]),
        },
        "ao": 0,
        "shapes": groups,
        "ip": 0,
        "op": 90,
        "st": 0,
        "bm": 0,
    }


INK = [0.18, 0.23, 0.27]
WHITE = [1, 1, 1]
PINK = [0.96, 0.62, 0.70]


def _eyes(y=96):
    return [
        _group([_ellipse(84, y - 3, 5, 5), _ellipse(120, y - 3, 5, 5)], WHITE),
        _group([_ellipse(82, y, 14, 16), _ellipse(118, y, 14, 16)], INK),
    ]


def _blink():
    keys = [
        (0, [100, 100, 100]),
        (52, [100, 100, 100]),
        (56, [100, 12, 100]),
        (60, [100, 100, 100]),
        (90, [100, 100, 100]),
    ]
    return {"a": 1, "k": [{"t": t, "s": s} for t, s in keys]}


def _animal(name, face, eyes_y=96):
    return {
        "v": "5.7.4",
        "fr": 30,
        "ip": 0,
        "op": 90,
        "w": 200,
        "h": 200,
        "nm": name,
        "ddd": 0,
        "assets": [],
        "layers": [
            _layer(1, "yeux", _eyes(eyes_y), (100, eyes_y), 5, scale=_blink()),
            _layer(2, "tete", face, (100, 110), 5),
        ],
    }


def cat():
    orange = [0.98, 0.69, 0.36]
    light = [1.0, 0.93, 0.84]
    return _animal(
        "chat",
        [
            _group([_polygon([[93, 118], [107, 118], [100, 126]])], PINK),
            _group([_ellipse(78, 126, 16, 10), _ellipse(122, 126, 16, 10)], PINK),
            _group([_ellipse(100, 128, 52, 34)], light),
            _group(
                [
                    _polygon([[52, 66], [62, 28], [86, 58]]),
                    _polygon([[148, 66], [138, 28], [114, 58]]),
                ],
                PINK,
            ),
            _group([_ellipse(100, 108, 124, 108)], orange),
            _group(
                [
                    _polygon([[44, 80], [56, 14], [96, 60]]),
                    _polygon([[156, 80], [144, 14], [104, 60]]),
                ],
                orange,
            ),
        ],
    )


def bear():
    brown = [0.69, 0.50, 0.36]
    light = [0.93, 0.84, 0.72]
    return _animal(
        "ours",
        [
            _group([_ellipse(100, 120, 22, 15)], INK),
            _group([_ellipse(100, 128, 58, 42)], light),
            _group([_ellipse(56, 56, 22, 22), _ellipse(144, 56, 22, 22)], light),
            _group([_ellipse(100, 108, 128, 116)], brown),
            _group([_ellipse(56, 56, 44, 44), _ellipse(144, 56, 44, 44)], brown),
        ],
    )


def bunny():
    fur = [0.94, 0.94, 0.97]
    return _animal(
        "lapin",
        [
            _group([_ellipse(100, 120, 16, 11)], PINK),
            _group([_ellipse(78, 126, 16, 10), _ellipse(122, 126, 16, 10)], PINK),
            _group([_ellipse(100, 128, 46, 30)], WHITE),
            _group([_ellipse(78, 40, 16, 60), _ellipse(122, 40, 16, 60)], PINK),
            _group([_ellipse(100, 112, 120, 104)], fur),
            _group([_ellipse(78, 42, 32, 84), _ellipse(122, 42, 32, 84)], fur),
        ],
        eyes_y=104,
    )


def make_mascots(root):
    folder = os.path.join(root, "assets", "animations")
    for name, build in (("chat", cat), ("ours", bear), ("lapin", bunny)):
        with open(
            os.path.join(folder, f"mascotte_{name}.json"), "w", encoding="utf-8"
        ) as out:
            json.dump(build(), out, separators=(",", ":"))


if __name__ == "__main__":
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    make_sounds(here)
    make_mascots(here)
    print("Sons et mascottes créés.")
