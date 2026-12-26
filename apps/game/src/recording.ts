import { send } from './friends';
import { useStore } from './store';

/** Where to read more about it. Whoever builds the game says where its website is. */
export const privacyPage = document.querySelector<HTMLLinkElement>('link[rel=privacy-policy]')?.href;

/** Whether the player can't talk because they haven't agreed to being recorded. */
export const hasToAgree = () => {
  const { recording } = useStore.getState();
  return recording !== undefined && !recording;
};

/** Says whether the player agrees to the last minute of what they say being remembered. False when it didn't work. */
export async function agreeToRecording(agrees: boolean) {
  const answer = await send('PUT', '/api/account/recording', { agrees });
  if (!answer) return false;
  useStore.setState({ recording: agrees });
  return true;
}
