/** Whether the game can be looked into from outside, to try and measure things: while developing, and in builds for a phone. */
export const LOOKING_INSIDE = import.meta.env.DEV || import.meta.env.MODE === 'phone';
