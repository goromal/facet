#!/usr/bin/env bash
# Print, as a JSON array, the ids of desktop entries that shouldn't be offered on
# this desktop: OnlyShowIn without any of $XDG_CURRENT_DESKTOP, NotShowIn naming
# one of them, or a TryExec that isn't installed. Quickshell's DesktopEntries
# lists every entry regardless (GNOME Settings, for one, refuses to start here).
set -u

IFS=: read -r -a current <<< "${XDG_CURRENT_DESKTOP:-}"
IFS=: read -r -a dirs <<< "${XDG_DATA_HOME:-$HOME/.local/share}:${XDG_DATA_DIRS:-/run/current-system/sw/share}"

# Value of KEY in the [Desktop Entry] group of FILE.
key() {
    awk -v k="$2" -F= '
        /^\[/ { main = ($0 == "[Desktop Entry]") }
        main && $1 == k { sub(/^[^=]*=/, ""); print; exit }
    ' "$1"
}

declare -A seen
hidden=()
for d in "${dirs[@]}"; do
    for f in "$d"/applications/*.desktop; do
        [[ -f $f ]] || continue
        id=$(basename "$f" .desktop)
        # The first entry with an id in XDG order is the one that counts.
        [[ -n ${seen[$id]:-} ]] && continue
        seen[$id]=1

        hide=0
        only=$(key "$f" OnlyShowIn)
        if [[ -n $only ]]; then
            hide=1
            for c in "${current[@]}"; do [[ ";$only;" == *";$c;"* ]] && hide=0; done
        fi
        notshow=$(key "$f" NotShowIn)
        for c in "${current[@]}"; do [[ -n $c && ";$notshow;" == *";$c;"* ]] && hide=1; done
        tryexec=$(key "$f" TryExec)
        [[ -n $tryexec ]] && ! command -v "$tryexec" > /dev/null 2>&1 && hide=1

        ((hide)) && hidden+=("\"$id\"")
    done
done

(IFS=,; echo "[${hidden[*]}]")
