#!/bin/zsh
# Redraws the README screenshots in docs/. Needs ImageMagick (brew install imagemagick).
set -e
cd "${0:A:h:h}"
tmp=$(mktemp -d)
swift run -c release MK67 --snapshot $tmp
for tab in Effects Paint Remap Shortcuts; do
    for look in 0:dark 1:light; do
        in=$tmp/$tab-${look%:*}.png
        size=$(magick identify -format '%w,%h' $in)
        # Rounded window corners and a soft shadow, as on a real desktop.
        magick $in \( -size ${size/,/x} xc:black -fill white -draw "roundrectangle 0,0,$((${size%,*} - 1)),$((${size#*,} - 1)),28,28" \) \
            -alpha off -compose CopyOpacity -composite \
            \( +clone -background black -shadow 35x22+0+14 \) +swap -background none -compose Over -layers merge +repage \
            -strip docs/${(L)tab}-${look#*:}.png
    done
done
rm -r $tmp
