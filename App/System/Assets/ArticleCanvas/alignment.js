(() => {
  const labels = {left:'左寄せ', center:'中央寄せ', right:'右寄せ'};
  const controls = [];
  let currentEditor;

  function refresh(editor) {
    currentEditor = editor;
    const values = new Set();
    const {from,to} = editor.state.selection;
    editor.state.doc.nodesBetween(from,to,node => {
      if (['paragraph','heading'].includes(node.type.name))
        values.add(node.attrs.textAlign || 'left');
    });
    for (const select of controls) {
      select.disabled = !editor.isEditable || !values.size;
      select.value = values.size === 1 ? [...values][0] : '';
    }
  }

  for (const bar of ['toolbar','selection-tools']) {
    const select = document.createElement('select');
    select.title = '段落の文字揃え';
    select.setAttribute('aria-label',select.title);
    select.add(new Option('文字揃え',''));
    select.options[0].disabled = true;
    for (const [value,label] of Object.entries(labels)) select.add(new Option(label,value));
    select.addEventListener('mousedown',event => event.stopPropagation());
    select.addEventListener('change',() => {
      if (!currentEditor?.isEditable || !Object.hasOwn(labels,select.value)) return;
      const attrs = {textAlign:select.value === 'left' ? null : select.value};
      currentEditor.chain().focus().updateAttributes('paragraph',attrs).updateAttributes('heading',attrs).run();
    });
    document.querySelector('#'+bar+' [data-cmd="link"]').before(select);
    controls.push(select);
  }

  window.articleAlignment = {
    addGlobalAttributes() {
      return [{types:['paragraph','heading'],attributes:{textAlign:{
        default:null,
        parseHTML:el => ['center','right'].includes(el.style.textAlign) ? el.style.textAlign : null,
        renderHTML:attrs => ['center','right'].includes(attrs.textAlign) ? {style:'text-align: '+attrs.textAlign} : {}
      }}}];
    },
    onCreate(){refresh(this.editor);},
    onTransaction(){refresh(this.editor);}
  };
})();
