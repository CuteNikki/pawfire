# How the game works

What the rules are and why, for those who work on Pawfire. For players, there's the [guide](https://pawfire.xyz/guide).

## Around the fire

The big island has smaller camps to find: a grove, a meadow, a cove by the sea and a lookout, each with a way that leads there. Their
fires are out until someone lights them with F, and go out again a while after everyone has left. The one in the middle always burns.
Whoever gets stuck can go back to it, with 'Back to the fire' in the menu or `/respawn`. The tables with board games are only on the big island.

At the fire, F puts something on a stick: a marshmallow, stick bread, a sausage, corn, mushrooms, or the fish on your rod. It
takes 9 to 15 seconds to be just right, and burns if you forget it. Off the fire it can be eaten, or shared with someone
next to you.

## Commands

Nearly everything can be typed as well: `/wave` and all other emotes, `/dance disco`, `/pat @name`, `/hug @name`, `/light`, `/floatie`,
`/snowball`, `/cook corn`, `/map`, `/players` and `/photo`. `/me looks at the stars` tells everyone what you do, `/afk` that you're away,
and `/roll` and `/flip` leave it to luck. `/camp` says which camp this is, `/camp` with a code goes to another one, and `/invite` copies the link. Whoever opens that is right at the camp, in the program if they have it open.

`/help` shows all of them in groups. `/help people` or a click leads into one, and `/help snow` finds whatever has to do with snow. Picking one writes it
into the chat, where it says what comes next. While typing, the arrows go through the suggestions, Tab or Enter picks one, and Escape leads back.
After a `/` alone, the last few that were used come first. With nothing typed, the arrows bring back what was sent before, with whom it was for.

## Time, weather and seasons

A day at the camp takes 20 minutes. `/time` in the chat tells what time it is, and `/time night`, `/time 18:30`, `/time stop`
or `/time go` changes it for everyone there. `/time Tokyo`, or another big city, lets the camp follow the real time there, and `/time here`
your own. The weather comes and goes by itself: `/weather` tells what it's like, and `/weather snow`,
`/weather blizzard`, `/weather rain`, `/weather storm`, `/weather fog`, `/weather cloudy` or `/weather clear` picks one for everyone.
Some nights have an aurora, and `/weather aurora` brings one up. `/weather stop` keeps it from changing and `/weather go` lets it go on. The seasons follow the calendar, with their
own colors and weather, and `/season` does the same for them: `spring`, `summer`, `fall`, `winter`, `valentines`, `easter`, `pride`, `halloween`, `christmas`, `newyear`,
`stop` and `go`.

`/gamerules` lists what goes on by itself and how fast: `timeCycle`, `dayMinutes`, `weatherCycle`, `weatherMinutes`,
`seasonCycle`, `seasonDays` and `auroras`. `/gamerules dayMinutes 60` makes a day an hour long, and `/gamerules seasonDays 3` brings a new
season every three days at the camp instead of following the calendar. `/gamerules auroras always` brings northern lights every night, in
any weather.

All of this is for the camp's owner, and in the menu as well, under Camp. With a database (see [Accounts](development.md#accounts)) the camp is still
like that after the server has started again, and time has gone on meanwhile.

## Settings and sounds

Settings > Graphics has what matters for slower computers, such as resolution, shadows, plants and frame rate.
If the game doesn't run smoothly and nothing was picked there yet, it goes down with the quality by itself.
The benchmark there plays through all kinds of places, weather and crowds, who write and talk too, by itself, in
about five minutes. Its report says how fast each of them ran, what every slow moment went to, and what each part of the game costs. With a problem
that only one device has, a copy of that is the best place to start.
Settings > View is about how you like to see the world: a time, weather and season of your own, brightness, colors, and light or dark menus.
Settings > Controls has the keys, how fast looking around and zooming go,
the field of view, looking up and down the other way around, and running with one press instead of holding a key. Controllers have a sensitivity, a dead zone,
vibration and swapped sticks there. On phones it's about the stick and the buttons: which thumb walks, whether the stick stays in its corner, and their size and visibility.

Everything makes a sound: steps on whatever is under them, bushes, water, the animals that are out, weather, menus and messages.
Some of it is made in code, and what's hard to make is recorded: [made/sounds](../apps/godot/made/sounds/README.md) says where from.
Settings > Audio says how loud nature, steps, messages, menus and the music are. Single sounds, such as collar bells or waves, can be turned off there.

## Camps

Everyone's camp is always open, and belongs to nobody. It's on a huge island, with room for 100 players.
Whoever signs in can make one camp of their own under Camps: its
name, how many fit in, whether it's on the list or only for those with an invite, and what the time and weather are like.
The list says whether there's voice chat and how big the island is, and shows its map.
Friends get there with its code of six letters and numbers or the link from Escape > Camp, also without an account unless the
owner only lets in players who have one. The owner can get a new code right there: the old one is then like one that never was, while
whoever is at the camp stays, and gets back in after losing the connection.

Only its owner can change a camp: there, in the menu or with the commands above, or from anywhere under Your camp in the menu that
the game opens with. Going to another camp works from Escape > Other
camps. On a server without accounts there's only the one camp, and anyone there can change it.

## Islands

Every camp is on an island of its own, which is small, medium, large or huge, round, long, around a bay or with arms into the sea,
full of woods or mostly meadows. All have a lookout, a beach and a dock, and nearly all a river or a lagoon with a bridge. Docks are
as long as it takes to get to deep water, and larger islands have a big one where the sea is wide open. A number decides what an
island looks like, its seed: the same one always makes the same island of each size, down to the last tree. Large and huge ones have
smaller camps to find as well. Owners look through others on the map under Escape > Camp > Island and take everyone there, or type in
the seed of an island that they liked. `/seed` tells the one of this island, and `/seed new` or `/seed 123456` goes to another.

There are places to find, more of them on larger islands: an old tree with lanterns and a bench around it, a ring of standing stones,
a hot spring to sit in, a field of flowers, a grove of birches, a stranded boat and a lighthouse. Many islands have a tiny one next to
them with a fire and one of those places, which only those with a floatie get to.

Nothing of an island is stored or sent but its size and its seed. The server and every game grow it by themselves, from
[land.ts](../packages/shared/src/land/land.ts) and [land.gd](../apps/godot/game/shared/land.gd), with math that has the same result everywhere
([exact.ts](../packages/shared/src/math/exact.ts)).

## Friends

Players with an account can be friends: interact with someone (E), find them in the list of players (Tab), or type `/friend add @name`.
Escape > Friends shows who is online and at which camp, to join them there or to invite them. At a camp that is only for those with
an invite, friends just see that someone is online. They see each other's characters, never the names at Discord.

Friends can write to each other from any camp, and from the menu that the game opens with: with Message under Friends, or with `/w @name`,
as for whispers to anyone at the same camp. It only gets to those who are online, and nothing of it is saved.

Players with an account can also block someone, from the same places or with `/block @name`. That keeps them out of your camp and hides what they write. The two can't pat or
hug each other or hear each other's voice, they can't ask to be friends either, and they aren't told. If it's a guest who is blocked, it lasts a day: the server knows them by an id their
game gives itself and by their IP address, which it only keeps in memory. That also keeps someone with a blocked account from coming back
as a guest.

## Parties

Up to 8 players can stay together in a party, at whichever camps they are. Guests can too, on servers that have accounts: the server knows
them by the random id their game made up, as it does for blocks. Party in the menu, also in the one that the game opens with, or `/party create` starts one, and
inviting someone does too: the interact wheel, the list of players and `/party invite @name` ask anyone at the same camp, and friends
wherever they are. The leader can also make it public (`/party public`, and `/party private` again). Then it shows under Escape > Party for
everyone, and anyone can join there or with `/party join @name`, except those the leader took out.

When the leader goes to another camp, or to the first one from the menu, everyone goes along, also to private ones, unless they have turned that off for themselves. The leader
can call everyone (`/party warp`), have someone else lead (`/party promote @name`), take someone out (`/party kick @name`) and end the party
(`/party disband`). The others go to the leader with `/party go`, or with Join next to them, if they were called there or see where that is. Hold B to talk only to your party, or write to it with `/pc`, also from the menu
that the game opens with. Parties last as long as their members have the game open.

## Moderation

Whoever is listed in `DEVELOPERS` looks after the whole game, by their IDs at Discord (turn on Discord's Settings > Advanced > Developer
Mode, then right-click a name and copy the user ID). Developers pick game moderators under Escape > Game moderation > Tools, and only there: a
window says what it means for the whole game, and wants the name typed before it does anything. A shield beside their name shows who is one,
which nobody can fake. Everyone who looks after the game hears when someone is picked or removed.

Both warn, kick and ban: from writing, from talking or from the whole game, for an hour or for good, with a reason that the player gets to
read. That's in the interact wheel, in the list of players and under Escape > Game moderation, which also has what players reported, who plays at
which camp, and everything that was done. They can fly (G), be invisible (H), go to anyone at any camp (`/goto @name`) and bring someone at
the same camp to them (`/bring @name`). Nobody can do any of that to someone of their own rank or above. Only developers write to everyone
who plays (`/announce`), and decide on everyone's camp under Escape > Camp: its name and tags, voice chat, how many fit in, whether guests can come, and the time, weather and season.

Bans are for the account at Discord and at Steam, both if the player has connected them, so deleting the account at Pawfire doesn't end them, and coming back as a guest doesn't either. Guests are
known by the id their game made up, and by their IP address for a day, which is only kept in memory.

A few hateful words get to nobody, wherever they are written. The server looks for them however they are spelled, and whoever writes one can't
write for an hour. That's a ban like any other: it's by "Automatic", has what they tried to write, and can be ended under Escape > Game
moderation > Bans. Unlike those that people give, it's only for the account and the browser, never for the IP address, as others may be there
who did nothing. Several from one address are one entry in the list, and ending it ends all of them. If it may be a coincidence, such as with
spaces between the letters, or a word that has another meaning as well, the line only isn't sent. The words are in
`apps/server/src/words/hateful-words.ts`, with what belongs in there and what doesn't. Those who look after the game are never banned by it.
Names of players and camps can't have them either, apart from the few that are names, such as Kike. Whoever has one like that already is Someone for the others, until they pick another.

Everyone can report someone at the same camp. The report has what they wrote last, as far as whoever reports them could read it. Join unseen,
next to a report, takes whoever looks into it right next to that player, wherever they are, without anyone seeing it. If the report is about
the voice chat, they also hear those around them, until they show themselves, go somewhere else or the report is done. Otherwise nobody
hears anyone while they are invisible. Such a report also has what the player said in the voice chat a minute before and after it, if they said
anything: only their own voice, for game moderators to play until one of them is done with the report, and for two weeks at most.

Game moderation > History has everything they did for a year: warnings, kicks and bans, and who ended them, reports they dealt with, who was
picked and removed, announcements, changes to everyone's camp and where they were unseen.

Whoever runs the benchmark can share what it found. That says a lot about their device and nothing about who they are. Developers read those under
Escape > Game moderation > Tools. They stay for 90 days, and never more than the newest 200.

### At a camp

Owners can send players out of their camp, or keep them out until they let them in again under Camp > People. They can also pick up to ten
camp moderators among those who are there and have an account: in the interact wheel, in the list of players, under Camp > People or with
`/camp-moderator @name`. A tent beside their name shows who is one. That has nothing to do with the game moderators, and counts only at that
camp. Camp moderators send visitors out, keep them out and let them in again, and change the camp's name and tags, its time, weather and
season. Everything else stays with the owner, and nobody can do that to the owner, to each other or to those who look after the game.

Camp > History shows both of them who did what there in the last 90 days, and what it was like before.

## Privacy

Under Settings > Privacy, players with an account choose what their friends and their party see (the camp they are at, only that they are
online, or nothing), who can whisper to them and invite them to parties, and whether they take friend requests and invites to camps. It's
saved with their account and kept by the server, so a changed game can't get around it. Players at the same camp always see each other, a
party always knows who of it is playing, and whoever leads a party still takes it along.

The program also tells the Discord app on the same computer that someone plays Pawfire, as which animal, at which camp, how many are
there, what they're doing or where on the island they are, and how to join them. That page has switches for each of it. An invite-only camp keeps its name and its code, unless its owner
wants others to come. Other servers need another app at Discord for that, whose ID is in
[discord_status.gd](../apps/godot/game/net/discord/discord_status.gd). `bun tools/discord/check.ts` in `apps/godot` tries it with a made-up
Discord.

The version for Steam tells Steam the same but for the animal, for friends there, with the same switches. That someone plays Pawfire is something
Steam always shows, unless they change that at Steam.

## Voice chat

Players hear those who are close to them: from where they are on the screen, quieter the further away they are, and not at all from 20
meters on. Settings > Audio changes that to anything from 5 to 40 meters: how far you hear others, and how far they
hear you. Voices from further away aren't sent to anyone, not even to a changed game. A microphone beside someone's name shows that
theirs is on, and fills up with how loud they are. Hold V to talk, or keep the microphone on with Settings > Audio, where voice chat can be
turned off too. Owners can turn it off for their camp, where only parties hear each other then. The interact wheel (E), the list of players (Tab) and `/mute @name` turn off a single voice, and `/volume @name 50` makes it quieter or louder, up to 200. The microphone beside their name
stays, struck through, so you still see that they talk to others. The server keeps whom you have muted with your account.

On servers with accounts, only those who have one can talk: someone who bothers others would otherwise just be the next guest. Guests
hear everyone, though.

The game server remembers the last minute of what everyone says, for [reports](#moderation) about it. A program of its own
([listener.ts](../apps/server/src/recorder/listener.ts)) is in every voice chat for that, unseen, and keeps it only in memory. Servers without
accounts don't have it. Players agree to it with the terms on the website, which the game links to wherever they sign in if it's built with
the website's address in `SITE_URL`. Recording people who haven't agreed is a crime in some countries.

How to set it up is in [development.md](development.md#voice-chat).
