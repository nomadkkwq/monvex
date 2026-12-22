// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get accountDisplayName => 'Name (optional)';

  @override
  String get accountEditName => 'Edit name';

  @override
  String get accountEmail => 'E-mail';

  @override
  String get accountEmailTaken => 'An account with this e-mail already exists.';

  @override
  String get accountInvalidCredentials => 'Wrong e-mail or password.';

  @override
  String get accountInvalidEmail => 'Enter a valid e-mail address.';

  @override
  String get accountName => 'Name';

  @override
  String get accountNoAccount => 'No account';

  @override
  String get accountNotConfigured =>
      'This build has no MONVEX API address (MONVEX_API_URL), so accounts are not available.';

  @override
  String get accountPassword => 'Password';

  @override
  String get accountPasswordHint => 'At least 10 characters';

  @override
  String get accountSignIn => 'Sign in';

  @override
  String get accountSignOut => 'Sign out';

  @override
  String get accountSignUp => 'Create account';

  @override
  String accountSignedInAs(Object email) {
    return 'Signed in as $email';
  }

  @override
  String get accountSubtitle =>
      'Optional. An account adds notifications and transfer tracking. Your recovery phrase and keys never leave this phone.';

  @override
  String get accountTitle => 'MONVEX account';

  @override
  String get accountWeakPassword =>
      'Choose a longer password that is harder to guess.';

  @override
  String get analyticsAllocation => 'Portfolio allocation';

  @override
  String get analyticsByType => 'By operation type';

  @override
  String get analyticsCashflow => 'Cash flow';

  @override
  String get analyticsCatBuy => 'Purchases';

  @override
  String get analyticsCatFees => 'Fees';

  @override
  String get analyticsCatIn => 'Received';

  @override
  String get analyticsCatOut => 'Sent';

  @override
  String get analyticsCatSell => 'Sales';

  @override
  String get analyticsCatSwap => 'Swaps';

  @override
  String get analyticsCount => 'Transactions';

  @override
  String get analyticsFees => 'Fees';

  @override
  String get analyticsInflow => 'Income';

  @override
  String get analyticsMonth => 'Month';

  @override
  String get analyticsNote => 'Amounts are converted at the current rate';

  @override
  String get analyticsOutflow => 'Spent';

  @override
  String get analyticsTitle => 'Analytics';

  @override
  String get analyticsTotal => 'Total';

  @override
  String get analyticsWeek => 'Week';

  @override
  String get assetContract => 'Token contract';

  @override
  String get assetEstimateNote =>
      'Test coins are shown at mainnet prices — this is only an estimate.';

  @override
  String get assetExplorer => 'View address in explorer';

  @override
  String get assetPrice => 'Price';

  @override
  String get biometricsEnable => 'Enable';

  @override
  String get biometricsFace => 'Face ID';

  @override
  String get biometricsFailed =>
      'Couldn\'t verify. You can enable it later in Settings.';

  @override
  String get biometricsFinger => 'Fingerprint';

  @override
  String get biometricsLater => 'Later';

  @override
  String get biometricsPrompt => 'Confirm to enable biometrics';

  @override
  String get biometricsSubtitle => 'Your PIN will always work as a backup.';

  @override
  String biometricsTitle(Object name) {
    return 'Use $name to unlock and confirm?';
  }

  @override
  String get buyAsset => 'What to buy';

  @override
  String get buyAuthReason => 'Confirm the demo purchase';

  @override
  String get buyBuy => 'Buy';

  @override
  String get buyCard => 'Bank card';

  @override
  String get buyConfirmPay => 'Confirm';

  @override
  String get buyDemoMerchant => 'Demo partner';

  @override
  String get buyEnterAmount => 'Enter an amount to see the quote';

  @override
  String buyLimits(Object min, Object max) {
    return 'From $min to $max';
  }

  @override
  String buyMax(Object amount) {
    return 'The maximum amount is $amount';
  }

  @override
  String get buyMethod => 'Payment method';

  @override
  String buyMin(Object amount) {
    return 'The minimum amount is $amount';
  }

  @override
  String get buyNetworkFee => 'Network fee';

  @override
  String get buyPartnerNote =>
      'In production, a licensed partner processes the payment and delivers the coins.';

  @override
  String get buyPayTo => 'Pay to';

  @override
  String get buyPaymentCard => 'Card';

  @override
  String buyProviderFee(Object pct) {
    return 'Provider fee $pct%';
  }

  @override
  String get buyRate => 'Rate';

  @override
  String buyRefreshIn(Object sec) {
    return 'Rate refreshes in ${sec}s';
  }

  @override
  String get buySuccessTitle => 'Purchase complete';

  @override
  String get buyTitle => 'Buy';

  @override
  String get buyTotal => 'Total';

  @override
  String buyYouGet(Object amount, Object symbol) {
    return 'You get ≈ $amount $symbol';
  }

  @override
  String get buyYouPay => 'You pay';

  @override
  String get changePinCurrent => 'Enter your current PIN';

  @override
  String get changePinDone => 'PIN changed';

  @override
  String get changePinNew => 'New PIN';

  @override
  String get changePinTitle => 'Change PIN';

  @override
  String get chartHigh => 'High';

  @override
  String get chartHoldingsNote =>
      'Today\'s holdings at past prices. Not a record of your past balances.';

  @override
  String get chartLow => 'Low';

  @override
  String get chartNoApi =>
      'The chart needs the MONVEX API, and this build has no address for it.';

  @override
  String chartSummary(
    Object range,
    Object from,
    Object to,
    Object low,
    Object high,
  ) {
    return 'Chart, $range: from $from to $to. Lowest $low, highest $high.';
  }

  @override
  String get commonBack => 'Back';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonClose => 'Close';

  @override
  String get commonConnecting => 'Connecting…';

  @override
  String get commonContinue => 'Continue';

  @override
  String get commonCopy => 'Copy';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonLoading => 'Loading…';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonSave => 'Save';

  @override
  String get commonShare => 'Share';

  @override
  String get commonSoon => 'Soon';

  @override
  String get commonTestnetBanner => 'TESTNET · COINS HAVE NO VALUE';

  @override
  String get commonUsePin => 'Use PIN';

  @override
  String get confirmAction => 'You are signing';

  @override
  String get confirmActionCoin => 'A coin transfer';

  @override
  String confirmActionToken(Object contract) {
    return 'A token transfer: transfer() on contract $contract. It gives nobody permission to spend your tokens.';
  }

  @override
  String get confirmActivation =>
      'The recipient address isn\'t activated yet — the network charges an activation fee.';

  @override
  String get confirmAsset => 'Asset';

  @override
  String get confirmConfirm => 'Confirm';

  @override
  String confirmEnergy(Object energy) {
    return 'Energy: ~$energy';
  }

  @override
  String get confirmFee => 'Network fee (estimate)';

  @override
  String get confirmLookalikeCheck => 'I\'ve checked the full address';

  @override
  String confirmLookalikeText(Object known) {
    return 'Scammers create addresses with the same first and last characters. Compare the full address. Past recipient: $known';
  }

  @override
  String get confirmLookalikeTitle =>
      'The address looks like a past recipient, but it\'s different';

  @override
  String get confirmNetwork => 'Network';

  @override
  String get confirmSelfSend =>
      'You\'re sending to your own address. Only the fee will be spent.';

  @override
  String get confirmTitle => 'Confirm';

  @override
  String get confirmTo => 'Recipient';

  @override
  String get confirmTotal => 'Total';

  @override
  String confirmUnresolved(Object amount, Object to) {
    return 'An earlier transfer of $amount to $to got no answer from the network. It may still go through. Sending again could pay twice.';
  }

  @override
  String get confirmUnresolvedCheck =>
      'I understand and want to send another transfer';

  @override
  String get contactsAdd => 'Add contact';

  @override
  String get contactsAddress => 'Address';

  @override
  String get contactsDelete => 'Delete contact';

  @override
  String get contactsDeleted => 'Contact deleted';

  @override
  String get contactsEditTitle => 'Contact';

  @override
  String get contactsEmpty =>
      'Save addresses you send to often so you don\'t have to type them again';

  @override
  String get contactsName => 'Name';

  @override
  String get contactsNamePlaceholder => 'For example, Alex';

  @override
  String get contactsNetwork => 'Network';

  @override
  String get contactsNewTitle => 'New contact';

  @override
  String get contactsSaveRecipient => 'Save to address book';

  @override
  String get contactsSaved => 'Contact saved';

  @override
  String get contactsTitle => 'Address book';

  @override
  String get copied => 'Copied';

  @override
  String get createWarningC1 =>
      'If I lose the phrase, nobody can recover my funds';

  @override
  String get createWarningC2 =>
      'Anyone who learns the phrase can take all my money';

  @override
  String get createWarningC3 => 'Support will never ask me for this phrase';

  @override
  String get createWarningShow => 'Show phrase';

  @override
  String get createWarningTitle => 'You\'re about to see your secret phrase';

  @override
  String get currencyAED => 'UAE dirham';

  @override
  String get currencyCNY => 'Chinese yuan';

  @override
  String get currencyEUR => 'Euro';

  @override
  String get currencyKZT => 'Kazakhstani tenge';

  @override
  String get currencyUSD => 'US dollar';

  @override
  String get demoBanner => 'DEMO BALANCE · NO BLOCKCHAIN';

  @override
  String get demoCreditedNote =>
      'Demo mode: coins were added to the demo balance. No real payment or blockchain transaction was made.';

  @override
  String get demoDebitedNote =>
      'Demo mode: coins were taken from the demo balance. No real payout or blockchain transaction was made.';

  @override
  String get demoEmptyText =>
      'Buy coins with the Buy button — they appear on the demo balance right away. Then you can send them to the second phone.';

  @override
  String get demoEmptyTitle => 'Your wallet is empty';

  @override
  String get demoLabel => 'Demo';

  @override
  String get demoPaymentNotProcessed => 'Demo: no payment is made';

  @override
  String demoReceived(Object amount, Object symbol) {
    return 'Received $amount $symbol';
  }

  @override
  String get demoReference => 'Demo reference';

  @override
  String get demoShort => 'DEMO';

  @override
  String get demoSuccessNote =>
      'Demo: no payment was made and no coins were credited. In production, a licensed partner handles the purchase.';

  @override
  String get demoSwapBadge => 'Demo: the swap runs on the demo balance';

  @override
  String get demoSwapNote =>
      'Demo mode: the swap ran on the demo balance. No real trade or blockchain transaction was made.';

  @override
  String get errorsGeneric => 'Something went wrong. Please try again.';

  @override
  String get errorsNetwork => 'No connection. Check the network and try again.';

  @override
  String get errorsNoSecureRandom =>
      'This device has no secure random number generator. A wallet can\'t be created.';

  @override
  String get errorsNotConfigured => 'Not configured';

  @override
  String get errorsRateLimited =>
      'Too many requests. Wait a moment and try again.';

  @override
  String errorsRequestId(Object id) {
    return 'Request ID: $id';
  }

  @override
  String get faucetsTitle => 'Test coin faucets';

  @override
  String get historyAll => 'All';

  @override
  String get historyAllAssets => 'All assets';

  @override
  String get historyBuy => 'Purchase';

  @override
  String get historyEmpty => 'No transactions yet';

  @override
  String get historyFilterIn => 'Incoming';

  @override
  String get historyFilterOut => 'Outgoing';

  @override
  String get historyFilterRamp => 'Buys & sells';

  @override
  String get historyFilterSwap => 'Swaps';

  @override
  String get historyLoadError => 'Couldn\'t load history. Pull down to retry.';

  @override
  String get historyLoadFailed =>
      'History didn\'t load. Check your connection and try again.';

  @override
  String get historyLocalPending =>
      'Sent from this phone, waiting for the network';

  @override
  String historyPartialError(Object assets) {
    return 'Couldn\'t load history for: $assets';
  }

  @override
  String get historyReceived => 'Received';

  @override
  String get historySelf => 'To yourself';

  @override
  String get historySell => 'Sale';

  @override
  String get historySent => 'Sent';

  @override
  String get historyShowHidden => 'Show hidden';

  @override
  String get historyStatusConfirmed => 'Completed';

  @override
  String get historyStatusFailed => 'Failed';

  @override
  String get historyStatusPending => 'Pending';

  @override
  String get historySwap => 'Swap';

  @override
  String get historyTitle => 'History';

  @override
  String get historyToday => 'Today';

  @override
  String get historyYesterday => 'Yesterday';

  @override
  String get home24h => '24h';

  @override
  String get homeAll => 'All';

  @override
  String get homeAssets => 'Assets';

  @override
  String homeBalanceOf(Object symbol) {
    return '$symbol balance';
  }

  @override
  String get homeBuy => 'Buy';

  @override
  String homeChange24h(Object change) {
    return '$change in 24h';
  }

  @override
  String get homeChartDemo =>
      'Demo prices: CoinGecko is unavailable, the chart is simulated';

  @override
  String get homeChartEmpty => 'Buy assets to see the chart';

  @override
  String get homeChartError => 'Couldn\'t load the chart. Tap to retry.';

  @override
  String get homeDemoWallet => 'demo balance';

  @override
  String get homeEmptyText =>
      'Your wallet is empty. Get free test coins from the faucets below — they have no real value.';

  @override
  String get homeEmptyTitle => 'Get test coins';

  @override
  String get homeEstimate => 'Estimated at mainnet prices';

  @override
  String get homeHideBalance => 'Hide balance';

  @override
  String get homeLastKnown => 'Last known amount, not updated';

  @override
  String get homeNoActivity => 'No activity yet';

  @override
  String get homeNoPrices => 'Rates are unavailable, fiat values are hidden';

  @override
  String get homeOffline => 'No network connection, showing the latest data';

  @override
  String get homeOfflineNoData => 'No network connection. Pull down to retry.';

  @override
  String get homeOfflineShort => 'Offline';

  @override
  String get homePeriod1D => 'in 24h';

  @override
  String get homePeriod1M => 'this month';

  @override
  String get homePeriod1W => 'this week';

  @override
  String get homePeriod1Y => 'this year';

  @override
  String get homePortfolio => 'Portfolio value';

  @override
  String homePriceAt(Object time) {
    return 'rates as of $time';
  }

  @override
  String homePriceOf(Object symbol) {
    return '$symbol price';
  }

  @override
  String get homeRange1D => '24h';

  @override
  String get homeRange1M => 'Month';

  @override
  String get homeRange1W => 'Week';

  @override
  String get homeRange1Y => 'Year';

  @override
  String get homeReceive => 'Receive';

  @override
  String get homeRecent => 'Recent activity';

  @override
  String get homeSeeAll => 'See all';

  @override
  String get homeSell => 'Sell';

  @override
  String get homeSend => 'Send';

  @override
  String get homeShowBalance => 'Show balance';

  @override
  String get homeSwap => 'Swap';

  @override
  String get homeTestnetWallet => 'testnets';

  @override
  String get homeToggleHidden => 'Hide or show amounts';

  @override
  String get homeTotalBalance => 'Total balance';

  @override
  String get homeWalletName => 'Main';

  @override
  String get importErrorChecksum =>
      'The phrase failed the check. Check the word order.';

  @override
  String importErrorCount(Object n) {
    return '12 or 24 words needed, now: $n';
  }

  @override
  String importErrorWord(Object n) {
    return 'Word #$n is not in the word list';
  }

  @override
  String get importModeCells => 'Word by word';

  @override
  String get importModeText => 'As text';

  @override
  String get importPlaceholder => 'word1 word2 word3 …';

  @override
  String get importSubtitle => 'Enter your 12 or 24 word secret phrase.';

  @override
  String get importTitle => 'Restore wallet';

  @override
  String importWordN(Object n) {
    return 'Word $n';
  }

  @override
  String get importWords12 => '12 words';

  @override
  String get importWords24 => '24 words';

  @override
  String get integrationsNameBankPayments => 'Bank payments';

  @override
  String get integrationsNameFxRates => 'Exchange rates';

  @override
  String get integrationsNameMerchantQr => 'Merchant QR payments';

  @override
  String get integrationsNameOffRamp => 'Selling crypto to a card or account';

  @override
  String get integrationsNameOnRamp => 'Buying crypto with fiat';

  @override
  String get integrationsNamePush => 'Push notifications';

  @override
  String get integrationsNameSwap => 'Crypto swap';

  @override
  String get integrationsNameWalletPay =>
      'Apple Pay and Google Pay via a payment provider';

  @override
  String get integrationsNeedsPartner =>
      'This feature needs a licensed partner. Until one is connected the operation is unavailable and no money is charged.';

  @override
  String get integrationsNeedsSetup =>
      'This feature is not set up yet. You can try it in DEMO mode.';

  @override
  String get integrationsNotConfiguredTitle => 'Not connected';

  @override
  String get integrationsOpenModes => 'App mode';

  @override
  String get languageSystem => 'System language';

  @override
  String get legalPrivacyTitle => 'Privacy Policy';

  @override
  String get legalStub =>
      'This is a demo. Legal documents will be added in the production app.';

  @override
  String get legalTermsTitle => 'Terms of Use';

  @override
  String get lockWalletNow => 'Lock wallet now';

  @override
  String get modeBlocked => 'Blocked';

  @override
  String get modeBlockerBackend => 'Backend API (MONVEX_API_URL)';

  @override
  String get modeBlockerBundleId =>
      'The company\'s official Bundle ID / package';

  @override
  String get modeBlockerKeyProtection =>
      'Phrase encrypted with a key bound to device biometrics';

  @override
  String get modeBlockerLegal => 'Legal opinion and licences';

  @override
  String get modeBlockerLicensedPartners =>
      'Contracts with licensed partners for fiat operations';

  @override
  String get modeBlockerMainnetConfig =>
      'Main network configuration and reliable RPC providers';

  @override
  String get modeBlockerSecurityAudit => 'External security audit';

  @override
  String get modeBlockersTitle => 'What PRODUCTION needs';

  @override
  String get modeConfirmText =>
      'The screen will reload. Your wallet and phrase stay.';

  @override
  String modeConfirmTitle(Object mode) {
    return 'Switch to $mode?';
  }

  @override
  String get modeCurrent => 'Current';

  @override
  String get modeDescDEMO =>
      'Demo balance on this device. Buy, sell and swap are simulated; no blockchain is used.';

  @override
  String get modeDescPRODUCTION =>
      'Main networks and real money. Blocked until the conditions below are met.';

  @override
  String get modeDescTESTNET =>
      'Real transactions on the Sepolia, Nile and Testnet4 test networks. Coins have no value. Buy and swap are not connected.';

  @override
  String get modeNameDEMO => 'DEMO';

  @override
  String get modeNamePRODUCTION => 'PRODUCTION';

  @override
  String get modeNameTESTNET => 'TESTNET';

  @override
  String get modeProductionUnavailable =>
      'PRODUCTION is disabled in this build.';

  @override
  String get modeSimulatorNote =>
      'On the demo page each phone has its own storage. The mode is chosen here, not by the page address.';

  @override
  String get modeSubtitle =>
      'The mode decides what money the app works with. Your phrase and addresses are the same in every mode.';

  @override
  String get modeSwitch => 'Switch';

  @override
  String modeSwitched(Object mode) {
    return 'Mode: $mode';
  }

  @override
  String get modeTitle => 'App mode';

  @override
  String get notificationsAccount => 'MONVEX account';

  @override
  String notificationsBuy(Object amount) {
    return 'Bought $amount';
  }

  @override
  String get notificationsClear => 'Clear all';

  @override
  String get notificationsDevice => 'On this device';

  @override
  String get notificationsEmpty =>
      'Incoming payments, transfers and swaps will appear here';

  @override
  String notificationsFailed(Object amount) {
    return 'Transfer of $amount failed';
  }

  @override
  String notificationsIn(Object amount) {
    return 'Received $amount';
  }

  @override
  String get notificationsMarkAll => 'Mark all as read';

  @override
  String notificationsOut(Object amount) {
    return 'Sent $amount';
  }

  @override
  String notificationsReceived(Object amount, Object symbol) {
    return 'Received $amount $symbol';
  }

  @override
  String notificationsSell(Object amount) {
    return 'Sold $amount';
  }

  @override
  String get notificationsSignIn =>
      'Sign in to a MONVEX account to also get notifications from the server.';

  @override
  String notificationsSwap(Object from, Object to) {
    return 'Swapped $from → $to';
  }

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingText1 =>
      'The recovery phrase is created and encrypted on the device. MONVEX servers never see it.';

  @override
  String get onboardingText2 =>
      'Ethereum, TRON and Bitcoin test networks, with address checks before every transfer.';

  @override
  String get onboardingText3 =>
      'Start on test networks, where coins have no value, or switch to the demo balance in Settings.';

  @override
  String get onboardingTitle1 => 'Your keys stay on this phone';

  @override
  String get onboardingTitle2 => 'Send, receive, pay by QR';

  @override
  String get onboardingTitle3 => 'Try it without risk';

  @override
  String payAmountLabel(Object symbol) {
    return 'Amount, $symbol';
  }

  @override
  String get payChangeAmount => 'Change amount';

  @override
  String get payClear => 'Clear';

  @override
  String get payCopyLink => 'Copy link';

  @override
  String get payCreateRequest => 'Create QR code';

  @override
  String get payFromQr =>
      'Details come from a payment request. Check the address and amount before sending.';

  @override
  String get payInvalid => 'Couldn\'t recognize an address or payment link';

  @override
  String get payLinkCopied => 'Payment link copied';

  @override
  String get payManualLabel => 'Payment link or address';

  @override
  String get payRequestAmount => 'Request amount';

  @override
  String get payRequestExpired => 'This payment request is no longer open.';

  @override
  String payRequestFrom(Object name) {
    return 'Payment request: $name';
  }

  @override
  String get payRequestLabel => 'Payment request';

  @override
  String payRequestModeMismatch(Object mode) {
    return 'This payment request was created in $mode mode. Switch to that mode to pay it.';
  }

  @override
  String get payScanHint =>
      'Point the camera at a QR code with an address or payment request';

  @override
  String get payScanTitle => 'Scan to pay';

  @override
  String get payWebHint =>
      'On a laptop it is easier to paste the link: on the other phone open Receive → Request amount → Copy link.';

  @override
  String get payWrongNetwork =>
      'This address or link is for another network (for example a main network). Only Sepolia, Nile and Testnet4 are supported.';

  @override
  String get pickerChooseNetwork => 'Choose a network';

  @override
  String pickerNetworks(Object count) {
    return '$count networks';
  }

  @override
  String get pinConfirmSubtitle => 'Enter the same PIN again';

  @override
  String get pinConfirmTitle => 'Repeat the PIN';

  @override
  String get pinCreateFailed =>
      'Couldn\'t save the wallet. Please start again.';

  @override
  String get pinCreating => 'Creating your wallet…';

  @override
  String get pinDelete => 'Delete';

  @override
  String get pinEnterTitle => 'Enter your PIN';

  @override
  String pinLocked(Object time) {
    return 'Too many attempts. Try again in $time';
  }

  @override
  String get pinMismatch => 'The PINs don\'t match. Try again.';

  @override
  String get pinSetSubtitle => '6 digits to unlock and confirm';

  @override
  String get pinSetTitle => 'Create a PIN';

  @override
  String get pinUseBiometrics => 'Use biometrics';

  @override
  String get pinWeak =>
      'This PIN is too simple. Avoid repeated or sequential digits.';

  @override
  String pinWrong(Object n) {
    return 'Wrong PIN. Attempts before lock: $n';
  }

  @override
  String get portfolioChange => '24h change';

  @override
  String get portfolioEmpty => 'No assets yet';

  @override
  String get pricesDemoNote => 'Demo prices, not market data';

  @override
  String get receiveCopied => 'Address copied';

  @override
  String receiveNetworkOnly(Object network) {
    return 'Network: $network';
  }

  @override
  String get receivePickTitle => 'What to receive?';

  @override
  String get receiveQrLabel => 'Address QR code';

  @override
  String receiveTitle(Object symbol) {
    return 'Receive $symbol';
  }

  @override
  String get receiveUsdtWarning =>
      'This is a TRON network address. Don\'t send USDT from Ethereum here.';

  @override
  String receiveWarning(Object asset, Object network) {
    return 'Send only $asset on $network to this address. Coins from another network may be lost.';
  }

  @override
  String get receiveYourAddress => 'Your address';

  @override
  String get resetConfirm => 'Delete wallet';

  @override
  String get resetForgotText =>
      'A PIN can\'t be recovered. Delete the wallet from this phone and restore it with your secret phrase — your funds stay where they are.';

  @override
  String get resetForgotTitle => 'Forgot your PIN?';

  @override
  String get resetPinReason => 'Confirm wallet deletion';

  @override
  String get resetText =>
      'The wallet will be removed from this phone. You can only restore it with your secret phrase.';

  @override
  String get resetTitle => 'Delete wallet';

  @override
  String resetTypeWord(Object word) {
    return 'Type $word to confirm';
  }

  @override
  String get resetWarning =>
      'Without the secret phrase, access to your funds will be lost forever.';

  @override
  String get resultDone => 'Done';

  @override
  String get resultError => 'Error';

  @override
  String get resultErrorsKey => 'Couldn\'t access the wallet key.';

  @override
  String get resultErrorsNetwork =>
      'No network connection. The transaction wasn\'t sent.';

  @override
  String get resultErrorsRejected => 'The network rejected the transaction.';

  @override
  String resultErrorsRejectedWith(Object message) {
    return 'The network rejected the transaction: $message';
  }

  @override
  String get resultErrorsTampered =>
      'The node returned a transaction that doesn\'t match yours. Signing was cancelled.';

  @override
  String get resultOpenExplorer => 'Open in explorer';

  @override
  String get resultPendingNote =>
      'The transaction will show in history as “Pending”.';

  @override
  String get resultRetry => 'Try again';

  @override
  String get resultSending => 'Sending…';

  @override
  String get resultSent => 'Sent';

  @override
  String get resultUnknown => 'No answer from the network';

  @override
  String get resultUnknownHistory => 'Open history';

  @override
  String get resultUnknownText =>
      'The transfer was signed and handed over, but the network did not reply. It may still go through. Do not send it again yet: MONVEX keeps checking and shows the result in History.';

  @override
  String get scanAllow => 'Allow camera';

  @override
  String get scanHint => 'Point the camera at the address QR code';

  @override
  String get scanPermission => 'Camera access is needed to scan an address.';

  @override
  String get scanTitle => 'Scan QR';

  @override
  String get scanUnsupported =>
      'This QR code uses a format MONVEX does not support, such as a token contract call.';

  @override
  String get securityActiveNow => 'active now';

  @override
  String get securityActivity => 'Security events on this device';

  @override
  String get securityBiometricNote =>
      'The operating system releases the wallet key only after your fingerprint or face matches. Adding a new fingerprint or face turns this off until you enter the PIN again.';

  @override
  String get securityBrowser => 'Browser';

  @override
  String get securityCheckAutoLock => 'Auto-lock within 1 minute';

  @override
  String get securityCheckBio => 'Biometric login';

  @override
  String get securityCheckBioNA => 'Biometrics unavailable on this device';

  @override
  String get securityCheckHide => 'Balance hidden on launch';

  @override
  String get securityCheckPin => 'PIN code is set';

  @override
  String securityDemoPhone(Object id) {
    return 'Phone $id';
  }

  @override
  String get securityDevices => 'Devices';

  @override
  String get securityEventBioOff => 'Biometrics turned off';

  @override
  String get securityEventBioOn => 'Biometrics turned on';

  @override
  String get securityEventCreated => 'Wallet created';

  @override
  String get securityEventPinChanged => 'PIN changed';

  @override
  String get securityEventPinFailed => 'Wrong PIN';

  @override
  String get securityEventSeedViewed => 'Recovery phrase viewed';

  @override
  String get securityEventUnlockBio => 'Unlocked with biometrics';

  @override
  String get securityEventUnlockPin => 'Unlocked with PIN';

  @override
  String get securityHideOnStart => 'Hide balance on launch';

  @override
  String get securityLevel => 'Protection level';

  @override
  String get securityLevelHigh => 'High';

  @override
  String get securityLevelLow => 'Low';

  @override
  String get securityLevelMedium => 'Medium';

  @override
  String get securityLogin => 'Sign-in';

  @override
  String get securityNoActivity => 'No events yet';

  @override
  String get securityPrivacy => 'Privacy';

  @override
  String get securityRecovery => 'Recovery';

  @override
  String get securityRowHint => 'PIN, biometrics, devices';

  @override
  String get securityScreenshotText =>
      'Delete the screenshot. Anyone who sees it can take your funds. Keep the phrase on paper only.';

  @override
  String get securityScreenshotTitle => 'Screenshot of your secret phrase';

  @override
  String get securityScreenshots => 'Screenshot protection';

  @override
  String get securityScreenshotsValue => 'Phrase screens';

  @override
  String get securityThisDevice => 'This device';

  @override
  String get securityTitle => 'Security';

  @override
  String get seedDone => 'I\'ve written it down';

  @override
  String get seedInstructions =>
      'Write the words down on paper, in order. Don\'t take photos or keep them in notes.';

  @override
  String get seedNoPhoto =>
      'Never show the phrase to anyone. Screenshots are blocked on this screen.';

  @override
  String get seedRegenerated =>
      'This is a new phrase. The previous one is no longer valid — write this one down.';

  @override
  String get seedReveal => 'Reveal';

  @override
  String get seedTitle => 'Secret phrase';

  @override
  String get sellAuthReason => 'Confirm the demo sale';

  @override
  String get sellCard => 'Card number for payout';

  @override
  String get sellCardHint =>
      'The number is checked on the device and never stored';

  @override
  String get sellCardInvalid => 'Check the card number';

  @override
  String get sellEnterAmount => 'Enter an amount to see the quote';

  @override
  String get sellReceiveIn => 'Receive in';

  @override
  String get sellSell => 'Sell';

  @override
  String get sellSuccessTitle => 'Sale order created';

  @override
  String get sellTitle => 'Sell';

  @override
  String sellYouGet(Object amount) {
    return 'You get ≈ $amount';
  }

  @override
  String get sellYouSell => 'You sell';

  @override
  String get sendAmount => 'Amount';

  @override
  String sendAuthReason(Object amount) {
    return 'Confirm sending $amount';
  }

  @override
  String get sendAvailable => 'Available';

  @override
  String get sendBtcReceiveOnly =>
      'Sending BTC is not available yet. You can receive Testnet4 BTC.';

  @override
  String sendContactMatch(Object name) {
    return 'Contact: $name';
  }

  @override
  String get sendErrorsAddressChecksum =>
      'The address has a typo: the checksum doesn\'t match';

  @override
  String get sendErrorsAddressFormat =>
      'This doesn\'t look like an address on this network';

  @override
  String sendErrorsAddressNetwork(Object network) {
    return 'This is an address from another network. A $network address is needed';
  }

  @override
  String get sendErrorsAmountFormat => 'Invalid amount';

  @override
  String get sendErrorsAmountZero => 'The amount must be greater than zero';

  @override
  String get sendErrorsInsufficientFunds => 'Insufficient funds';

  @override
  String get sendErrorsInsufficientWithFee =>
      'Not enough funds to cover the network fee';

  @override
  String sendErrorsNeedFeeCoin(Object amount, Object symbol) {
    return '~$amount more $symbol needed for the network fee';
  }

  @override
  String get sendFeeEstimate => 'Network fee';

  @override
  String get sendFeeUnavailable => 'Couldn\'t estimate the fee';

  @override
  String get sendMax => 'Max';

  @override
  String sendNetwork(Object network) {
    return 'Network: $network';
  }

  @override
  String get sendNetworkSelect => 'Network';

  @override
  String get sendNotInMode => 'This asset can\'t be sent in the current mode.';

  @override
  String get sendPaste => 'Paste';

  @override
  String get sendPickTitle => 'What to send?';

  @override
  String get sendRecipient => 'Recipient address';

  @override
  String get sendScan => 'Scan QR';

  @override
  String sendTitle(Object symbol) {
    return 'Send $symbol';
  }

  @override
  String get sendToggleCurrency => 'Enter in fiat or in coin';

  @override
  String get settingsAbout => 'About';

  @override
  String get settingsAccountHint => 'Notifications and transfer tracking';

  @override
  String get settingsAutoLock => 'Auto-lock';

  @override
  String get settingsBiometrics => 'Biometrics';

  @override
  String get settingsBiometricsUnavailable => 'Unavailable';

  @override
  String get settingsChangePin => 'Change PIN';

  @override
  String get settingsCurrency => 'Currency';

  @override
  String get settingsDeleteWallet => 'Delete wallet';

  @override
  String get settingsGeneral => 'General';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLegacyNote =>
      'Wallets from the previous MONVEX app are restored with the recovery phrase; addresses stay the same.';

  @override
  String settingsLockMin(Object n) {
    return '$n min';
  }

  @override
  String get settingsLockNow => 'Immediately';

  @override
  String get settingsMode => 'App mode';

  @override
  String get settingsNetwork => 'Network';

  @override
  String get settingsNetworkDemo => 'Demo ledger';

  @override
  String get settingsNetworkTest => 'Testnet';

  @override
  String get settingsNotifications => 'Transfer notifications';

  @override
  String get settingsPayments => 'Payments';

  @override
  String get settingsProfile => 'Profile and account';

  @override
  String get settingsRestartOk => 'Restart';

  @override
  String get settingsRestartText =>
      'The app needs to restart to change the text direction.';

  @override
  String get settingsRestartTitle => 'The app will restart';

  @override
  String get settingsSecurity => 'Security';

  @override
  String get settingsShowSeed => 'Show secret phrase';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get showSeedAck => 'I understand the risk';

  @override
  String get showSeedAuthReason => 'Enter your PIN to view the phrase';

  @override
  String get showSeedShow => 'Show phrase';

  @override
  String get showSeedTitle => 'Secret phrase';

  @override
  String get showSeedWarningText =>
      'Anyone who sees the phrase gets full access to your funds. Support will never ask for it.';

  @override
  String get showSeedWarningTitle => 'Make sure nobody is watching';

  @override
  String get swapAmount => 'Amount';

  @override
  String get swapAuthReason => 'Confirm the swap';

  @override
  String swapFee(Object pct) {
    return 'Swap fee $pct%';
  }

  @override
  String get swapFlip => 'Swap direction';

  @override
  String get swapFrom => 'You give';

  @override
  String get swapRate => 'Rate';

  @override
  String get swapSubmit => 'Swap';

  @override
  String get swapSuccessTitle => 'Swap complete';

  @override
  String get swapTitle => 'Swap';

  @override
  String get swapTo => 'You get';

  @override
  String get swapTooSmall => 'Amount is too small to swap';

  @override
  String get swapYouGet => 'You will get';

  @override
  String get tabsAnalytics => 'Analytics';

  @override
  String get tabsHistory => 'History';

  @override
  String get tabsPortfolio => 'Portfolio';

  @override
  String get tabsSettings => 'Settings';

  @override
  String get tabsWallet => 'Wallet';

  @override
  String get testnetLabel => 'Testnet';

  @override
  String get txAmount => 'Amount';

  @override
  String txConfirmations(Object n, Object total) {
    return 'Confirmations: $n of $total';
  }

  @override
  String get txDate => 'Date';

  @override
  String get txDemoHash =>
      'Demo hash: this transaction does not exist on a blockchain.';

  @override
  String get txFee => 'Fee';

  @override
  String get txFrom => 'From';

  @override
  String get txHash => 'Transaction hash';

  @override
  String get txHashCopied => 'Hash copied';

  @override
  String get txNetwork => 'Network';

  @override
  String get txOpenExplorer => 'Open in explorer';

  @override
  String get txSimulated => 'Simulated';

  @override
  String get txStatus => 'Status';

  @override
  String get txStepConfirmed => 'Confirmed by the network';

  @override
  String get txStepFailed => 'The network rejected the transaction';

  @override
  String get txStepIncluded => 'Included in a block';

  @override
  String get txStepSent => 'Sent to the network';

  @override
  String get txTitle => 'Transaction';

  @override
  String get txTo => 'To';

  @override
  String txTracked(Object status) {
    return 'MONVEX tracking: $status';
  }

  @override
  String get txType => 'Type';

  @override
  String get txUncertain => 'Checking whether the network received it';

  @override
  String unlockBioPrompt(Object app) {
    return 'Unlock $app';
  }

  @override
  String get unlockBiometricFailed =>
      'Biometrics didn\'t work. Enter your PIN.';

  @override
  String get unlockForgot => 'Forgot PIN?';

  @override
  String get unlockTitle => 'Enter your PIN';

  @override
  String get verifyBackToPhrase => 'View the phrase again';

  @override
  String get verifySubtitle =>
      'Pick the right words. If you make a mistake, we\'ll create a new phrase and you\'ll need to write it down again.';

  @override
  String get verifyTitle => 'Check your phrase';

  @override
  String verifyWordN(Object n) {
    return 'Word #$n';
  }

  @override
  String get verifyWrong => 'Wrong word. Check what you wrote down.';

  @override
  String get verifyWrongRestart =>
      'Wrong word. For safety, we\'re creating a new phrase — write it down again.';

  @override
  String get walletErrorStorage =>
      'Couldn\'t read the secure storage of this device.';

  @override
  String get welcomeCreate => 'Create wallet';

  @override
  String get welcomeImport => 'I already have a wallet';

  @override
  String get welcomeSubtitle => 'Your keys. Your coins.';

  @override
  String get welcomeTerms => 'By continuing, you agree to the';

  @override
  String get welcomeTermsLink => 'Terms of Use';
}
