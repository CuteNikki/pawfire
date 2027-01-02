import type { Film } from './facts';

/** What an article is about: a new version of the game, or anything else. */
export type Kind = 'update' | 'news';

/** What changed with a version, in the order that it's listed. */
export const CHANGES = ['new', 'better', 'fixed'] as const;
export type Change = (typeof CHANGES)[number];

interface Part {
  title: string;
  /** One paragraph, or several. */
  text: string | readonly string[];
  film?: Film;
}

export interface Article {
  /** Its address. Links to it are out there, so it stays. */
  id: string;
  kind: Kind;
  /** YYYY-MM-DD. */
  date: string;
  title: string;
  /** What it says first, and all that the list of news says about it. */
  text: string;
  /** What it shows first. Without one, it's the picture that lists and links have of it, from branding/src/share.ts. */
  film?: Film;
  parts?: readonly Part[];
  /** Which version it was. */
  build?: number;
  changes?: Partial<Record<Change, readonly string[]>>;
}

/** The newest first. */
export const NEWS: readonly Article[] = [
  {
    id: 'easier-chat',
    kind: 'update',
    date: '2027-01-01',
    title: 'Easier to chat',
    text: 'The first update of the year is about all the small things between you and your friends: finding the right command, writing to the right person, and a new code for your camp when the old one got around.',
    film: 'talking',
    parts: [
      {
        title: 'Commands that help you along',
        text: [
          'There are a lot of commands by now, and nobody knows all of them. So the chat says what comes next while you type, and suggests names and words that fit. If you type /dnace, it asks whether you meant /dance.',
          '/help shows everything in groups now, instead of one long list.',
        ],
      },
      {
        title: 'What you said before',
        text: 'Press the arrow up in the chat, and it brings back what you sent before, together with who it was for. A whisper stays a whisper, so nothing that was meant for one friend ends up with everyone.',
      },
      {
        title: 'A new code for your camp',
        text: "Did your camp's code end up with people you don't know? Get a new one in the menu. The old code and its links stop working, and everyone who's there stays.",
      },
      {
        title: 'Two Mochis at one fire',
        text: 'Two players with the same name can be told apart now: in the chat, in the list of players and above their heads. That also goes for commands, which ask who you mean.',
      },
      {
        title: 'Playing from the couch',
        text: 'With a controller, the D-pad works in the wheels and on game boards, and you always see where you are in a menu.',
      },
    ],
    build: 3151,
    changes: {
      new: [
        'The chat says what comes next in a command, and what a wrong one was probably meant to be.',
        'Arrow up in the chat brings back what you sent before.',
        'A new code for your camp, whenever you need one.',
        'Two players with the same name can be told apart.',
        'You can make snowballs from the patches on the ways and by the fire.',
      ],
      better: [
        'With a controller, the D-pad works in the wheels and on game boards.',
        'The camera stays as far away as you zoomed it, also the next time you play.',
        'Foam and rings on the water glow in the light of a fire.',
        'Nothing blocks your view anymore when you arrive at a camp.',
        'Flying at full speed ends with a short glide.',
      ],
      fixed: [
        'On phones, no button or tab is cut off anymore, and Done only closes the keyboard.',
        'After letting a catch go, you look at the water again.',
        'The islands far away reach down to the sea, and no line runs across the sky at sunset.',
        'Pictures from Discord that failed to load come later by themselves.',
      ],
    },
  },
  {
    id: 'kinder-camps',
    kind: 'update',
    date: '2026-12-31',
    title: 'Kinder camps',
    text: "A campfire is only cozy if nobody has to be afraid of the next message. This update keeps hateful words out, and makes sure that what you whisper stays between you and your friend. And it's just in time for the fireworks.",
    film: 'hug',
    parts: [
      {
        title: 'Words nobody has to read',
        text: [
          "Hateful words aren't sent anymore. Whoever writes one can't write at all for an hour, and names of players and camps can't have them either.",
          'Nobody should lose an hour over a typo, so it knows a lot of harmless words that only look alike, from books to Niagara, and real names too. If it ever gets you wrongly, write to us, and a person looks at it.',
        ],
      },
      {
        title: 'Whispers that arrive',
        text: "What you write to a friend or your party can't end up with everyone by mistake anymore, not even if they leave while you type. If a whisper didn't arrive, you're told. And /r always answers the person who really wrote to you last.",
      },
      {
        title: 'Your controller, your buttons',
        text: 'The game shows the buttons of the controller you hold: PlayStation, Xbox, Nintendo, Steam and more, twelve kinds in all. If yours is taken for another one, pick it in Settings > Controls.',
      },
      {
        title: 'Midnight',
        text: "When your clock strikes twelve on New Year's Eve, a row of big fireworks goes up all around the camp. Fog and blizzards stay away for that night, so that everyone can see them.",
      },
    ],
    build: 2907,
    changes: {
      new: [
        'Hateful words are stopped before anyone reads them, in the chat and in names.',
        'The buttons of your own controller, everywhere in the game.',
        'Big fireworks at midnight on New Year.',
        "A friend's invitation to their camp is one press away.",
        '/party go takes you to the leader of your party.',
      ],
      better: [
        'While the game loads, one percentage counts everything and only goes up.',
        'A board game goes on after a lost connection.',
        'Whoever is sent out of a camp gets to read why.',
      ],
      fixed: [
        'In the browser, the game no longer needs more and more memory the longer you play.',
        'On iPhones, striped and dotted clothes have no thin lines all over them anymore.',
        "Lamps don't blink, and snow stays white next to a lantern.",
        'Nobody stands up in the middle of the air when they fly over a tree.',
      ],
    },
  },
  {
    id: 'program',
    kind: 'news',
    date: '2026-12-30',
    title: 'Pawfire for your computer',
    text: 'You can now have Pawfire as a program, for Windows, Mac and Linux. It runs more smoothly than in a browser, it starts within seconds, and it can tell your friends on Discord where to find you.',
    parts: [
      {
        title: 'Why a program?',
        text: [
          'A browser is the quickest way to the fire, and it stays that way. But it keeps a game at a distance from your graphics card. The program talks to it directly, so the game stays smooth, also at a full camp.',
          'You download it once. After that, it looks for a new version whenever it starts, and gets it by itself.',
        ],
      },
      {
        title: 'The same fire for everyone',
        text: 'Program or browser, computer or phone: everyone meets on the same islands. Sign in with Discord in both, and your characters, catches, friends and camp are the same. That takes only one click now, without typing a code.',
        film: 'crowd',
      },
      {
        title: 'Discord knows where you are',
        text: [
          "If Discord is open, your profile there shows that you're at Pawfire: your animal, the camp, and what you're doing, such as fishing or sitting by the fire. At camps that are open for everyone, friends get a button that brings them right to you.",
          'You decide how much of that is shown. In Settings > Privacy, there is a switch for each part, and one to turn it all off. The names of invite-only camps are never shown.',
        ],
      },
      {
        title: 'For Macs, too',
        text: "The one for Macs is the youngest of the three. Your Mac says that it couldn't check it, as we aren't registered with Apple. The Download page shows you how to open it anyway. If something doesn't work, write to us, and keep playing in your browser until it's fixed.",
      },
    ],
  },
  {
    id: 'rebuilt',
    kind: 'update',
    date: '2026-12-30',
    title: 'Pawfire, built anew',
    text: 'We took the whole game apart and built it again, from the first blade of grass to the last button. It runs more smoothly, phones last longer, and your animal feels more alive. Your characters, catches, friends and camp are all still there.',
    film: 'fishing',
    parts: [
      {
        title: 'Why start over?',
        text: [
          "The first Pawfire was made for browsers, and only for them. It was cozy, but on phones it got slower the longer you sat there, and it couldn't become a program of its own.",
          'So we built it a second time, next to the first one, and compared them picture by picture until it felt like the same place. Then we kept going.',
        ],
      },
      {
        title: 'More alive',
        text: [
          'Arms have elbows now, and knees bend when you land. You swim with real strokes. In a storm, your animal braces itself against the wind, and on a hot day it fans itself by the fire.',
          "It also notices things: a bird that lands close by, lightning, northern lights, or a friend who just arrived. And if you don't touch anything for a while, it starts to blink, yawns, nods, and falls asleep where it is.",
        ],
        film: 'dancing',
      },
      {
        title: 'The same on every screen',
        text: 'When a bird lands on the log, it lands there for everybody. The same goes for each falling leaf, each flash of lightning and each drop that hisses in the fire. So "did you see that?" always has an answer.',
      },
      {
        title: 'On your phone',
        text: 'Phones get warm, and then they slow down. We sat down at the fire with a phone again and again, to find out what made it work so hard. The light of the fire was the worst of it. Now it lasts longer, and still looks warm.',
        film: 'phone',
      },
    ],
    changes: {
      new: [
        'Your animal dozes off when nothing happens, in its own way.',
        'Animals notice birds, butterflies, fireworks, northern lights and each other.',
        'Three dots above someone who is writing, and /afk for when you are away.',
        'Music at sunrise, at nightfall and when it begins to snow.',
        'A benchmark in Settings > Graphics that finds out how well your device does.',
        'You can download your data or delete your account in Settings > Privacy.',
      ],
      better: [
        'Fire, smoke, water and snow look nicer.',
        'Swimming, landing, crouching and hugging have new movements.',
        'Fireworks curve, fall and glitter, and you hear them later the further away they are.',
        'A tent keeps about half of the weather out, and each roof sounds different in the rain.',
        'The camera moves aside when something would be in the way.',
      ],
      fixed: [
        "Nobody's arms go through their head anymore.",
        'You stand on roofs instead of sinking into them.',
        "Collar bells of those you can't see no longer ring by themselves.",
      ],
    },
  },
  {
    id: 'wardrobe',
    kind: 'update',
    date: '2026-12-30',
    title: 'A bigger wardrobe',
    text: "There's a lot of new things to put on: eight pieces of clothing, more hats than one head can carry, glasses, masks, and for the first time something for your back. Everything comes in any color, and all of it is free.",
    film: 'wardrobe',
    parts: [
      {
        title: 'From pajamas to dragon',
        text: 'There is a hoodie, pajamas, a dress, a festival robe, a puffer vest, a sailor top, a winter coat, and a dragon onesie. They fit all thirteen animals, which took a while: a deer has other shoulders than a mouse, and every tail needs its own way out.',
      },
      {
        title: 'Up on your head',
        text: 'A party hat, a crown, a witch hat, antennae, a little sprout, a ribbon, a tiara, a bucket hat, headphones, earmuffs and a chef hat. Ears go where they fit, and they still droop and perk up.',
      },
      {
        title: 'Something for your face, and for your back',
        text: 'Put on round glasses, square ones, hearts, stars or shades. Or a sleep mask, a fox mask, an eye patch, a snorkel, a plaster or a flower. On your back, there is room for wings, a cape or a backpack.',
      },
      {
        title: 'New faces',
        text: 'There are ten more kinds of eyes, from droopy to dizzy, and six new mouths. If you can\'t decide, press "Surprise me" and see who comes out.',
      },
    ],
  },
  {
    id: 'sounds',
    kind: 'news',
    date: '2026-12-29',
    title: 'How a campfire sounds',
    text: "Close your eyes at the fire, and you should still know where you are. Getting there took a few wrong turns. This is how Pawfire got its sounds, and why there's a real dog in our puddles.",
    film: 'cooking',
    parts: [
      {
        title: 'A fire is hard to fake',
        text: [
          "At first, we made every sound with code. That works well for a soft pop in a menu, but our campfire didn't pop like wood, it crinkled. So we looked for recordings of real ones. The first had something metallic in it. The second one stayed. We made it slower and deeper, and took out a few dull thuds, which sounded like someone walking up behind you.",
        ],
      },
      {
        title: 'The bee that was a fly',
        text: 'The first recording of a bee sounded like a fly, so a bumblebee took over. Our owl trembled so much that it could have been a phone on a table, and had to learn to hoot calmly. And the floatie squeaks like a rubber duck, because that is what a floatie should do.',
      },
      {
        title: 'A dog in a puddle',
        text: 'When you walk through a puddle after the rain, you hear a real dog who did the same. Its owner recorded it and gave it away for everyone to use. Most of our other recordings are gifts like that, too: rain in the woods, waves, thunder, a walk through bushes. All who made them are on our Credits page.',
      },
      {
        title: 'Listen for these',
        text: 'Rain hisses when it falls into the fire, and it sounds different on a straw roof than on a tent. Crickets get quieter when you walk out on a dock, as they stay in the grass. Lightning comes first and thunder later, and the further away it is, the longer you wait.',
      },
      {
        title: 'And when you want it quiet',
        text: 'In Settings > Audio, you can turn off single sounds, such as collar bells, waves or wind, and choose how loud each kind is.',
      },
    ],
  },
  {
    id: 'your-camp',
    kind: 'update',
    date: '2026-12-28',
    title: 'A camp of your own',
    text: "The big island is for meeting everyone. Your own camp is for your people: on an island you pick, with the weather you like, and only for those you invite. And now you don't have to look after it alone.",
    film: 'islands',
    parts: [
      {
        title: 'Pick an island',
        text: 'Every camp has an island of its own, small, medium, large or huge. Try new ones until you see one that you like. Some have a river, some a hot spring, some an old wreck in a bay, and no two are alike. Up to 50 of you fit in.',
      },
      {
        title: 'Your sky, your rules',
        text: "Snow in July, a sunset that never ends, or the real time of the town you live in: as the owner, you choose the time, the weather and the season for everyone who's there. You also decide who can come, and whether there's voice chat.",
      },
      {
        title: 'Friends who help',
        text: 'You can now pick friends as camp moderators. They can send someone out and keep them out, and change the time, the weather and the name of the camp. A history shows you and them who did what in the last 90 days, so nobody has to guess who made it snow.',
      },
      {
        title: 'It waits for you',
        text: 'Your camp stays when you leave. Friends with the invite can go there while you are away, and light the fire for you.',
      },
    ],
  },
  {
    id: 'holidays',
    kind: 'update',
    date: '2026-12-26',
    title: 'Holidays all year',
    text: "Pawfire started with a Christmas tree, and it looked lonely in the calendar. So the island now celebrates six times a year. Each holiday comes by itself when it's time, and goes again.",
    film: 'christmas',
    parts: [
      {
        title: "Valentine's Day",
        text: 'From February 13 to 15, a heart of balloons stands at the camp, and small hearts float up into the evening. Bring someone you like, or a friend, or a marshmallow.',
        film: 'valentines',
      },
      {
        title: 'Easter',
        text: 'From Palm Sunday to Easter Monday, a big pink tree is full of painted eggs. They swing when you jump into them. A chick sits in a basket, and more eggs are hidden all over the island.',
        film: 'easter',
      },
      {
        title: 'Pride',
        text: 'All of June, there is an arch of balloons to walk through, flags around the camp, and a rainbow in the sky.',
        film: 'pride',
      },
      {
        title: 'Halloween',
        text: "All of October, the old tree grins. There are pumpkins with a light inside, bats, and ghosts who float around the camp. They're friendly, and they look where they're going.",
        film: 'halloween',
      },
      {
        title: 'Christmas and New Year',
        text: "From December to January 6, there's a tree with lights, presents and a snowman. On December 31 the camp dresses up in blue and gold, and after dark, the fireworks begin. The best seat is at the end of the dock.",
        film: 'newyear',
      },
      {
        title: "Can't wait?",
        text: 'If you have a camp of your own, you can pick any of them in its settings, on any day of the year.',
      },
    ],
  },
  {
    id: 'one-cat',
    kind: 'news',
    date: '2026-12-26',
    title: 'It began with one cat',
    text: 'Before there was a big island, thirteen animals and a name, there was one cat on a small piece of grass. It could walk, jump and wave. This is what happened next.',
    film: 'dock',
    parts: [
      {
        title: 'A cat who needed a fire',
        text: [
          'We wanted a place to sit with friends, and nothing else: no levels, nothing to win. So the first things on the island were a campfire, a few logs, two tents and a dock. The cat came in six colors.',
          'Then it learned to sit down, and it turned out that this was the whole game. Everything after that was about having someone to sit next to.',
        ],
        film: 'hug',
      },
      {
        title: 'The little things took longest',
        text: [
          'Butterflies were meant to land on your head once in a while. At first they did it all the time, and everyone walked around with one. We turned it down twice.',
          'The logs around the fire got bark, moss and rings, until they looked like they came from another game. So we made them plain again. And there is a secret catch whose fin we changed three times. If you ever pull it out of the water, have a good look.',
        ],
      },
      {
        title: 'Then the others came',
        text: 'Foxes, bunnies and bears were next. After them came dogs, red pandas, raccoons, monkeys, mice, otters, deer, sheep and axolotls. Each one has ears that droop and perk up in their own way, and a tail that does what it wants. Yes, it can catch fire if you hop into the flames. It only looks bad.',
        film: 'dancing',
      },
      {
        title: 'And a name',
        text: 'On its first day, it was simply the campfire game. On the second, a paw and a fire became one word, and that was that.',
      },
    ],
  },
  {
    id: 'online',
    kind: 'news',
    date: '2026-12-26',
    title: 'The fire is lit',
    text: 'Pawfire is online. It is a cozy game about sitting by a campfire with others, it runs right in your browser, and it costs nothing. Come and sit down.',
    film: 'crowd',
    parts: [
      {
        title: 'Who you can be',
        text: 'There are 13 animals, from cat to axolotl, and you choose their colors, their faces and what they wear. You need a name and nothing else. An account is only for those who want to keep their friends and a camp of their own.',
      },
      {
        title: 'Where you are',
        text: "Everyone starts on the big island, with room for 100 of you. There's a main fire, smaller ones further out, a river, a hot spring, an old stone circle, and a lighthouse for those who swim out with a floatie. Days take 20 minutes there, and the seasons are the real ones.",
      },
      {
        title: 'What you can do',
        text: [
          'Fish from the dock. Roast a marshmallow and hand it to someone. Play tic-tac-toe, connect four, checkers or chess at the tables. Dance in step, throw snowballs, or ask for a hug. Nothing happens until the other one says yes.',
          'Hold a key to talk with your voice. Whoever sits close hears you well, and further away you get quieter, just like outside.',
        ],
        film: 'fishing',
      },
      {
        title: 'Or nothing at all',
        text: "You can't lose here, and there is nothing to keep up with. Lie down, listen to the rain on the tent, and go whenever you like. The fire is still there tomorrow.",
      },
    ],
  },
];
