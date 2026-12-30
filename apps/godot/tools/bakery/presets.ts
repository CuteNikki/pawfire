// bun tools/bakery/presets.ts: the characters that Pawfire has to start with, as made/ui/presets.gd
const { PRESETS } = await import(`${import.meta.dir}/original/game/presets.ts`);
const lines = Object.entries(PRESETS as Record<string, { name: string; look: Record<string, string> }[]>).map(
  ([species, all]) =>
    `\t${species} = [\n${all
      .map(
        ({ name, look }) =>
          `\t\t{ name = ${JSON.stringify(name)}, look = { ${Object.entries(look)
            .map(([part, value]) => `${part} = "${value}"`)
            .join(', ')} } },`,
      )
      .join('\n')}\n\t],`,
);
await Bun.write(
  `${import.meta.dir}/../../made/ui/presets.gd`,
  `class_name Presets
# Made by tools/bakery/presets.ts: some characters to start with, for each animal

const ALL := {
${lines.join('\n')}
}
`,
);
