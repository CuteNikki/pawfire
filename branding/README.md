# Pawfire branding

`overview.png` shows everything on one sheet.

| File                 | For                                              |
| -------------------- | ------------------------------------------------ |
| `logo`               | The main logo, on any background                 |
| `logo-plain-on-dark` | Without lines, for dark backgrounds              |
| `icon`               | App icon, also cut to a circle                   |
| `paw`                | Only the paw                                     |
| `favicon`            | Browser tab: a bit bolder, for very small sizes  |
| `share-picture`      | Link previews, 1200 x 630                        |
| `discord-banner`     | Banner of the Discord app                        |
| `lit/`               | The same with a glowing paw, for special moments |
| `mascots/`           | The flame and the marshmallow                    |
| `earlier/`           | Ideas from the way there, drawn by `src/earlier` |

Everything is drawn by code. After changing something in `src`:

```sh
cd branding/src
bun install
bun make.ts
```
