import { Pressable, View } from 'react-native';
import { router } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { CHAIN_LABEL, useContacts, type Contact } from '@/store/contacts';
import { Button, Card, Divider, IconButton, Screen, Txt } from '@/ui/components';
import { haptics } from '@/ui/haptics';
import { space, useTheme } from '@/ui/theme';
import { ContactAvatar } from '@/ui/ContactAvatar';
import { shortAddress } from '@/ui/TxList';

function ContactRow({ contact }: { contact: Contact }) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityLabel={`${contact.name} ${CHAIN_LABEL[contact.chain]}`}
      onPress={() => {
        haptics.tap();
        router.push({ pathname: '/contacts/edit', params: { id: contact.id } });
      }}
      style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: space(3), paddingVertical: space(3), opacity: pressed ? 0.6 : 1 })}
    >
      <ContactAvatar name={contact.name} />
      <View style={{ flex: 1, gap: 3 }}>
        <Txt weight="600" numberOfLines={1}>
          {contact.name}
        </Txt>
        <Txt variant="caption" color="textMuted" numberOfLines={1}>
          {CHAIN_LABEL[contact.chain]} · {shortAddress(contact.address)}
        </Txt>
      </View>
      <Ionicons name="chevron-forward" size={18} color={colors.textMuted} accessibilityLabel={t('common.edit')} />
    </Pressable>
  );
}

export default function Contacts() {
  const { t } = useTranslation();
  const contacts = useContacts((s) => s.contacts);
  return (
    <Screen
      back
      title={t('contacts.title')}
      right={<IconButton round name="add" size={20} label={t('contacts.add')} onPress={() => router.push('/contacts/edit')} />}
    >
      <View style={{ gap: space(4), paddingTop: space(2) }}>
        {contacts.length === 0 ? (
          <View style={{ alignItems: 'center', gap: space(3), paddingVertical: space(12) }}>
            <Ionicons name="people-outline" size={38} color="#8B9098" />
            <Txt color="textMuted" align="center">
              {t('contacts.empty')}
            </Txt>
            <Button title={t('contacts.add')} icon="add" onPress={() => router.push('/contacts/edit')} />
          </View>
        ) : (
          <Card style={{ paddingVertical: space(1) }}>
            {contacts.map((c, i) => (
              <View key={c.id}>
                {i > 0 ? <Divider /> : null}
                <ContactRow contact={c} />
              </View>
            ))}
          </Card>
        )}
      </View>
    </Screen>
  );
}
