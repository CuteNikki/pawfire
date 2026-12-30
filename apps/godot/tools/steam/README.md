# Pawfire at Steam

`export-steam.sh` makes the version for Steam: the same game, but it talks to Steam, and only Steam brings newer ones. Without Steam running,
it still works, just without what Steam adds.

## Once

1. Put the App ID and the ID of each depot into `app.json`. They're in [Steamworks](https://partner.steamgames.com): the app's page, and
   SteamPipe > Depots. There's one depot for Windows and one for Linux, each only for its system. 480 is Steam's own test app: the game runs
   with it, but can't be uploaded.
2. Launch options, under Installation > General: `Pawfire.exe` for Windows, and `Pawfire.x86_64` for Linux + SteamOS. No arguments.
3. On the same page, switch on "Use launch command line". **The game isn't safe without it:** what a friend's "Join game" starts it with could be
   anything then. The game itself only takes the camp from that (`game/arguments.gd`), but Godot's own arguments still work, such as `--log-file` and
   `--write-movie`, which write to any file. With the setting, none of it gets to the program, and only the game reads which camp it is. Friends also join
   without Steam asking them about arguments first.
4. Under Installation > Linux Runtime, pick the newest one. The voice chat needs glibc 2.38, which older ones don't have.
5. Under Community > Rich Presence, upload `presence.vdf`. Without it, friends see that someone plays, but not where.
   [Steam's test page](https://steamcommunity.com/dev/testrichpresence) says what it makes of your own status.
6. Before anyone can sign in with Steam, the website has to say so: its privacy policy, terms and help have to be live with what they say about Steam
   and the Steam ID, in `apps/web`. The game links to them right where people sign in.
7. Only then, for signing in, make a Web API key: Users & Permissions > Manage Groups, a group with the app in it, Create WebAPI Key. It goes into the server's
   `.env` as `STEAM_KEY`, next to `STEAM_APP_ID`, and nowhere else.
8. Get [steamcmd](https://developer.valvesoftware.com/wiki/SteamCMD) from Valve or your system.

Each of these settings only counts after Publish in Steamworks.

## Each time

```sh
./export-steam.sh
tools/steam/upload.sh ACCOUNT --preview
tools/steam/upload.sh ACCOUNT
```

`ACCOUNT` is a Steam account that may edit the app and publish changes. Valve recommends one that's only for this. steamcmd asks for its password
and Steam Guard code itself, and remembers them. Never write the password behind the name.

The build is then under SteamPipe > Builds. Set it live on a branch with a password first, try it from Steam, and then on `default`.
Upload from Linux: Windows doesn't know which files can be started.

A new version has to go to the server first if it changes what the two say to each other, as Steam brings it to everyone within hours.

## What's in here

| File                      | What it is                                                                                                                     |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| `app.json`                | The App ID and the depots, the only place for them                                                                             |
| `library.sh`              | Gets [GodotSteam](https://codeberg.org/godotsteam/godotsteam) (MIT) and Valve's library for `library/`, which stays out of git |
| `godotsteam.gdextension`  | How the game loads them, only in this version                                                                                  |
| `presence.vdf`            | The words that friends see in Steam                                                                                            |
| `scripts.ts`, `upload.sh` | What steamcmd goes by, and the upload                                                                                          |

Valve lets its library go along with a game, but not into a public repository
([SDK agreement, 1.1](https://partner.steamgames.com/documentation/sdk_access_agreement)).
What the game does with it is in `game/net/steam`, and the tests are `tests/steam*.gd`.
