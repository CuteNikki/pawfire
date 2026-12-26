/** What the page has a link to, for whoever builds the game with the address of its website. */
const linkTo = (rel: string) => document.querySelector<HTMLLinkElement>(`link[rel=${rel}]`)?.href;

export const termsPage = linkTo('terms-of-service');
export const privacyPage = linkTo('privacy-policy');
