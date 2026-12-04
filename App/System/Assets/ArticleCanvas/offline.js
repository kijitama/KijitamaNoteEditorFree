// Local article editing with optional online video playback.
const embedButton=document.querySelector('[data-insert="embed"]');if(embedButton)embedButton.textContent='YouTube・埋め込み';
window.chrome.webview.addEventListener('message', event => {
  if (event.data.action === 'snapshot') {
    window.chrome.webview.postMessage({action: 'snapshot', ...window.canvasApi.getState()});
  }
});




