"use strict";

const DEFAULT_QUALITY = "1440";
const select = document.getElementById("quality");

browser.storage.sync.get({ quality: DEFAULT_QUALITY }).then(({ quality }) => {
  select.value = quality;
});

select.addEventListener("change", () => {
  browser.storage.sync.set({ quality: select.value });
});
