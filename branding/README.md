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

The website's films and pictures come from the game, which plays them on a desktop that nobody sees. In `apps/godot`, this takes
some of them again, or `all` of them (`ffmpeg` and KDE's `kwin` are needed; the scenes are in `tools/film/film.ts`):

```sh
bun tools/film/film.ts hero-summer-day-wide fishing dancing phone animals
```
