import { CHART_POINTS, chartTimes, syntheticSeries } from '@/services/chart';
import { useContacts, findContact } from '@/store/contacts';

describe('portfolio chart', () => {
  it('builds a series that ends at the current price', () => {
    const s = syntheticSeries('ethereum', '1M', 3000);
    expect(s).toHaveLength(CHART_POINTS);
    expect(s[s.length - 1]).toBeCloseTo(3000, 6);
    expect(s.every((v) => v > 0)).toBe(true);
  });

  it('keeps USDT within a tight band', () => {
    const s = syntheticSeries('tether', '1Y', 1);
    expect(Math.max(...s)).toBeLessThan(1.005);
    expect(Math.min(...s)).toBeGreaterThan(0.995);
  });

  it('is stable within the same hour', () => {
    const now = Date.UTC(2026, 11, 17, 12, 10);
    expect(syntheticSeries('bitcoin', '1W', 90000, now)).toEqual(syntheticSeries('bitcoin', '1W', 90000, now + 60_000));
  });

  it('spans the requested period', () => {
    const now = Date.UTC(2026, 11, 17);
    const t = chartTimes('1W', now);
    expect(t[t.length - 1] - t[0]).toBe(7 * 86_400_000);
  });
});

describe('address book', () => {
  beforeEach(() => useContacts.getState().reset());

  it('adds, finds and renames instead of duplicating', () => {
    const { add } = useContacts.getState();
    add({ name: 'Bob', chain: 'eth', address: '0x9858EfFD232B4033E47d90003D41EC34EcaEda94' });
    add({ name: 'Bobby', chain: 'eth', address: '0x9858effd232b4033e47d90003d41ec34ecaeda94' });
    const { contacts } = useContacts.getState();
    expect(contacts).toHaveLength(1);
    expect(findContact(contacts, 'eth', '0x9858EFFD232B4033E47D90003D41EC34ECAEDA94')?.name).toBe('Bobby');
    expect(findContact(contacts, 'tron', '0x9858EfFD232B4033E47d90003D41EC34EcaEda94')).toBeUndefined();
  });
});
