# Pawfire branding

`overview.png` shows everything on one sheet.

| File                 | For                                                                            |
| -------------------- | ------------------------------------------------------------------------------ |
| `logo`               | The main logo, on any background                                               |
| `logo-plain-on-dark` | Without lines, for dark backgrounds                                            |
| `icon`               | App icon, also cut to a circle                                                 |
| `paw`                | Only the paw                                                                   |
| `favicon`            | Browser tab: a bit bolder, for very small sizes                                |
| `share-picture`      | Link previews, 1200 x 630                                                      |
| `discord-banner`     | Banner of the Discord app                                                      |
| `lit/`               | The same with a glowing paw, for special moments                               |
| `dark/`              | For dark menus: the logo with a lighter outline, and paws that are dark inside |
| `loading/`           | The paw filling up, as a loop                                                  |
| `mascots/`           | The flame and the marshmallow                                                  |
| `website/`           | An idea for the website: open its `index.html`                                 |
| `earlier/`           | Ideas from the way there, drawn by `src/earlier`                               |

Everything is drawn by code. After changing something in `src`:

```sh
cd branding/src
bun install
bun make.ts
```

`bun loading.ts` films the paw from the game's own loading screen, which needs `ffmpeg` and Chrome.

The website's pictures come from the game. With `bun run dev` running, this takes them again (the number is a free port,
the rest are the scenes; `ffmpeg` is needed for the films):

```sh
bun scenes.ts 3403 hero-summer-day-wide hero-winter-night-tall fishing dancing
```

Look at the films afterwards: the animals go where they like, and a butterfly right in front of the camera is as big as a
tent.
