#!/usr/bin/env python3
# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
"""Produit police.nim : glyphes de DejaVu Sans 15 px (32..126, 160..255 et quelques signes),
en niveaux d'alpha 8 bits encodés en base64. Demande Pillow et la police DejaVu Sans."""
from PIL import ImageFont, Image, ImageDraw
import base64, os, sys
police = sys.argv[1] if len(sys.argv) > 1 else '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
F = ImageFont.truetype(police, 15)
asc, desc = F.getmetrics()
H = asc + desc
codes = list(range(32, 127)) + list(range(160, 256)) + [0x2026, 0x00B7, 0x2192, 0x2014, 0x2019, 0x0152, 0x0153, 0x20AC]
data = bytearray()
index = []
for cp in codes:
    ch = chr(cp)
    adv = int(round(F.getlength(ch)))
    bb = F.getbbox(ch)
    w = max(0, bb[2] - bb[0])
    h = max(0, bb[3] - bb[1])
    im = Image.new('L', (max(w, 1), max(h, 1)), 0)
    ImageDraw.Draw(im).text((-bb[0], -bb[1]), ch, font=F, fill=255)
    px = im.tobytes() if w and h else b''
    index.append((cp, len(data), w, h, bb[0], bb[1], adv))
    data += px
b = base64.b64encode(bytes(data)).decode()
lignes = [b[i:i + 100] for i in range(0, len(b), 100)]
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'police.nim'), 'w') as f:
    f.write('# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026\n')
    f.write('#   wdlexis+ - paquet vision : police intégrée (glyphes de DejaVu Sans 15 px, licence libre\n')
    f.write('#   Bitstream Vera / DejaVu), produite par police_vision.py (dans ce dossier).\n\n')
    f.write('const\n  HauteurPolice* = %d\n  AscentPolice* = %d\n' % (H, asc))
    f.write('  # code, décalage, largeur, hauteur, x, y (depuis le haut de la ligne), avance\n')
    f.write('  Glyphes*: array[%d, array[7, int32]] = [\n' % len(index))
    f.write(',\n'.join("    [%d'i32, %d, %d, %d, %d, %d, %d]" % g for g in index))
    f.write(']\n  AlphaPolice* = (\n')
    f.write('\n'.join('    "%s" &' % l for l in lignes[:-1]) + '\n    "%s")\n' % lignes[-1])
