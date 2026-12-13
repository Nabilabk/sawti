"""Génère le logo de Sawti (« ma voix ») : un enfant qui fait coucou et
parle, avec une bulle de paroles (trois points qui sautent).

Le logo est aux couleurs de l'app (lib/app/theme.dart, parent_theme.dart) :
fond crème, t-shirt bleu de l'app avec l'étoile dorée des récompenses,
bulle dorée, texte couleur encre, coins arrondis comme les cartes.

Il est animé (dans l'app et en SVG) : l'enfant fait coucou, sa bouche
parle, ses yeux clignent et les points de la bulle sautent l'un après
l'autre.

Lancer depuis la racine du projet :  python tool/logo/generate_logo.py

Sorties :
- assets/logo/ : SVG (couleur, sombre, monochrome, carré, avec le nom,
  animé), PNG (512, 1024, sombre, monochrome, avec le nom), icônes de l'app
  et écrans de démarrage ;
- lib/core/widgets/logo_shapes.dart : les mêmes formes pour le logo animé
  de l'app (ne pas modifier ce fichier à la main) ;
- docs/logo/ : la planche de présentation, les images de l'animation et un
  GIF animé ;
- android/.../drawable-*/ic_stat_logo.png : l'icône des notifications.

Les formes sont décrites une seule fois (cercles, ellipses, polygones,
rectangles arrondis, arcs, traits) dans un carré de 1000 × 1000.
"""

import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "logo")
DESIGN = os.path.join(ROOT, "docs", "logo")
DART = os.path.join(ROOT, "lib", "core", "widgets", "logo_shapes.dart")
# Police de l'espace enfant : le nom du logo est écrit avec elle.
CHILD_FONT = os.path.join(ROOT, "assets", "fonts", "BalooBhaijaan2-Bold.ttf")

SIZE = 1000

# ------------------------------------------------------------ Couleurs

APP_BLUE = "#7FA7C9"  # AppTheme.primary
APP_INK = "#3E6F96"  # ParentColors.ink
APP_TEXT = "#2E3A46"  # AppTheme.text
APP_STAR = "#F2A93B"  # ParentColors.star (étoiles des récompenses)
APP_CREAM = "#F7F3EA"  # AppTheme.background
DARK = "#1B2430"  # fond du thème sombre
WHITE = "#FFFFFF"
INK = "#1F2933"

# Chaque forme a un rôle ; chaque version du logo donne une couleur à
# chaque rôle.
PALETTES = {
    # Fond clair.
    "light": {
        "hair": "#4A3328",
        "skin": "#F2C29B",
        "cheek": "#F2A493",
        "face": APP_TEXT,
        "shirt": APP_INK,
        "star": APP_STAR,
        "bubble": APP_STAR,
        "dot": WHITE,
    },
    # Thème sombre : cheveux et t-shirt plus clairs pour rester visibles.
    "dark": {
        "hair": "#9A6A50",
        "skin": "#F2C29B",
        "cheek": "#F2A493",
        "face": APP_TEXT,
        "shirt": APP_BLUE,
        "star": APP_STAR,
        "bubble": APP_STAR,
        "dot": WHITE,
    },
    # Monochrome (PDF imprimés en noir et blanc).
    "mono": {
        "hair": INK,
        "skin": "#D9D9D9",
        "cheek": "#D9D9D9",
        "face": INK,
        "shirt": INK,
        "star": WHITE,
        "bubble": INK,
        "dot": WHITE,
    },
}

# Les détails « évidés » dans l'icône blanche des notifications.
CUT_ROLES = {"face", "dot", "star"}

# ------------------------------------------------------------ Formes

# Points fixes de l'animation (repris dans logo_shapes.dart).
ARM_PIVOT = (195, 865)  # épaule : le bras tourne autour
EYES_Y = 595  # les yeux clignent autour de cette ligne
MOUTH_Y = 668  # la bouche s'ouvre vers le bas depuis cette ligne
DOTS = ((612, 290), (715, 290), (818, 290))  # les 3 points de la bulle
DOT_RADIUS = 34
DOT_JUMP = 30  # hauteur du saut


def star(cx, cy, outer, inner, turn=-90):
    """Une étoile à 5 branches aux pointes arrondies (les récompenses)."""
    points = []
    for i in range(10):
        r = outer if i % 2 == 0 else inner
        a = math.radians(turn + i * 36)
        points.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return ("polygon", rounded(points, outer * 0.16, inner * 0.22))


def rounded(points, tip, notch, steps=8):
    """Arrondit les coins d'un polygone : chaque coin devient un petit arc
    tangent aux deux côtés ([tip] aux pointes, [notch] aux creux)."""
    result = []
    n = len(points)
    for i, (vx, vy) in enumerate(points):
        radius = tip if i % 2 == 0 else notch
        px, py = points[i - 1]
        nx, ny = points[(i + 1) % n]
        ux, uy = px - vx, py - vy
        wx, wy = nx - vx, ny - vy
        lu, lw = math.hypot(ux, uy), math.hypot(wx, wy)
        ux, uy, wx, wy = ux / lu, uy / lu, wx / lw, wy / lw
        half = math.acos(max(-1.0, min(1.0, ux * wx + uy * wy))) / 2
        d = radius / math.tan(half)
        bx, by = ux + wx, uy + wy
        lb = math.hypot(bx, by)
        cx = vx + bx / lb * radius / math.sin(half)
        cy = vy + by / lb * radius / math.sin(half)
        a0 = math.atan2(vy + uy * d - cy, vx + ux * d - cx)
        a1 = math.atan2(vy + wy * d - cy, vx + wx * d - cx)
        delta = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
        for k in range(steps + 1):
            a = a0 + delta * k / steps
            result.append((cx + radius * math.cos(a), cy + radius * math.sin(a)))
    return result


def shoulders(cx, top, rx, ry, bottom, steps=36):
    """Le haut du corps : une demi-ellipse (les épaules) fermée en bas."""
    points = [(cx - rx, bottom)]
    for k in range(steps + 1):
        a = math.pi + math.pi * k / steps
        points.append((cx + rx * math.cos(a), top + ry + ry * math.sin(a)))
    points.append((cx + rx, bottom))
    return ("polygon", points)


def child_logo():
    """Les formes du logo, dans l'ordre de dessin : (rôle, groupe, forme).
    Le groupe dit quelle partie bouge dans l'animation."""
    s = []
    add = lambda role, shape, group=None: s.append((role, group, shape))

    # La bulle, derrière l'enfant, avec sa pointe vers la bouche.
    add("bubble", ("rect", 715, 285, 450, 330, 140))
    add("bubble", ("polygon", [(548, 392), (640, 436), (500, 520)]))
    # Les paroles : trois points qui sautent.
    for i, (cx, cy) in enumerate(DOTS):
        add("dot", ("circle", cx, cy, DOT_RADIUS), f"dot{i + 1}")

    # Le corps : t-shirt bleu avec l'étoile des récompenses.
    add("shirt", shoulders(360, 755, 235, 150, 995))
    add("star", star(360, 892, 56, 26))

    # La tête : les cheveux bouclés (derrière), les oreilles, le visage.
    add("hair", ("circle", 360, 548, 190))
    for cx, cy, r in ((285, 382, 52), (372, 360, 50), (452, 392, 44), (222, 440, 40)):
        add("hair", ("circle", cx, cy, r))
    add("skin", ("circle", 190, 605, 38))
    add("skin", ("circle", 530, 605, 38))
    add("skin", ("circle", 360, 588, 170))
    # Mèche sur le front.
    add("hair", ("ellipse", 318, 448, 88, 46))
    # Joues, yeux et bouche qui parle.
    add("cheek", ("circle", 262, 655, 27))
    add("cheek", ("circle", 458, 655, 27))
    add("face", ("ellipse", 302, 595, 21, 28), "eyes")
    add("face", ("ellipse", 418, 595, 21, 28), "eyes")
    add("face", ("mouth", 360, MOUTH_Y, 40, 30), "mouth")

    # Le bras qui fait coucou, devant le corps.
    add("shirt", ("capsule", ARM_PIVOT[0], ARM_PIVOT[1], 118, 712, 74), "arm")
    add("skin", ("circle", 104, 684, 46), "arm")
    return s


# ------------------------------------------------------------ Animation

PERIOD = 3.2  # secondes pour un cycle complet


def pose(t):
    """La pose à l'instant t (0 à 1 dans le cycle). Les mêmes calculs sont
    dans logo_shapes.dart (LogoPose)."""
    arm = 14 * math.sin(2 * math.pi * t * 2)
    mouth = 0.45 + 0.55 * abs(math.sin(2 * math.pi * t * 3))
    blink = 1.0
    if 0.78 <= t <= 0.86:
        blink = 0.12 + 0.88 * abs(t - 0.82) / 0.04
    dots = []
    for i in range(3):
        # Chaque point saute à son tour (un tiers du demi-cycle chacun).
        phase = (t * 2 - i / 3) % 1
        dots.append(-DOT_JUMP * math.sin(math.pi * phase * 3) if phase < 1 / 3 else 0.0)
    return {"arm": arm, "mouth": mouth, "eyes": min(1.0, blink), "dots": dots}


REST = {"arm": 0.0, "mouth": 1.0, "eyes": 1.0, "dots": [0.0, 0.0, 0.0]}


def rotate(x, y, deg):
    a = math.radians(deg)
    px, py = ARM_PIVOT
    dx, dy = x - px, y - py
    return (px + dx * math.cos(a) - dy * math.sin(a), py + dx * math.sin(a) + dy * math.cos(a))


def posed(shapes, p):
    """Applique la pose [p] : renvoie (rôle, forme)."""
    result = []
    for role, group, shape in shapes:
        kind = shape[0]
        if group == "arm":
            if kind == "capsule":
                _, x0, y0, x1, y1, w = shape
                x1, y1 = rotate(x1, y1, p["arm"])
                shape = ("capsule", x0, y0, x1, y1, w)
            elif kind == "circle":
                _, cx, cy, r = shape
                cx, cy = rotate(cx, cy, p["arm"])
                shape = ("circle", cx, cy, r)
        elif group == "eyes":
            _, cx, cy, rx, ry = shape
            shape = ("ellipse", cx, EYES_Y + (cy - EYES_Y) * p["eyes"], rx, ry * p["eyes"])
        elif group == "mouth":
            _, cx, cy, rx, ry = shape
            shape = ("mouth", cx, cy, rx, ry * p["mouth"])
        elif group and group.startswith("dot"):
            _, cx, cy, r = shape
            shape = ("circle", cx, cy + p["dots"][int(group[-1]) - 1], r)
        result.append((role, shape))
    return result


# ------------------------------------------------------------ SVG


def svg_shape(color, shape, attrs=""):
    kind = shape[0]
    if kind == "circle":
        _, cx, cy, r = shape
        return f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r:.1f}" fill="{color}"{attrs}/>'
    if kind == "ellipse":
        _, cx, cy, rx, ry = shape
        return f'<ellipse cx="{cx:.1f}" cy="{cy:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="{color}"{attrs}/>'
    if kind == "mouth":
        # Une bouche ouverte : demi-ellipse, le bord droit en haut.
        _, cx, cy, rx, ry = shape
        return (
            f'<path d="M {cx - rx:.1f} {cy:.1f} A {rx:.1f} {ry:.1f} 0 0 0 {cx + rx:.1f} {cy:.1f} Z" '
            f'fill="{color}" stroke="{color}" stroke-width="8" stroke-linejoin="round"{attrs}/>'
        )
    if kind == "polygon":
        points = " ".join(f"{x:.1f},{y:.1f}" for x, y in shape[1])
        return f'<polygon points="{points}" fill="{color}"{attrs}/>'
    if kind == "rect":
        _, cx, cy, w, h, r = shape
        return (
            f'<rect x="{cx - w / 2:.1f}" y="{cy - h / 2:.1f}" width="{w}" height="{h}" '
            f'rx="{r}" fill="{color}"{attrs}/>'
        )
    if kind == "arc":
        _, cx, cy, r, a0, a1, width = shape
        x0 = cx + r * math.cos(math.radians(a0))
        y0 = cy + r * math.sin(math.radians(a0))
        x1 = cx + r * math.cos(math.radians(a1))
        y1 = cy + r * math.sin(math.radians(a1))
        return (
            f'<path d="M {x0:.1f} {y0:.1f} A {r} {r} 0 0 1 {x1:.1f} {y1:.1f}" fill="none" '
            f'stroke="{color}" stroke-width="{width}" stroke-linecap="round"{attrs}/>'
        )
    if kind == "capsule":
        _, x0, y0, x1, y1, width = shape
        return (
            f'<line x1="{x0:.1f}" y1="{y0:.1f}" x2="{x1:.1f}" y2="{y1:.1f}" '
            f'stroke="{color}" stroke-width="{width}" stroke-linecap="round"{attrs}/>'
        )
    raise ValueError(kind)


def svg(palette, background=None, radius=0, width=SIZE, extra=""):
    """Le logo au repos (fixe)."""
    colors = PALETTES[palette]
    parts = [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {SIZE}" '
        f'width="{width}" height="{SIZE}">'
    ]
    if background:
        parts.append(f'<rect width="{width}" height="{SIZE}" rx="{radius}" fill="{background}"/>')
    for role, shape in posed(child_logo(), REST):
        parts.append(svg_shape(colors[role], shape))
    parts.append(extra)
    parts.append("</svg>")
    return "\n".join(parts)


def animated_svg(palette="light", background=APP_CREAM):
    """Le logo animé en SVG (CSS) : pour le web, le README, les
    présentations. Mouvement coupé si l'utilisateur le demande
    (prefers-reduced-motion)."""
    colors = PALETTES[palette]
    px, py = ARM_PIVOT
    style = f"""<style>
  .part {{ transform-box: view-box; }}
  .arm {{ transform-origin: {px}px {py}px; animation: coucou {PERIOD / 2}s ease-in-out infinite; }}
  .eyes {{ transform-origin: 0 {EYES_Y}px; animation: blink {PERIOD}s infinite; }}
  .mouth {{ transform-origin: 0 {MOUTH_Y}px; animation: talk {PERIOD / 3}s ease-in-out infinite; }}
  .dot1, .dot2, .dot3 {{ animation: jump {PERIOD / 2}s ease-in-out infinite; }}
  .dot2 {{ animation-delay: {PERIOD / 6:.3f}s; }}
  .dot3 {{ animation-delay: {PERIOD / 3:.3f}s; }}
  @keyframes coucou {{ 0%, 100% {{ transform: rotate(0deg); }} 25% {{ transform: rotate(14deg); }} 75% {{ transform: rotate(-14deg); }} }}
  @keyframes blink {{ 0%, 77%, 87%, 100% {{ transform: scaleY(1); }} 82% {{ transform: scaleY(0.12); }} }}
  @keyframes talk {{ 0%, 100% {{ transform: scaleY(0.45); }} 50% {{ transform: scaleY(1); }} }}
  @keyframes jump {{ 0%, 33%, 100% {{ transform: translateY(0); }} 16% {{ transform: translateY(-{DOT_JUMP}px); }} }}
  @media (prefers-reduced-motion: reduce) {{ .part {{ animation: none !important; }} }}
</style>"""
    parts = [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {SIZE} {SIZE}" width="{SIZE}" height="{SIZE}">',
        style,
    ]
    if background:
        parts.append(f'<rect width="{SIZE}" height="{SIZE}" rx="220" fill="{background}"/>')
    # On regroupe les formes de chaque partie qui bouge.
    current, buffer = None, []

    def flush():
        if current and buffer:
            parts.append(f'<g class="part {current}">' + "".join(buffer) + "</g>")
        elif buffer:
            parts.extend(buffer)

    for role, group, shape in child_logo():
        if group != current:
            flush()
            current, buffer = group, []
        buffer.append(svg_shape(colors[role], shape))
    flush()
    parts.append("</svg>")
    return "\n".join(parts)


# ------------------------------------------------------------ PNG

SCALE = 4


def png(palette, pixels, background=None, radius=0, padding=0.0, p=REST, colors=None):
    """Dessine le logo (pose [p]) dans une image carrée de [pixels].
    [padding] : marge autour du dessin (fraction de la taille)."""
    colors = colors or PALETTES[palette]
    big = pixels * SCALE
    image = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    if background:
        draw.rounded_rectangle((0, 0, big - 1, big - 1), radius=radius * big / SIZE, fill=background)
    k = big * (1 - 2 * padding) / SIZE
    o = big * padding

    def pt(x, y):
        return (o + x * k, o + y * k)

    for role, shape in posed(child_logo(), p):
        color = colors[role]
        kind = shape[0]
        if kind == "circle":
            _, cx, cy, r = shape
            x, y = pt(cx, cy)
            draw.ellipse((x - r * k, y - r * k, x + r * k, y + r * k), fill=color)
        elif kind == "ellipse":
            _, cx, cy, rx, ry = shape
            x, y = pt(cx, cy)
            draw.ellipse((x - rx * k, y - ry * k, x + rx * k, y + ry * k), fill=color)
        elif kind == "mouth":
            _, cx, cy, rx, ry = shape
            x, y = pt(cx, cy)
            draw.pieslice((x - rx * k, y - ry * k, x + rx * k, y + ry * k), 0, 180, fill=color)
        elif kind == "polygon":
            draw.polygon([pt(x, y) for x, y in shape[1]], fill=color)
        elif kind == "rect":
            _, cx, cy, w, h, r = shape
            x, y = pt(cx, cy)
            draw.rounded_rectangle(
                (x - w * k / 2, y - h * k / 2, x + w * k / 2, y + h * k / 2), radius=r * k, fill=color
            )
        elif kind == "arc":
            _, cx, cy, r, a0, a1, width = shape
            x, y = pt(cx, cy)
            outer = r * k + width * k / 2
            draw.arc((x - outer, y - outer, x + outer, y + outer), a0, a1, fill=color, width=round(width * k))
            for a in (a0, a1):
                ex = x + r * k * math.cos(math.radians(a))
                ey = y + r * k * math.sin(math.radians(a))
                w = width * k / 2
                draw.ellipse((ex - w, ey - w, ex + w, ey + w), fill=color)
        elif kind == "capsule":
            _, x0, y0, x1, y1, width = shape
            a, b = pt(x0, y0), pt(x1, y1)
            draw.line((a, b), fill=color, width=round(width * k))
            w = width * k / 2
            for ex, ey in (a, b):
                draw.ellipse((ex - w, ey - w, ex + w, ey + w), fill=color)
    return image.resize((pixels, pixels), Image.LANCZOS)


def wordmark(palette, text_color, height=512):
    """Le logo suivi du nom « Sawti » (PNG, fond transparent)."""
    icon = png(palette, height)
    font = ImageFont.truetype(CHILD_FONT, int(height * 0.46))
    text = "Sawti"
    left, top, right, bottom = font.getbbox(text)
    width = height + int(height * 0.08) + (right - left) + int(height * 0.06)
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    image.alpha_composite(icon, (0, 0))
    draw = ImageDraw.Draw(image)
    y = (height - (bottom - top)) / 2 - top - height * 0.03
    draw.text((height + int(height * 0.08) - left, y), text, font=font, fill=text_color)
    return image


def wordmark_svg(palette, text_color):
    text = (
        f'<text x="1080" y="560" font-family="Baloo Bhaijaan 2, Arial, sans-serif" '
        f'font-weight="700" font-size="420" fill="{text_color}">Sawti</text>'
        f'<text x="1090" y="880" font-family="Baloo Bhaijaan 2, Arial, sans-serif" '
        f'font-weight="700" font-size="250" fill="{text_color}">صوتي</text>'
    )
    return svg(palette, width=2400, extra=text)


def silhouette(pixels):
    """Icône des notifications Android : l'enfant et la bulle en blanc,
    les yeux, la bouche, les ondes et l'étoile évidés."""
    white = {role: WHITE for role in PALETTES["light"]}
    full = png(None, pixels, colors=white).getchannel("A")
    # Les détails en blanc, le reste en noir : le canal rouge donne les
    # zones à évider (les détails sont dessinés par-dessus le reste).
    detail = png(None, pixels, colors={r: (WHITE if r in CUT_ROLES else "#000000") for r in white})
    red, _, _, alpha = detail.split()
    cuts = ImageChops.multiply(red, alpha)
    alpha = ImageChops.subtract(full, cuts)
    result = Image.new("RGBA", (pixels, pixels), (255, 255, 255, 0))
    result.putalpha(alpha)
    return result


# ------------------------------------------------------------ Dart


def dart_color(color):
    return "0xFF" + color.lstrip("#").upper()


def dart_file():
    """Écrit les formes et les couleurs pour le logo animé de l'app."""
    lines = [
        "// Fichier généré par tool/logo/generate_logo.py : ne pas modifier à la",
        "// main. Relancer le script après un changement du logo.",
        "",
        "/// Une forme du logo, dans un carré de 1000 × 1000.",
        "class LogoShape {",
        "  const LogoShape(this.role, this.group, this.kind, this.data);",
        "",
        "  /// Rôle de la couleur (voir [logoPalettes]).",
        "  final String role;",
        "",
        "  /// Partie qui bouge : arm, eyes, mouth, dot1…3 (ou null).",
        "  final String? group;",
        "",
        "  /// circle, ellipse, mouth, polygon, rect, arc ou capsule.",
        "  final String kind;",
        "  final List<double> data;",
        "}",
        "",
        "/// Durée d'un cycle de l'animation, en millisecondes.",
        f"const int logoPeriodMs = {int(PERIOD * 1000)};",
        "",
        f"const double logoArmPivotX = {ARM_PIVOT[0]};",
        f"const double logoArmPivotY = {ARM_PIVOT[1]};",
        f"const double logoEyesY = {EYES_Y};",
        f"const double logoDotJump = {DOT_JUMP};",
        "",
        "/// Couleurs de chaque rôle : light (fond clair), dark (thème sombre).",
        "const Map<String, Map<String, int>> logoPalettes = {",
    ]
    for name in ("light", "dark"):
        lines.append(f"  '{name}': {{")
        for role, color in PALETTES[name].items():
            lines.append(f"    '{role}': {dart_color(color)},")
        lines.append("  },")
    lines.append("};")
    lines.append("")
    lines.append("const List<LogoShape> logoShapes = [")
    for role, group, shape in child_logo():
        kind = shape[0]
        if kind == "polygon":
            data = [v for point in shape[1] for v in point]
        else:
            data = list(shape[1:])
        values = ", ".join(f"{float(v):.1f}" for v in data)
        g = f"'{group}'" if group else "null"
        lines.append(f"  LogoShape('{role}', {g}, '{kind}', [{values}]),")
    lines.append("];")
    with open(DART, "w", encoding="utf-8", newline="\r\n") as f:
        f.write("\n".join(lines) + "\n")


# ------------------------------------------------------------ Sorties


def write(path, content):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(content)


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(DESIGN, exist_ok=True)

    # 1. Déclinaisons en SVG.
    write(os.path.join(OUT, "logo.svg"), svg("light"))
    write(os.path.join(OUT, "logo_white.svg"), svg("dark"))
    write(os.path.join(OUT, "logo_mono.svg"), svg("mono"))
    write(os.path.join(OUT, "logo_square.svg"), svg("light", background=APP_CREAM, radius=220))
    write(os.path.join(OUT, "logo_name.svg"), wordmark_svg("light", APP_TEXT))
    write(os.path.join(OUT, "logo_animated.svg"), animated_svg())

    # 2. Déclinaisons en PNG (fond transparent).
    png("light", 512).save(os.path.join(OUT, "logo_512.png"))
    png("light", 1024).save(os.path.join(OUT, "logo_1024.png"))
    png("dark", 512).save(os.path.join(OUT, "logo_white_512.png"))
    png("mono", 512).save(os.path.join(OUT, "logo_mono_512.png"))
    wordmark("light", APP_TEXT).save(os.path.join(OUT, "logo_name.png"))
    wordmark("dark", WHITE).save(os.path.join(OUT, "logo_name_white.png"))

    # 3. Icône de l'app : carré sur fond crème (iOS refuse la transparence),
    # et icône adaptative Android (premier plan avec marge + fond).
    png("light", 1024, background=APP_CREAM, padding=0.08).convert("RGB").save(
        os.path.join(OUT, "icon_1024.png")
    )
    png("light", 512, background=APP_CREAM, padding=0.08).convert("RGB").save(
        os.path.join(OUT, "icon_512.png")
    )
    # Android : seulement le motif, sans fond (ni carré blanc, ni crème).
    png("light", 1024, padding=0.24).save(os.path.join(OUT, "icon_foreground.png"))
    # Icône Android : le motif seul, fond transparent (pas d icône adaptative).
    png("light", 1024, padding=0.04).save(os.path.join(OUT, "icon_android.png"))
    Image.new("RGB", (1024, 1024), APP_CREAM).save(os.path.join(OUT, "icon_background.png"))

    # 4. Écrans de démarrage (Android 12 découpe un cercle : grande marge).
    png("light", 768, padding=0.18).save(os.path.join(OUT, "splash.png"))
    png("dark", 768, padding=0.18).save(os.path.join(OUT, "splash_dark.png"))

    # 5. Icône blanche des notifications (ic_stat_logo).
    densities = {"mdpi": 24, "hdpi": 36, "xhdpi": 48, "xxhdpi": 72, "xxxhdpi": 96}
    for density, pixels in densities.items():
        folder = os.path.join(ROOT, "android", "app", "src", "main", "res", f"drawable-{density}")
        os.makedirs(folder, exist_ok=True)
        silhouette(pixels).save(os.path.join(folder, "ic_stat_logo.png"))

    # 6. Petit logo du widget Android.
    png("light", 96).save(
        os.path.join(ROOT, "android", "app", "src", "main", "res", "drawable-nodpi", "widget_logo.png")
    )

    # 7. L'animation : GIF, et une planche avec 6 images du cycle.
    frames = []
    count = 32
    for i in range(count):
        frame = png("light", 320, background=APP_CREAM, radius=220, padding=0.06, p=pose(i / count))
        flat = Image.new("RGB", frame.size, WHITE)
        flat.paste(frame, (0, 0), frame)
        frames.append(flat)
    frames[0].save(
        os.path.join(DESIGN, "logo_anim.gif"),
        save_all=True,
        append_images=frames[1:],
        duration=int(PERIOD * 1000 / count),
        loop=0,
    )
    write(os.path.join(DESIGN, "logo_animated.svg"), animated_svg())

    # Planche : le logo en grand, sombre, monochrome, l'icône, en petit
    # (48 px) et 6 images de l'animation.
    sheet = Image.new("RGB", (1700, 760), WHITE)
    tiles = [
        (png("light", 400, background=APP_CREAM, radius=220, padding=0.06), (30, 30)),
        (png("dark", 400, background=DARK, radius=220, padding=0.06), (460, 30)),
        (png("mono", 400, background="#F2F2F2", radius=220, padding=0.06), (890, 30)),
        (png("light", 180, background=APP_CREAM, radius=220, padding=0.08), (1340, 30)),
        (png("light", 48, background=APP_CREAM, radius=220, padding=0.08), (1340, 240)),
    ]
    for tile, at in tiles:
        sheet.paste(tile, at, tile)
    name = wordmark("light", APP_TEXT, height=110)
    sheet.paste(name, (1340, 320), name)
    for i in range(6):
        frame = png("light", 240, background=APP_CREAM, radius=220, padding=0.06, p=pose(i / 6 + 0.02))
        sheet.paste(frame, (30 + i * 270, 480), frame)
    sheet.save(os.path.join(DESIGN, "logo_planche.png"))

    # 8. Formes pour le logo animé de l'app.
    dart_file()
    print("Logo généré dans", OUT, "et", DART)


if __name__ == "__main__":
    main()
