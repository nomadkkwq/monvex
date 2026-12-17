import { useState } from 'react';
import { View } from 'react-native';
import { router, useLocalSearchParams } from 'expo-router';
import * as Clipboard from 'expo-clipboard';
import { useTranslation } from 'react-i18next';
import type { ChainId } from '@/config';
import { checkAddress } from '@/core/validate';
import { CHAIN_LABEL, useContacts } from '@/store/contacts';
import { Button, Field, IconButton, Screen, Segmented, Txt, useToast } from '@/ui/components';
import { haptics } from '@/ui/haptics';
import { space } from '@/ui/theme';

const CHAINS: ChainId[] = ['tron', 'eth', 'btc'];

export default function EditContact() {
  const { t } = useTranslation();
  const toast = useToast();
  const params = useLocalSearchParams<{ id?: string; address?: string; chain?: string; name?: string }>();
  const contacts = useContacts((s) => s.contacts);
  const add = useContacts((s) => s.add);
  const update = useContacts((s) => s.update);
  const remove = useContacts((s) => s.remove);
  const existing = params.id ? contacts.find((c) => c.id === params.id) : undefined;
  const [name, setName] = useState(existing?.name ?? params.name ?? '');
  const [chain, setChain] = useState<ChainId>(existing?.chain ?? (CHAINS.includes(params.chain as ChainId) ? (params.chain as ChainId) : 'tron'));
  const [address, setAddress] = useState(existing?.address ?? params.address ?? '');
  const [touched, setTouched] = useState(false);

  const check = checkAddress(chain, address);
  const addressError =
    touched && !check.ok && check.error !== 'empty'
      ? check.error === 'network'
        ? t('send.errors.addressNetwork', { network: CHAIN_LABEL[chain] })
        : check.error === 'checksum'
          ? t('send.errors.addressChecksum')
          : t('send.errors.addressFormat')
      : null;
  const nameOk = name.trim().length > 0 && name.trim().length <= 40;

  const save = () => {
    setTouched(true);
    if (!check.ok || !nameOk) return;
    if (existing) update(existing.id, { name: name.trim(), chain, address: check.address });
    else add({ name: name.trim(), chain, address: check.address });
    haptics.success();
    toast(t('contacts.saved'));
    router.back();
  };

  return (
    <Screen
      back
      title={existing ? t('contacts.editTitle') : t('contacts.newTitle')}
      footer={<Button title={t('common.save')} disabled={!nameOk || !check.ok} onPress={save} />}
    >
      <View style={{ gap: space(5), paddingTop: space(2) }}>
        <Field label={t('contacts.name')} value={name} onChangeText={setName} maxLength={40} placeholder={t('contacts.namePlaceholder')} autoCapitalize="words" />
        <View style={{ gap: space(2) }}>
          <Txt variant="caption" color="textMuted">
            {t('contacts.network')}
          </Txt>
          <Segmented options={CHAINS.map((c) => ({ value: c, label: CHAIN_LABEL[c] }))} value={chain} onChange={setChain} />
        </View>
        <Field
          label={t('contacts.address')}
          value={address}
          onChangeText={(v) => {
            setAddress(v.trim());
            setTouched(true);
          }}
          mono
          autoCapitalize="none"
          autoCorrect={false}
          placeholder={chain === 'eth' ? '0x…' : chain === 'tron' ? 'T…' : 'tb1…'}
          error={addressError}
          right={
            <IconButton
              name="clipboard-outline"
              size={20}
              label={t('send.paste')}
              onPress={async () => {
                const text = await Clipboard.getStringAsync();
                if (text) {
                  setAddress(text.trim());
                  setTouched(true);
                }
              }}
            />
          }
        />
        {existing ? (
          <Button
            title={t('contacts.delete')}
            variant="ghost"
            icon="trash-outline"
            onPress={() => {
              remove(existing.id);
              toast(t('contacts.deleted'));
              router.back();
            }}
          />
        ) : null}
      </View>
    </Screen>
  );
}
