// Small offline renderer for these design files. For viewing only: do not port this file to Flutter.
class DCLogic {
  constructor(p) { this.props = p || {}; this.state = this.state || {}; }
  setState(s) { this.state = { ...this.state, ...(typeof s === 'function' ? s(this.state) : s) }; this._r && this._r(); }
  forceUpdate() { this._r && this._r(); }
}
const DC = {
  get(path, scope) {
    path = path.trim();
    if (path === 'true') return true;
    if (path === 'false') return false;
    return path.split('.').reduce((o, k) => (o == null ? undefined : o[k]), scope);
  },
  whole: /^\s*\{\{\s*([\w$.]+)\s*\}\}\s*$/,
  fill(s, scope) {
    const m = s.match(DC.whole);
    if (m) return DC.get(m[1], scope);
    return s.replace(/\{\{\s*([\w$.]+)\s*\}\}/g, (_, p) => { const v = DC.get(p, scope); return v == null ? '' : v; });
  },
  kids(node, scope, out) { node.childNodes.forEach((n) => DC.node(n, scope, out)); },
  node(n, scope, out) {
    if (n.nodeType === 3) { const v = DC.fill(n.data, scope); out.appendChild(document.createTextNode(v == null ? '' : v)); return; }
    if (n.nodeType !== 1) return;
    const tag = n.localName;
    if (tag === 'sc-if') { if (DC.fill(n.getAttribute('value'), scope)) DC.kids(n, scope, out); return; }
    if (tag === 'sc-for') {
      (DC.fill(n.getAttribute('list'), scope) || []).forEach((item, i) => DC.kids(n, { ...scope, [n.getAttribute('as')]: item, $index: i }, out));
      return;
    }
    if (tag === 'dc-import') {
      const props = {};
      for (const a of n.attributes) if (a.name !== 'name' && !a.name.startsWith('hint')) props[a.name] = DC.fill(a.value, scope);
      const part = window.DC_PARTS[n.getAttribute('name')];
      const box = document.createElement('div');
      box.style.display = 'contents';
      out.appendChild(box);
      const t = document.createElement('template');
      t.innerHTML = part.html;
      DC.kids(t.content, new part.logic(props).renderVals(), box);
      return;
    }
    const el = n.cloneNode(false);
    for (const a of [...n.attributes]) {
      if (a.name.startsWith('hint-')) { el.removeAttribute(a.name); continue; }
      const v = DC.fill(a.value, scope);
      if (a.name.startsWith('on') && typeof v === 'function') { el.removeAttribute(a.name); el.addEventListener(a.name.slice(2), v); continue; }
      if (a.name === 'checked') { el.removeAttribute('checked'); el.checked = !!v; if (v) el.setAttribute('checked', ''); continue; }
      if (a.value.includes('{{')) el.setAttribute(a.name, v == null ? '' : String(v));
    }
    DC.kids(n, scope, el);
    out.appendChild(el);
  },
  mount(Logic) {
    const root = document.getElementById('app'), t = document.getElementById('screen');
    const c = new Logic({});
    window.screenLogic = c;
    c._r = () => { const f = document.createDocumentFragment(); DC.kids(t.content, c.renderVals(), f); root.replaceChildren(f); };
    c._r();
  },
};
