import 'react-native-get-random-values';

if (typeof document !== 'undefined' && window.top === window) {
  const query = window.location.search;
  let single = /[?&]single=/.test(query);
  try {
    if (single) window.sessionStorage.setItem('qalqan.single', '1');
    else single = window.sessionStorage.getItem('qalqan.single') === '1';
  } catch {}
  if (!single && !/[?&]device=/.test(query)) window.location.replace('/demo.html');
}

import 'expo-router/entry';
