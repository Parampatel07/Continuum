"""Assemble frames/ + frames.json (from shoot.js) into demo.gif. Needs Pillow."""
import json
from PIL import Image
F = json.load(open('frames.json'))
imgs = [Image.open('frames/' + f).convert('RGB') for f, _ in F]
pal = imgs[-1].quantize(colors=128, method=Image.Quantize.MEDIANCUT)
q = [im.quantize(palette=pal, dither=Image.Dither.NONE) for im in imgs]
q[0].save('demo.gif', save_all=True, append_images=q[1:], duration=[ms for _, ms in F], loop=0, optimize=True, disposal=1)
