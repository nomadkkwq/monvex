/// Where the app's money comes from. See docs/NEW_ARCHITECTURE.md, "Environments".
enum AppMode {
  /// Simulated balances on this device. Every screen shows a DEMO label.
  demo('DEMO'),

  /// Real transactions on Sepolia, Nile and Testnet4. Coins have no value.
  testnet('TESTNET'),

  /// Main networks. Disabled: see [productionBlockers].
  production('PRODUCTION');

  const AppMode(this.wire);

  /// Value of the `X-App-Mode` header and of the API `mode` fields.
  final String wire;

  static AppMode? parse(String? value) {
    for (final m in values) {
      if (m.wire == value?.toUpperCase()) return m;
    }
    return null;
  }
}

/// Production stays disabled until every item below is done. There is no flag that turns it on.
const productionReady = false;

const productionBlockers = <String>[
  'mainnetConfig',
  'backend',
  'licensedPartners',
  'keyProtection',
  'securityAudit',
  'bundleId',
  'legal',
];

/// Testnet is the default, as in the legacy app. Demo is opt-in from Settings.
const defaultMode = AppMode.testnet;
