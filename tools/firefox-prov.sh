#!/usr/bin/bash
# Tries goblincakes-firefox-wait with stand-ins for notify-send, nmcli, systemctl and flatpak (nothing on the computer changes)
script=$(cd "$(dirname "$0")/.." && pwd)/files/system/usr/libexec/goblincakes-firefox-wait
bad=0
case_() { # name, network, service state, exit time, Firefox (there|later|never), already done, answer, wanted lines
    local t; t=$(mktemp -d); mkdir -p "$t/bin" "$t/state/goblincakes"
    printf '#!/bin/bash\nfor a; do case $a in Firefox*) echo "$a" >>%q/log;; esac; done\ncase "$*" in *--wait*) echo "%s";; esac\n' "$t" "$7" >"$t/bin/notify-send"
    printf '#!/bin/bash\necho %s\n' "$2" >"$t/bin/nmcli"
    printf '#!/bin/bash\nprintf "ActiveState=%s\\nExecMainExitTimestampMonotonic=%s\\n"\n' "$3" "$4" >"$t/bin/systemctl"
    printf '#!/bin/bash\necho "startar $3$2" >>%q/log\n' "$t" >"$t/bin/flatpak"
    chmod +x "$t"/bin/*; touch "$t/log"
    [ "$6" = done ] && touch "$t/state/goblincakes/firefox-klar"
    [ "$5" = there ] && touch "$t/ff"
    [ "$5" = later ] && (sleep 0.6; touch "$t/ff") &
    PATH="$t/bin:$PATH" XDG_STATE_HOME=$t/state GOBLINCAKES_FF_DESKTOP=$t/ff GOBLINCAKES_FF_PAUSE=0.1 timeout 5 bash "$script"
    local got flag=nej; got=$(paste -sd'|' "$t/log"); [ -e "$t/state/goblincakes/firefox-klar" ] && flag=ja
    if [ "$got · $flag" = "$8" ]; then echo "  rätt  $1"; else echo "  FEL   $1: fick '$got · $flag', väntade '$8'"; bad=1; fi
    wait; rm -r "$t"
}
case_ "finns redan (befintlig dator)" full inactive 5 there "" "" " · ja"
case_ "borttagen senare" full inactive 5 never done "" " · ja"
case_ "hämtas, sedan klar" full activating 0 later "" "" "Firefox hämtas|Firefox är klar · ja"
case_ "klar, Öppna tryckt" full activating 0 later "" open "Firefox hämtas|Firefox är klar|startar org.mozilla.firefox · ja"
case_ "tjänsten har inte startat än" full inactive 0 later "" "" "Firefox hämtas|Firefox är klar · ja"
case_ "utan internet" none failed 9 never "" "" "Firefox kan inte hämtas utan internet · nej"
case_ "utan internet först, sedan klar" none activating 0 later "" "" "Firefox kan inte hämtas utan internet|Firefox är klar · ja"
case_ "hämtningen gick fel" full failed 9 never "" "" "Firefox kunde inte hämtas · nej"
exit $bad
