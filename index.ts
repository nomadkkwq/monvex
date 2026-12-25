import 'react-native-get-random-values';
import { migrateLegacyWebStorage } from './src/env/legacy';
import { injectScrollbarStyle } from './src/ui/webScrollbar';

if (typeof document !== 'undefined') {
  migrateLegacyWebStorage();
  injectScrollbarStyle();
}

if (typeof document !== 'undefined' && window.top === window) {
  const query = window.location.search;
  let single = /[?&]single=/.test(query);
  try {
    if (single) window.sessionStorage.setItem('monvex.single', '1');
    else single = window.sessionStorage.getItem('monvex.single') === '1';
  } catch {}
  if (!single && !/[?&]device=/.test(query)) window.location.replace('/demo.html');
}

import 'expo-router/entry';
