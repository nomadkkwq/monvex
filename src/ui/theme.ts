import { useColorScheme, type TextStyle } from 'react-native';
import { useSettings } from '@/store/settings';

export const dark = {
  bg: '#070809',
  surface: '#121316',
  surface2: '#1B1D21',
  surface3: '#26292E',
  text: '#F5F6F7',
  textMuted: '#8B9098',
  textFaint: '#5B6068',
  accent: '#F5F6F7',
  accentText: '#0A0B0C',
  highlight: '#FF5B37',
  highlightText: '#FFFFFF',
  success: '#3DD68C',
  danger: '#FF5D5D',
  warning: '#F5B53D',
  border: '#FFFFFF14',
  borderStrong: '#FFFFFF24',
  glassFrom: '#1D1F23',
  glassTo: '#0D0E10',
  overlay: '#000000A0',
};

export const light: Colors = {
  bg: '#F2F3F5',
  surface: '#FFFFFF',
  surface2: '#EBECEF',
  surface3: '#DEE0E4',
  text: '#0B0C0E',
  textMuted: '#686D76',
  textFaint: '#9A9FA7',
  accent: '#0B0C0E',
  accentText: '#FFFFFF',
  highlight: '#F04A24',
  highlightText: '#FFFFFF',
  success: '#14A05C',
  danger: '#E03B3B',
  warning: '#C98200',
  border: '#0000000F',
  borderStrong: '#0000001F',
  glassFrom: '#FFFFFF',
  glassTo: '#F5F6F8',
  overlay: '#00000059',
};

export type Colors = typeof dark;

export const radius = { xs: 8, sm: 12, md: 18, lg: 26, pill: 999 };
export const space = (n: number) => n * 4;

export const FONT = {
  regular: 'Inter_400Regular',
  medium: 'Inter_500Medium',
  semibold: 'Inter_600SemiBold',
  bold: 'Inter_700Bold',
};

export function fontFor(weight: TextStyle['fontWeight'] | undefined): string {
  switch (String(weight ?? '400')) {
    case '500':
      return FONT.medium;
    case '600':
      return FONT.semibold;
    case '700':
    case '800':
    case '900':
    case 'bold':
      return FONT.bold;
    default:
      return FONT.regular;
  }
}

export const font = {
  balance: { size: 42, weight: '700', tracking: -1.2 },
  h1: { size: 28, weight: '700', tracking: -0.6 },
  h2: { size: 18, weight: '600', tracking: -0.2 },
  body: { size: 15, weight: '400', tracking: 0 },
  caption: { size: 12.5, weight: '400', tracking: 0 },
} as const;

export const MONO_FONT = { ios: 'Menlo', android: 'monospace', default: 'ui-monospace, Menlo, Consolas, monospace' };

export function useTheme() {
  const mode = useSettings((s) => s.theme);
  const system = useColorScheme();
  const isDark = mode === 'system' ? system !== 'light' : mode === 'dark';
  return { colors: isDark ? dark : light, isDark };
}
