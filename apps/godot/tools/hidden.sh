#!/bin/sh
# tools/hidden.sh COMMAND...: runs something that needs a graphics card on a desktop of its own that nobody sees, with KDE's kwin.
# HIDDEN_SIZE="2560 1600" says how large that is.
size=${HIDDEN_SIZE:-1280 720}
runs=$(mktemp -d) || exit 1
trap 'rm -rf "$runs"' EXIT
chmod 700 "$runs"
# Nothing else gets started there, like the programs that a real desktop begins with
cat > "$runs/bus.conf" <<END
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>session</type>
  <listen>unix:tmpdir=/tmp</listen>
  <auth>EXTERNAL</auth>
  <policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy>
</busconfig>
END
{
  echo "#!/bin/sh"
  echo "cd '$PWD' || exit 1"
  for word in "$@"; do printf "'%s' " "$(printf %s "$word" | sed "s/'/'\\\\''/g")"; done
  echo "> '$runs/said' 2>&1"
  echo "echo \$? > '$runs/end'"
} > "$runs/do.sh"
chmod +x "$runs/do.sh"
# Without the real one's names, or it would open there
env -u DISPLAY -u WAYLAND_DISPLAY XDG_RUNTIME_DIR="$runs" dbus-run-session --config-file="$runs/bus.conf" -- \
  kwin_wayland --virtual --width ${size% *} --height ${size#* } --no-lockscreen --socket hidden --exit-with-session "$runs/do.sh" > /dev/null 2>&1 < /dev/null
cat "$runs/said"
exit "$(cat "$runs/end" 2>/dev/null || echo 1)"
