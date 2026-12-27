import { createContext, useContext } from 'react';

/** Whether a tab is the one that is shown, as the others are there as well. */
export const ShownContext = createContext(true);
/** For what only has to be up to date while someone looks at it. */
export const useIsShown = () => useContext(ShownContext);
