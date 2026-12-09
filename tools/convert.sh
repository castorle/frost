#!/bin/sh
# Conversions du clic droit de Thunar (menus « Convertir l'image / le son / la vidéo »,
# posés par tools/install-thunar-actions.sh). Usage : convert.sh <cible> <fichier>...
# Le résultat est écrit à côté de l'original, qui n'est jamais écrasé. Une notification
# suit l'avancement ; les erreurs vont dans ~/.local/state/frost/conversion.log.
cible=$1
shift
[ $# -gt 0 ] || exit 0

log=$HOME/.local/state/frost/conversion.log
mkdir -p "$(dirname "$log")"

# libre <base> <ext> : premier nom libre parmi « base.ext », « base (2).ext »…
libre() {
    out="$1.$2"
    i=2
    while [ -e "$out" ]; do
        out="$1 ($i).$2"
        i=$((i + 1))
    done
    printf '%s' "$out"
}

ff() { ffmpeg -nostdin -hide_banner -loglevel error -n -i "$f" "$@"; }

convertir() {
    base=${f%.*}
    case $cible in
        png|jpg|webp|avif)
            # Sans le module (libheif pour l'AVIF), magick écrirait un JPEG renommé
            if [ "$cible" = avif ] && ! magick -list format | grep -qE '^ *AVIF\*? +[A-Z0-9]+ +rw'; then
                echo "AVIF non pris en charge par ImageMagick : installer libheif" >&2
                return 1
            fi
            out=$(libre "$base" "$cible")
            magick "$f" -auto-orient -quality 90 "$out" ;;
        image-moitie)
            ext=${f##*.}
            out=$(libre "$base (réduite)" "$ext")
            magick "$f" -auto-orient -resize 50% "$out" ;;
        mp3)
            out=$(libre "$base" mp3)
            ff -vn -map_metadata 0 -c:a libmp3lame -q:a 2 "$out" ;;
        flac)
            out=$(libre "$base" flac)
            ff -vn -map_metadata 0 -c:a flac "$out" ;;
        opus)
            out=$(libre "$base" opus)
            ff -vn -map_metadata 0 -c:a libopus -b:a 160k "$out" ;;
        wav)
            out=$(libre "$base" wav)
            ff -vn -c:a pcm_s16le "$out" ;;
        mp4)
            out=$(libre "$base" mp4)
            ff -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p \
               -c:a aac -b:a 192k -movflags +faststart "$out" ;;
        webm)
            out=$(libre "$base" webm)
            ff -c:v libvpx-vp9 -crf 32 -b:v 0 -row-mt 1 -c:a libopus -b:a 128k "$out" ;;
        mkv)
            # Changement de conteneur seul : instantané, sans perte
            out=$(libre "$base" mkv)
            ff -map 0 -c copy "$out" ;;
        video-compressee)
            out=$(libre "$base (compressée)" mp4)
            ff -c:v libx264 -preset slow -crf 28 -pix_fmt yuv420p \
               -c:a aac -b:a 128k -movflags +faststart "$out" ;;
        video-720p)
            out=$(libre "$base (720p)" mp4)
            ff -vf "scale=-2:'min(720,ih)'" -c:v libx264 -preset medium -crf 22 \
               -pix_fmt yuv420p -c:a aac -b:a 160k -movflags +faststart "$out" ;;
        gif)
            out=$(libre "$base" gif)
            ff -vf "fps=12,scale='min(480,iw)':-2:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse" \
               -loop 0 "$out" ;;
        video-son)
            out=$(libre "$base" mp3)
            ff -vn -map_metadata 0 -c:a libmp3lame -q:a 2 "$out" ;;
        *)
            echo "cible inconnue : $cible" >&2
            return 1 ;;
    esac
}

total=$#
ok=0
echec=""
id=$(notify-send -p -a Conversion -i view-refresh "Conversion en cours" "$total fichier(s)…")
n=0
for f in "$@"; do
    n=$((n + 1))
    out=""
    notify-send -r "$id" -a Conversion -i view-refresh "Conversion en cours ($n/$total)" "${f##*/}"
    if convertir 2>>"$log"; then
        ok=$((ok + 1))
    else
        printf '[%s] échec : %s (%s)\n' "$(date '+%F %T')" "$f" "$cible" >>"$log"
        [ -n "$out" ] && [ -e "$out" ] && rm -f "$out"
        echec="$echec${f##*/}\n"
    fi
done

if [ -z "$echec" ]; then
    notify-send -r "$id" -a Conversion -i emblem-ok-symbolic "Conversion terminée" "$ok fichier(s) converti(s)"
else
    notify-send -r "$id" -u critical -a Conversion -i dialog-error \
        "Conversion : $((total - ok)) échec(s)" "$(printf '%b' "$echec")Détails : ~/.local/state/frost/conversion.log"
fi
