"use strict";

const HOST_NAME = "com.ytvlc.host";

function showBadge(text, color, durationMs) {
  browser.browserAction.setBadgeBackgroundColor({ color });
  browser.browserAction.setBadgeText({ text });
  setTimeout(() => {
    browser.browserAction.setBadgeText({ text: "" });
  }, durationMs);
}

console.log("[ytVLC] background script loaded");

browser.browserAction.onClicked.addListener((tab) => {
  console.log("[ytVLC] button clicked, tab url:", tab && tab.url);

  if (!tab || !tab.url) {
    console.error("[ytVLC] no tab url available");
    showBadge("!", "#d70022", 3000);
    return;
  }

  const t0 = Date.now();

  browser.storage.sync
    .get({ quality: "1440" })
    .then(({ quality }) => {
      console.log("[ytVLC] sending to native host:", HOST_NAME, "quality:", quality);
      return browser.runtime.sendNativeMessage(HOST_NAME, { url: tab.url, quality });
    })
    .then((resp) => {
      console.log(`[ytVLC] host responded after ${Date.now() - t0}ms:`, JSON.stringify(resp));
      if (resp && resp.ok) {
        showBadge("▶", "#058b00", 1500);
      } else {
        console.error("[ytVLC] host reported failure:", resp && resp.error);
        showBadge("!", "#d70022", 3000);
      }
    })
    .catch((err) => {
      console.error(`[ytVLC] native messaging failed after ${Date.now() - t0}ms:`, err && err.message ? err.message : err);
      showBadge("!", "#d70022", 3000);
    });
});
