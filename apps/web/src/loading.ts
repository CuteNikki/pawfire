/** Takes away the paw from index.html, once the first picture of the world is behind it. */
export function endLoading() {
  const loading = document.getElementById('loading');
  if (!loading) return;
  requestAnimationFrame(() =>
    requestAnimationFrame(() => {
      loading.addEventListener('transitionend', () => loading.remove());
      loading.classList.add('done');
    }),
  );
}
