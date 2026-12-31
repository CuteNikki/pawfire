import { CONTACT, LIMITS } from './facts';
import type { Icon } from './facts';

export interface Question {
  id: string;
  question: string;
  answer: string;
}

export interface QuestionGroup {
  id: string;
  title: string;
  icon: Icon;
  questions: readonly Question[];
}

export const QUESTION_GROUPS: readonly QuestionGroup[] = [
  {
    id: 'starting',
    title: 'Starting',
    icon: 'Play',
    questions: [
      {
        id: 'what',
        question: 'What is Pawfire?',
        answer:
          'A quiet online game about sitting at a campfire with others. You are an animal on an island, and you can walk around, fish, cook, dance, talk or just sit there. Nobody wins, and nobody loses.',
      },
      {
        id: 'cost',
        question: 'Does it cost anything?',
        answer: "No. It's free, there is nothing to buy, and there are no ads.",
      },
      {
        id: 'account-needed',
        question: 'Do I need an account?',
        answer:
          "No. Pick a name and an animal, and you're in. Signing in with Discord adds a camp of your own, friends, talking with your voice, and your characters and catches on every device.",
      },
      {
        id: 'devices',
        question: 'What can I play it on?',
        answer:
          'On computers, phones and tablets, right in the browser. On computers, it runs best as a program for Windows, Mac or Linux, which you find on the Download page.',
      },
      {
        id: 'controller',
        question: 'Can I play with a controller?',
        answer: 'Yes. Connect it, press a button on it, and the game shows you what each button does.',
      },
    ],
  },
  {
    id: 'friends',
    title: 'Friends and camps',
    icon: 'Tent',
    questions: [
      {
        id: 'meet',
        question: 'How do I meet my friends in the game?',
        answer:
          "Join Everyone's camp, all of you, and meet at the fire. Or make your own camp and send them the link. They don't need an account to visit you.",
      },
      {
        id: 'how-many',
        question: 'How many of us fit in?',
        answer: `Up to ${LIMITS.campTo} at your own camp, you included. You choose how many. A party has room for ${LIMITS.party}, and the big island for ${LIMITS.bigIsland}.`,
      },
      {
        id: 'voice-chat',
        question: 'Is there voice chat?',
        answer:
          'Yes. Hold V and talk, or tap the microphone on a phone. Whoever is close to you hears you, and with B only your party does, wherever they are. You need an account to talk, but not to listen.',
      },
      {
        id: 'who-can-come',
        question: 'Can strangers come to my camp?',
        answer:
          "Only if you want that. A new camp is only for those who have the invite. You can open it for everyone, and send out anyone you don't want there.",
      },
      {
        id: 'camp-stays',
        question: 'What happens to my camp when I leave?',
        answer: 'It stays the way it is. Friends with the invite can still go there while you are away.',
      },
      {
        id: 'add-friend',
        question: 'How do I add someone as a friend?',
        answer: `Walk up to them, press E (or tap their name) and pick Player > Add friend. You both need an account. After that, you see when they're online and can join them. You can have ${LIMITS.friends} friends.`,
      },
    ],
  },
  {
    id: 'account',
    title: 'Account and privacy',
    icon: 'KeyRound',
    questions: [
      {
        id: 'discord',
        question: 'What do you get to know from Discord?',
        answer: 'Your Discord ID, your name and your picture. Not your email address, your messages or your servers.',
      },
      {
        id: 'guest-saves',
        question: 'Is anything saved without an account?',
        answer:
          'Yes, your characters and your catches, but only in the browser or the program you play with. If you clear the data of your browser, they are gone.',
      },
      {
        id: 'who-sees-me',
        question: 'Who can see where I am?',
        answer:
          'Your friends and your party, unless you change it. In Settings > Privacy, you choose what they see, and who can whisper to you or invite you. These settings are there once you are signed in.',
      },
      {
        id: 'discord-status',
        question: 'What does Discord show about me?',
        answer:
          "If you have the program and Discord is open, your Discord profile shows that you play Pawfire, your animal, the camp, how many are there and what you're doing, such as fishing. At camps that everyone can come to, others also get a button to join you. You can't see that one on your own profile. The names of invite-only camps stay secret. In Settings > Privacy, you choose what's shown, or turn it off.",
      },
      {
        id: 'delete',
        question: 'How do I delete my account?',
        answer:
          'In the game, press Escape, or tap the three lines on a phone. Then open your account and pick Delete account. In Settings > Privacy, you can download your data first.',
      },
    ],
  },
  {
    id: 'problems',
    title: 'Problems',
    icon: 'LifeBuoy',
    questions: [
      {
        id: 'does-not-start',
        question: "The game doesn't start. What now?",
        answer:
          'Update your browser and turn on hardware acceleration in its settings. The first start also takes longer than later ones, so give it a minute if your internet is slow.',
      },
      {
        id: 'slow',
        question: 'Why is it so slow?',
        answer: `Set Settings > Graphics > Quality to Low, and close other tabs. On a computer, get the program from the Download page, which runs best. If it stays slow, write to ${CONTACT} and tell us which device you have.`,
      },
      {
        id: 'cannot-talk',
        question: "Why can't I talk?",
        answer:
          'Talking needs an account, and your browser has to be allowed to use the microphone. Then hold V, or tap the microphone on a phone. The owner of a camp can also turn the voice chat off there.',
      },
      {
        id: 'stuck',
        question: "I'm stuck somewhere. How do I get out?",
        answer:
          'Press Escape, or tap the three lines on a phone, and pick "Back to the fire". Or type /respawn in the chat.',
      },
      {
        id: 'found-a-bug',
        question: 'Something is broken, or I have an idea. Who do I tell?',
        answer: `Write to ${CONTACT}. Tell us what happened and what you play on. A picture helps.`,
      },
    ],
  },
  {
    id: 'safety',
    title: 'Safety',
    icon: 'ShieldCheck',
    questions: [
      {
        id: 'mean',
        question: 'What if someone is mean to me?',
        answer:
          "Walk up to them and press E, or tap their name. Under Player, you can mute, block or report them. Muting and reporting work without an account, blocking needs one. They aren't told.",
      },
      {
        id: 'blocking',
        question: 'What does blocking do?',
        answer:
          "They can't write to you, talk to you, hug you or come to your camp. You can undo it under Friends at any time.",
      },
      {
        id: 'after-report',
        question: 'What happens after I report someone?',
        answer:
          'A game moderator sees your reason and what they wrote last. If you report their voice, the moderator can listen to the minute before and after. If they broke the rules, they can be warned, sent out or banned.',
      },
      {
        id: 'recorded',
        question: 'Is the voice chat recorded?',
        answer:
          "The server remembers the last 60 seconds of what you say, and deletes everything older. It's only kept if someone reports you, for a game moderator to check. If you don't want that, just listen.",
      },
    ],
  },
];
