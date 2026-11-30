#!/bin/bash

# Create placeholder images using ImageMagick or sips (macOS built-in)

# The Alchemist - Orange/Gold theme
sips -z 400 300 -s format png /System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/BookIcon.icns --out the_alchemist.imageset/the_alchemist.png 2>/dev/null || \
convert -size 300x400 xc:"#FF8C42" -gravity center -pointsize 32 -fill white -annotate +0+0 "The\nAlchemist" the_alchemist.imageset/the_alchemist.png 2>/dev/null || \
python3 << 'PYTHON'
from PIL import Image, ImageDraw, ImageFont
img = Image.new('RGB', (300, 400), color='#FF8C42')
d = ImageDraw.Draw(img)
d.text((150, 200), "The\nAlchemist", fill='white', anchor='mm')
img.save('the_alchemist.imageset/the_alchemist.png')
PYTHON

# Educated - Blue theme
python3 << 'PYTHON'
from PIL import Image, ImageDraw, ImageFont
img = Image.new('RGB', (300, 400), color='#4A90E2')
d = ImageDraw.Draw(img)
d.text((150, 200), "Educated", fill='white', anchor='mm')
img.save('educated.imageset/educated.png')
PYTHON

# Sapiens - Green theme
python3 << 'PYTHON'
from PIL import Image, ImageDraw, ImageFont
img = Image.new('RGB', (300, 400), color='#50C878')
d = ImageDraw.Draw(img)
d.text((150, 200), "Sapiens", fill='white', anchor='mm')
img.save('sapiens.imageset/sapiens.png')
PYTHON

echo "✅ Placeholder images created"
