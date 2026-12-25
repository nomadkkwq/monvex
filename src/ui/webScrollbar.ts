const CSS = `
@supports (-moz-appearance: none) { * { scrollbar-width: thin; scrollbar-color: rgba(140,140,150,.35) transparent; } }
::-webkit-scrollbar { width: 4px; height: 4px; }
::-webkit-scrollbar-track { background: transparent; }
::-webkit-scrollbar-thumb { background: rgba(140,140,150,.35); border-radius: 999px; }
::-webkit-scrollbar-thumb:hover { background: rgba(140,140,150,.6); }
::-webkit-scrollbar-button { display: none; width: 0; height: 0; }
::-webkit-scrollbar-corner { background: transparent; }
`;

export function injectScrollbarStyle() {
  if (document.getElementById('monvex-scrollbar')) return;
  const el = document.createElement('style');
  el.id = 'monvex-scrollbar';
  el.textContent = CSS;
  document.head.appendChild(el);
}
