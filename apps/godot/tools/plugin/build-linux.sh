# Builds godot-livekit v0.4.0 with permissions.patch for Linux: in its folder, inside ubuntu:24.04 with g++ and scons.
# Needs godot-cpp (godot-4.5-stable) and livekit-sdk (ubuntu-22.04-x64 1.13.1, local_participant.h patched as in build.sh) there.
cd godot-cpp && scons -j12 platform=linux target=template_release arch=x86_64 > /tmp/a 2>&1 || { tail -20 /tmp/a; exit 1; }
cd .. && scons -j12 platform=linux arch=x86_64 screen_capture=no > /tmp/b 2>&1 || { tail -30 /tmp/b; exit 1; }; tail -3 /tmp/b
