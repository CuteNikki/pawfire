class_name Place
# The one place for the menu that the game opens with and everything in it, next to the character: always the same on a wide
# screen, and as high as it needs to be at the bottom of a phone

const PANEL := "inset-x-3 bottom-3 flex max-h-[calc(100dvh-1.5rem)] flex-col gap-5 p-6 short:gap-4 short:p-5 small:gap-4 small:p-4 md:inset-y-0 md:right-auto md:left-[max(8vw,env(safe-area-inset-left))] md:my-auto md:h-184 md:w-104 animate-none"
const AROUND := "absolute overflow-y-auto rounded-xl border bg-card text-card-foreground shadow-xl pointer-events-auto"
# Next to it, on a wide screen. Phones on their side need all of it to type.
const BESIDE := "md:left-[max(8vw,env(safe-area-inset-left))] md:ml-104 touch:small:is-typing:left-0 touch:small:is-typing:ml-0"
