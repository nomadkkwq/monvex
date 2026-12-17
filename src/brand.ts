export const APP_NAME = 'MONVEX';
export const APP_SLUG = 'monvex';
export const APP_SCHEME = 'monvex';
export const LEGACY_SCHEMES = ['qalqan'];
export const PACKAGE_NAME = 'monvex-wallet';

export const BUNDLE_ID_PLACEHOLDER = 'com.example.monvex';
export const BUNDLE_ID = (process.env.MONVEX_BUNDLE_ID ?? '').trim() || BUNDLE_ID_PLACEHOLDER;
export const BUNDLE_ID_IS_PLACEHOLDER = BUNDLE_ID === BUNDLE_ID_PLACEHOLDER;
