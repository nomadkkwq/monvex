import AsyncStorage from '@react-native-async-storage/async-storage';
import { createJSONStorage } from 'zustand/middleware';
import { deviceKey } from '@/demo/device';

export const kv = {
  getItem: (key: string) => AsyncStorage.getItem(deviceKey(key)),
  setItem: (key: string, value: string) => AsyncStorage.setItem(deviceKey(key), value),
  removeItem: (key: string) => AsyncStorage.removeItem(deviceKey(key)),
};

export const persistStorage = createJSONStorage(() => kv);
