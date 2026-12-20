(async () => {
  const track = await window.api.getCurrentTrackState();

  console.log(track);
})();
