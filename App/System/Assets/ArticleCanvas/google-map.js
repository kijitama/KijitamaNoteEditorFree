(() => {
  function mapUrl(value) {
    try {
      const url = new URL(value);
      if (url.origin === 'https://www.google.com' && !url.username && !url.password &&
          url.pathname === '/maps/embed' && url.searchParams.get('pb')) return url.href;
    } catch {}
    return '';
  }

  function clipboardUrl(data) {
    if (!data) return '';
    for (const format of ['text/plain', 'text/html']) {
      const value = data.getData(format).trim();
      if (mapUrl(value)) return mapUrl(value);
      if (!value.includes('<iframe')) continue;
      const template = document.createElement('template');
      template.innerHTML = value;
      const frames = template.content.querySelectorAll('iframe');
      if (frames.length === 1 && !template.content.textContent.trim())
        return mapUrl(frames[0].getAttribute('src'));
    }
    return '';
  }

  window.articleMap = {
    paste(editor, event) {
      if (!editor.isEditable || event.clipboardData?.files.length) return false;
      const url = clipboardUrl(event.clipboardData);
      if (!url) return false;
      const inserted = editor.commands.insertContent({type:'media', attrs:{kind:'embed', url}});
      if (inserted) event.preventDefault();
      return inserted;
    },
    render(body, attrs) {
      const url = mapUrl(attrs.url);
      if (!url) return false;
      const frame = document.createElement('iframe');
      frame.src = url;
      frame.title = attrs.label || 'Google マップ';
      frame.referrerPolicy = 'strict-origin-when-cross-origin';
      frame.allowFullscreen = true;
      frame.style.cssText = 'display:block;width:100%;aspect-ratio:4/3;border:0';
      body.append(frame);
      return true;
    }
  };

  document.getElementById('url').addEventListener('paste', event => {
    if (document.getElementById('properties-heading').textContent !== '埋め込みの設定') return;
    const url = clipboardUrl(event.clipboardData);
    if (url) {
      event.preventDefault();
      event.target.value = url;
    }
  });
})();
