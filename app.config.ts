import type { ExpoConfig } from 'expo/config';
import { APP_NAME, APP_SCHEME, APP_SLUG, BUNDLE_ID } from './src/brand.ts';

// BUNDLE_ID: placeholder com.example.monvex until the owner provides the official reverse-domain
// identifier via MONVEX_BUNDLE_ID. Changing it later creates a new app on the device: Keychain/Keystore
// data does not carry over and users must restore from the recovery phrase.

const config: ExpoConfig = {
  name: APP_NAME,
  slug: APP_SLUG,
  scheme: APP_SCHEME,
  version: '0.1.0',
  orientation: 'portrait',
  icon: './assets/icon.png',
  userInterfaceStyle: 'automatic',
  backgroundColor: '#070809',
  ios: {
    supportsTablet: false,
    bundleIdentifier: BUNDLE_ID,
    infoPlist: {
      NSFaceIDUsageDescription: 'Face ID is used to unlock the wallet and confirm transfers.',
      NSCameraUsageDescription: 'The camera is used to scan QR codes with wallet addresses.',
    },
  },
  android: {
    package: BUNDLE_ID,
    adaptiveIcon: {
      backgroundColor: '#070809',
      foregroundImage: './assets/android-icon-foreground.png',
      backgroundImage: './assets/android-icon-background.png',
      monochromeImage: './assets/android-icon-monochrome.png',
    },
    permissions: ['android.permission.CAMERA', 'android.permission.USE_BIOMETRIC'],
    predictiveBackGestureEnabled: false,
  },
  plugins: [
    'expo-router',
    'expo-secure-store',
    'expo-localization',
    ['expo-local-authentication', { faceIDPermission: 'Face ID is used to unlock the wallet and confirm transfers.' }],
    ['expo-camera', { cameraPermission: 'The camera is used to scan QR codes with wallet addresses.', recordAudioAndroid: false }],
    [
      'expo-splash-screen',
      {
        image: './assets/splash-icon.png',
        imageWidth: 160,
        resizeMode: 'contain',
        backgroundColor: '#070809',
        dark: { image: './assets/splash-icon.png', backgroundColor: '#070809' },
      },
    ],
  ],
  extra: { supportsRTL: true },
  experiments: { typedRoutes: false },
};

export default config;
