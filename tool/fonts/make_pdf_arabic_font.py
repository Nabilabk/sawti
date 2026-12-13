"""Police Baloo Bhaijaan 2 pour les PDF (fiche d'urgence).

Le paquet Dart `pdf` écrit l'arabe avec les « formes de présentation »
Unicode (U+FB50-FDFF, U+FE70-FEFF : une lettre au début, au milieu, à la
fin d'un mot). Baloo Bhaijaan 2 n'a presque pas ces codes : elle choisit
les bonnes formes avec ses tables OpenType (GSUB), que `pdf` n'utilise pas.

Ce script ajoute ces codes à la police, en les faisant pointer vers les
formes que Baloo a déjà (isol, init, medi, fina, et ligatures lam-alef).
Le dessin ne change pas. La police est renommée (licence OFL).

    python tool/fonts/make_pdf_arabic_font.py
"""

import itertools
import unicodedata
from pathlib import Path

from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[2]
FONTS = ROOT / 'assets' / 'fonts'
FORMS = {'<isolated>': 'isol', '<initial>': 'init', '<medial>': 'medi', '<final>': 'fina'}


def lookups(font, tags):
    gsub = font['GSUB'].table
    index = set()
    for record in gsub.FeatureList.FeatureRecord:
        if record.FeatureTag in tags:
            index.update(record.Feature.LookupListIndex)
    for i in sorted(index):
        lookup = gsub.LookupList.Lookup[i]
        for sub in lookup.SubTable:
            if lookup.LookupType == 7:
                yield sub.ExtSubTable.LookupType, sub.ExtSubTable
            else:
                yield lookup.LookupType, sub


def single(font, tag):
    out = {}
    for kind, sub in lookups(font, {tag}):
        if kind == 1:
            for a, b in sub.mapping.items():
                out.setdefault(a, b)
    return out


def ligatures(font):
    out = {}
    for kind, sub in lookups(font, {'rlig', 'liga', 'calt', 'dlig'}):
        if kind == 4:
            for first, ligs in sub.ligatures.items():
                for lig in ligs:
                    out.setdefault((first, *lig.Component), lig.LigGlyph)
    return out


def build(source, target, family):
    font = TTFont(source)
    cmap = font.getBestCmap()
    forms = {tag: single(font, tag) for tag in FORMS.values()}
    ligs = ligatures(font)
    added, missing = 0, []

    def variants(glyph):
        yield glyph
        for table in forms.values():
            if glyph in table:
                yield table[glyph]

    mapping = {}
    for code in itertools.chain(range(0xFB50, 0xFE00), range(0xFE70, 0xFF00)):
        if code in cmap:
            continue
        parts = unicodedata.decomposition(chr(code)).split()
        if not parts or parts[0] not in FORMS:
            continue
        form = FORMS[parts[0]]
        bases = [int(p, 16) for p in parts[1:]]
        if any(b not in cmap for b in bases):
            continue
        glyph = None
        if len(bases) == 1:
            base = cmap[bases[0]]
            glyph = forms[form].get(base, base if form == 'isol' else None)
        else:
            for combo in itertools.product(*(list(variants(cmap[b])) for b in bases)):
                if combo in ligs:
                    glyph = ligs[combo]
                    break
        if glyph is None:
            missing.append(code)
            continue
        mapping[code] = glyph

    for table in font['cmap'].tables:
        if table.isUnicode():
            table.cmap.update(mapping)
            added = len(mapping)

    for record in font['name'].names:
        if record.nameID in (1, 4, 16):
            record.string = family if record.nameID != 4 else f'{family} {record.toUnicode().split()[-1]}'
        elif record.nameID == 6:
            record.string = family.replace(' ', '') + '-' + record.toUnicode().split('-')[-1]
    font.save(target)
    print(f'{target.name}: {added} formes ajoutées, {len(missing)} sans forme dans Baloo')


for weight in ('Regular', 'Bold'):
    build(FONTS / f'BalooBhaijaan2-{weight}.ttf', FONTS / f'SawtiPdfArabic-{weight}.ttf', 'Sawti PDF Arabic')
