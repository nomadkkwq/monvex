import * as SecureStore from 'expo-secure-store';

const OPTS: SecureStore.SecureStoreOptions = {
  keychainAccessible: SecureStore.WHEN_UNLOCKED_THIS_DEVICE_ONLY,
};

export const secureGet = (key: string) => SecureStore.getItemAsync(key, OPTS);
export const secureSet = (key: string, value: string) => SecureStore.setItemAsync(key, value, OPTS);
export const secureDelete = (key: string) => SecureStore.deleteItemAsync(key, OPTS);
