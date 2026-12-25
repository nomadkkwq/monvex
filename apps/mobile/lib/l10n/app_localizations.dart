import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
    Locale('ru'),
    Locale('zh'),
  ];

  /// No description provided for @accountDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Name (optional)'**
  String get accountDisplayName;

  /// No description provided for @accountEditName.
  ///
  /// In en, this message translates to:
  /// **'Edit name'**
  String get accountEditName;

  /// No description provided for @accountEmail.
  ///
  /// In en, this message translates to:
  /// **'E-mail'**
  String get accountEmail;

  /// No description provided for @accountEmailTaken.
  ///
  /// In en, this message translates to:
  /// **'An account with this e-mail already exists.'**
  String get accountEmailTaken;

  /// No description provided for @accountInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Wrong e-mail or password.'**
  String get accountInvalidCredentials;

  /// No description provided for @accountInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid e-mail address.'**
  String get accountInvalidEmail;

  /// No description provided for @accountName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get accountName;

  /// No description provided for @accountNoAccount.
  ///
  /// In en, this message translates to:
  /// **'No account'**
  String get accountNoAccount;

  /// No description provided for @accountNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'This build has no MONVEX API address (MONVEX_API_URL), so accounts are not available.'**
  String get accountNotConfigured;

  /// No description provided for @accountPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get accountPassword;

  /// No description provided for @accountPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'At least 10 characters'**
  String get accountPasswordHint;

  /// No description provided for @accountSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get accountSignIn;

  /// No description provided for @accountSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get accountSignOut;

  /// No description provided for @accountSignUp.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get accountSignUp;

  /// No description provided for @accountSignedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {email}'**
  String accountSignedInAs(Object email);

  /// No description provided for @accountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Optional. An account adds notifications and transfer tracking. Your recovery phrase and keys never leave this phone.'**
  String get accountSubtitle;

  /// No description provided for @accountTitle.
  ///
  /// In en, this message translates to:
  /// **'MONVEX account'**
  String get accountTitle;

  /// No description provided for @accountWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'Choose a longer password that is harder to guess.'**
  String get accountWeakPassword;

  /// No description provided for @analyticsAllocation.
  ///
  /// In en, this message translates to:
  /// **'Portfolio allocation'**
  String get analyticsAllocation;

  /// No description provided for @analyticsByType.
  ///
  /// In en, this message translates to:
  /// **'By operation type'**
  String get analyticsByType;

  /// No description provided for @analyticsCashflow.
  ///
  /// In en, this message translates to:
  /// **'Cash flow'**
  String get analyticsCashflow;

  /// No description provided for @analyticsCatBuy.
  ///
  /// In en, this message translates to:
  /// **'Purchases'**
  String get analyticsCatBuy;

  /// No description provided for @analyticsCatFees.
  ///
  /// In en, this message translates to:
  /// **'Fees'**
  String get analyticsCatFees;

  /// No description provided for @analyticsCatIn.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get analyticsCatIn;

  /// No description provided for @analyticsCatOut.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get analyticsCatOut;

  /// No description provided for @analyticsCatSell.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get analyticsCatSell;

  /// No description provided for @analyticsCatSwap.
  ///
  /// In en, this message translates to:
  /// **'Swaps'**
  String get analyticsCatSwap;

  /// No description provided for @analyticsCount.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get analyticsCount;

  /// No description provided for @analyticsFees.
  ///
  /// In en, this message translates to:
  /// **'Fees'**
  String get analyticsFees;

  /// No description provided for @analyticsInflow.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get analyticsInflow;

  /// No description provided for @analyticsMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get analyticsMonth;

  /// No description provided for @analyticsNote.
  ///
  /// In en, this message translates to:
  /// **'Amounts are converted at the current rate'**
  String get analyticsNote;

  /// No description provided for @analyticsOutflow.
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get analyticsOutflow;

  /// No description provided for @analyticsTitle.
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get analyticsTitle;

  /// No description provided for @analyticsTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get analyticsTotal;

  /// No description provided for @analyticsWeek.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get analyticsWeek;

  /// No description provided for @assetContract.
  ///
  /// In en, this message translates to:
  /// **'Token contract'**
  String get assetContract;

  /// No description provided for @assetEstimateNote.
  ///
  /// In en, this message translates to:
  /// **'Test coins are shown at mainnet prices — this is only an estimate.'**
  String get assetEstimateNote;

  /// No description provided for @assetExplorer.
  ///
  /// In en, this message translates to:
  /// **'View address in explorer'**
  String get assetExplorer;

  /// No description provided for @assetPrice.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get assetPrice;

  /// No description provided for @biometricsEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get biometricsEnable;

  /// No description provided for @biometricsFace.
  ///
  /// In en, this message translates to:
  /// **'Face ID'**
  String get biometricsFace;

  /// No description provided for @biometricsFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t verify. You can enable it later in Settings.'**
  String get biometricsFailed;

  /// No description provided for @biometricsFinger.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint'**
  String get biometricsFinger;

  /// No description provided for @biometricsLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get biometricsLater;

  /// No description provided for @biometricsPrompt.
  ///
  /// In en, this message translates to:
  /// **'Confirm to enable biometrics'**
  String get biometricsPrompt;

  /// No description provided for @biometricsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your PIN will always work as a backup.'**
  String get biometricsSubtitle;

  /// No description provided for @biometricsTitle.
  ///
  /// In en, this message translates to:
  /// **'Use {name} to unlock and confirm?'**
  String biometricsTitle(Object name);

  /// No description provided for @buyAsset.
  ///
  /// In en, this message translates to:
  /// **'What to buy'**
  String get buyAsset;

  /// No description provided for @buyAuthReason.
  ///
  /// In en, this message translates to:
  /// **'Confirm the demo purchase'**
  String get buyAuthReason;

  /// No description provided for @buyBuy.
  ///
  /// In en, this message translates to:
  /// **'Buy'**
  String get buyBuy;

  /// No description provided for @buyCard.
  ///
  /// In en, this message translates to:
  /// **'Bank card'**
  String get buyCard;

  /// No description provided for @buyConfirmPay.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get buyConfirmPay;

  /// No description provided for @buyDemoMerchant.
  ///
  /// In en, this message translates to:
  /// **'Demo partner'**
  String get buyDemoMerchant;

  /// No description provided for @buyEnterAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount to see the quote'**
  String get buyEnterAmount;

  /// No description provided for @buyLimits.
  ///
  /// In en, this message translates to:
  /// **'From {min} to {max}'**
  String buyLimits(Object min, Object max);

  /// No description provided for @buyMax.
  ///
  /// In en, this message translates to:
  /// **'The maximum amount is {amount}'**
  String buyMax(Object amount);

  /// No description provided for @buyMethod.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get buyMethod;

  /// No description provided for @buyMin.
  ///
  /// In en, this message translates to:
  /// **'The minimum amount is {amount}'**
  String buyMin(Object amount);

  /// No description provided for @buyNetworkFee.
  ///
  /// In en, this message translates to:
  /// **'Network fee'**
  String get buyNetworkFee;

  /// No description provided for @buyPartnerNote.
  ///
  /// In en, this message translates to:
  /// **'In production, a licensed partner processes the payment and delivers the coins.'**
  String get buyPartnerNote;

  /// No description provided for @buyPayTo.
  ///
  /// In en, this message translates to:
  /// **'Pay to'**
  String get buyPayTo;

  /// No description provided for @buyPaymentCard.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get buyPaymentCard;

  /// No description provided for @buyProviderFee.
  ///
  /// In en, this message translates to:
  /// **'Provider fee {pct}%'**
  String buyProviderFee(Object pct);

  /// No description provided for @buyRate.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get buyRate;

  /// No description provided for @buyRefreshIn.
  ///
  /// In en, this message translates to:
  /// **'Rate refreshes in {sec}s'**
  String buyRefreshIn(Object sec);

  /// No description provided for @buySuccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Purchase complete'**
  String get buySuccessTitle;

  /// No description provided for @buyTitle.
  ///
  /// In en, this message translates to:
  /// **'Buy'**
  String get buyTitle;

  /// No description provided for @buyTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get buyTotal;

  /// No description provided for @buyYouGet.
  ///
  /// In en, this message translates to:
  /// **'You get ≈ {amount} {symbol}'**
  String buyYouGet(Object amount, Object symbol);

  /// No description provided for @buyYouPay.
  ///
  /// In en, this message translates to:
  /// **'You pay'**
  String get buyYouPay;

  /// No description provided for @changePinCurrent.
  ///
  /// In en, this message translates to:
  /// **'Enter your current PIN'**
  String get changePinCurrent;

  /// No description provided for @changePinDone.
  ///
  /// In en, this message translates to:
  /// **'PIN changed'**
  String get changePinDone;

  /// No description provided for @changePinNew.
  ///
  /// In en, this message translates to:
  /// **'New PIN'**
  String get changePinNew;

  /// No description provided for @changePinTitle.
  ///
  /// In en, this message translates to:
  /// **'Change PIN'**
  String get changePinTitle;

  /// No description provided for @chartHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get chartHigh;

  /// No description provided for @chartHoldingsNote.
  ///
  /// In en, this message translates to:
  /// **'Today\'s holdings at past prices. Not a record of your past balances.'**
  String get chartHoldingsNote;

  /// No description provided for @chartLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get chartLow;

  /// No description provided for @chartNoApi.
  ///
  /// In en, this message translates to:
  /// **'The chart needs the MONVEX API, and this build has no address for it.'**
  String get chartNoApi;

  /// No description provided for @chartSummary.
  ///
  /// In en, this message translates to:
  /// **'Chart, {range}: from {from} to {to}. Lowest {low}, highest {high}.'**
  String chartSummary(
    Object range,
    Object from,
    Object to,
    Object low,
    Object high,
  );

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get commonConnecting;

  /// No description provided for @commonContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get commonContinue;

  /// No description provided for @commonCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get commonCopy;

  /// No description provided for @commonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// No description provided for @commonLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get commonLoading;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get commonShare;

  /// No description provided for @commonSoon.
  ///
  /// In en, this message translates to:
  /// **'Soon'**
  String get commonSoon;

  /// No description provided for @commonTestnetBanner.
  ///
  /// In en, this message translates to:
  /// **'TESTNET · COINS HAVE NO VALUE'**
  String get commonTestnetBanner;

  /// No description provided for @commonUsePin.
  ///
  /// In en, this message translates to:
  /// **'Use PIN'**
  String get commonUsePin;

  /// No description provided for @confirmAction.
  ///
  /// In en, this message translates to:
  /// **'You are signing'**
  String get confirmAction;

  /// No description provided for @confirmActionCoin.
  ///
  /// In en, this message translates to:
  /// **'A coin transfer'**
  String get confirmActionCoin;

  /// No description provided for @confirmActionToken.
  ///
  /// In en, this message translates to:
  /// **'A token transfer: transfer() on contract {contract}. It gives nobody permission to spend your tokens.'**
  String confirmActionToken(Object contract);

  /// No description provided for @confirmActivation.
  ///
  /// In en, this message translates to:
  /// **'The recipient address isn\'t activated yet — the network charges an activation fee.'**
  String get confirmActivation;

  /// No description provided for @confirmAsset.
  ///
  /// In en, this message translates to:
  /// **'Asset'**
  String get confirmAsset;

  /// No description provided for @confirmConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirmConfirm;

  /// No description provided for @confirmEnergy.
  ///
  /// In en, this message translates to:
  /// **'Energy: ~{energy}'**
  String confirmEnergy(Object energy);

  /// No description provided for @confirmFee.
  ///
  /// In en, this message translates to:
  /// **'Network fee (estimate)'**
  String get confirmFee;

  /// No description provided for @confirmLookalikeCheck.
  ///
  /// In en, this message translates to:
  /// **'I\'ve checked the full address'**
  String get confirmLookalikeCheck;

  /// No description provided for @confirmLookalikeText.
  ///
  /// In en, this message translates to:
  /// **'Scammers create addresses with the same first and last characters. Compare the full address. Past recipient: {known}'**
  String confirmLookalikeText(Object known);

  /// No description provided for @confirmLookalikeTitle.
  ///
  /// In en, this message translates to:
  /// **'The address looks like a past recipient, but it\'s different'**
  String get confirmLookalikeTitle;

  /// No description provided for @confirmNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get confirmNetwork;

  /// No description provided for @confirmSelfSend.
  ///
  /// In en, this message translates to:
  /// **'You\'re sending to your own address. Only the fee will be spent.'**
  String get confirmSelfSend;

  /// No description provided for @confirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirmTitle;

  /// No description provided for @confirmTo.
  ///
  /// In en, this message translates to:
  /// **'Recipient'**
  String get confirmTo;

  /// No description provided for @confirmTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get confirmTotal;

  /// No description provided for @confirmUnresolved.
  ///
  /// In en, this message translates to:
  /// **'An earlier transfer of {amount} to {to} got no answer from the network. It may still go through. Sending again could pay twice.'**
  String confirmUnresolved(Object amount, Object to);

  /// No description provided for @confirmUnresolvedCheck.
  ///
  /// In en, this message translates to:
  /// **'I understand and want to send another transfer'**
  String get confirmUnresolvedCheck;

  /// No description provided for @contactsAdd.
  ///
  /// In en, this message translates to:
  /// **'Add contact'**
  String get contactsAdd;

  /// No description provided for @contactsAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get contactsAddress;

  /// No description provided for @contactsDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete contact'**
  String get contactsDelete;

  /// No description provided for @contactsDeleted.
  ///
  /// In en, this message translates to:
  /// **'Contact deleted'**
  String get contactsDeleted;

  /// No description provided for @contactsEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Contact'**
  String get contactsEditTitle;

  /// No description provided for @contactsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Save addresses you send to often so you don\'t have to type them again'**
  String get contactsEmpty;

  /// No description provided for @contactsName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get contactsName;

  /// No description provided for @contactsNamePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'For example, Alex'**
  String get contactsNamePlaceholder;

  /// No description provided for @contactsNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get contactsNetwork;

  /// No description provided for @contactsNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New contact'**
  String get contactsNewTitle;

  /// No description provided for @contactsSaveRecipient.
  ///
  /// In en, this message translates to:
  /// **'Save to address book'**
  String get contactsSaveRecipient;

  /// No description provided for @contactsSaved.
  ///
  /// In en, this message translates to:
  /// **'Contact saved'**
  String get contactsSaved;

  /// No description provided for @contactsTitle.
  ///
  /// In en, this message translates to:
  /// **'Address book'**
  String get contactsTitle;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @createWarningC1.
  ///
  /// In en, this message translates to:
  /// **'If I lose the phrase, nobody can recover my funds'**
  String get createWarningC1;

  /// No description provided for @createWarningC2.
  ///
  /// In en, this message translates to:
  /// **'Anyone who learns the phrase can take all my money'**
  String get createWarningC2;

  /// No description provided for @createWarningC3.
  ///
  /// In en, this message translates to:
  /// **'Support will never ask me for this phrase'**
  String get createWarningC3;

  /// No description provided for @createWarningShow.
  ///
  /// In en, this message translates to:
  /// **'Show phrase'**
  String get createWarningShow;

  /// No description provided for @createWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re about to see your secret phrase'**
  String get createWarningTitle;

  /// No description provided for @currencyAED.
  ///
  /// In en, this message translates to:
  /// **'UAE dirham'**
  String get currencyAED;

  /// No description provided for @currencyCNY.
  ///
  /// In en, this message translates to:
  /// **'Chinese yuan'**
  String get currencyCNY;

  /// No description provided for @currencyEUR.
  ///
  /// In en, this message translates to:
  /// **'Euro'**
  String get currencyEUR;

  /// No description provided for @currencyKZT.
  ///
  /// In en, this message translates to:
  /// **'Kazakhstani tenge'**
  String get currencyKZT;

  /// No description provided for @currencyUSD.
  ///
  /// In en, this message translates to:
  /// **'US dollar'**
  String get currencyUSD;

  /// No description provided for @demoBanner.
  ///
  /// In en, this message translates to:
  /// **'DEMO BALANCE · NO BLOCKCHAIN'**
  String get demoBanner;

  /// No description provided for @demoCreditedNote.
  ///
  /// In en, this message translates to:
  /// **'Demo mode: coins were added to the demo balance. No real payment or blockchain transaction was made.'**
  String get demoCreditedNote;

  /// No description provided for @demoDebitedNote.
  ///
  /// In en, this message translates to:
  /// **'Demo mode: coins were taken from the demo balance. No real payout or blockchain transaction was made.'**
  String get demoDebitedNote;

  /// No description provided for @demoEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Buy coins with the Buy button — they appear on the demo balance right away. Then you can send them to the second phone.'**
  String get demoEmptyText;

  /// No description provided for @demoEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your wallet is empty'**
  String get demoEmptyTitle;

  /// No description provided for @demoLabel.
  ///
  /// In en, this message translates to:
  /// **'Demo'**
  String get demoLabel;

  /// No description provided for @demoPaymentNotProcessed.
  ///
  /// In en, this message translates to:
  /// **'Demo: no payment is made'**
  String get demoPaymentNotProcessed;

  /// No description provided for @demoReceived.
  ///
  /// In en, this message translates to:
  /// **'Received {amount} {symbol}'**
  String demoReceived(Object amount, Object symbol);

  /// No description provided for @demoReference.
  ///
  /// In en, this message translates to:
  /// **'Demo reference'**
  String get demoReference;

  /// No description provided for @demoShort.
  ///
  /// In en, this message translates to:
  /// **'DEMO'**
  String get demoShort;

  /// No description provided for @demoSuccessNote.
  ///
  /// In en, this message translates to:
  /// **'Demo: no payment was made and no coins were credited. In production, a licensed partner handles the purchase.'**
  String get demoSuccessNote;

  /// No description provided for @demoSwapBadge.
  ///
  /// In en, this message translates to:
  /// **'Demo: the swap runs on the demo balance'**
  String get demoSwapBadge;

  /// No description provided for @demoSwapNote.
  ///
  /// In en, this message translates to:
  /// **'Demo mode: the swap ran on the demo balance. No real trade or blockchain transaction was made.'**
  String get demoSwapNote;

  /// No description provided for @errorsGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorsGeneric;

  /// No description provided for @errorsNetwork.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check the network and try again.'**
  String get errorsNetwork;

  /// No description provided for @errorsNoSecureRandom.
  ///
  /// In en, this message translates to:
  /// **'This device has no secure random number generator. A wallet can\'t be created.'**
  String get errorsNoSecureRandom;

  /// No description provided for @errorsNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get errorsNotConfigured;

  /// No description provided for @errorsRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many requests. Wait a moment and try again.'**
  String get errorsRateLimited;

  /// No description provided for @errorsRequestId.
  ///
  /// In en, this message translates to:
  /// **'Request ID: {id}'**
  String errorsRequestId(Object id);

  /// No description provided for @faucetsTitle.
  ///
  /// In en, this message translates to:
  /// **'Test coin faucets'**
  String get faucetsTitle;

  /// No description provided for @historyAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get historyAll;

  /// No description provided for @historyAllAssets.
  ///
  /// In en, this message translates to:
  /// **'All assets'**
  String get historyAllAssets;

  /// No description provided for @historyBuy.
  ///
  /// In en, this message translates to:
  /// **'Purchase'**
  String get historyBuy;

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet'**
  String get historyEmpty;

  /// No description provided for @historyFilterIn.
  ///
  /// In en, this message translates to:
  /// **'Incoming'**
  String get historyFilterIn;

  /// No description provided for @historyFilterOut.
  ///
  /// In en, this message translates to:
  /// **'Outgoing'**
  String get historyFilterOut;

  /// No description provided for @historyFilterRamp.
  ///
  /// In en, this message translates to:
  /// **'Buys & sells'**
  String get historyFilterRamp;

  /// No description provided for @historyFilterSwap.
  ///
  /// In en, this message translates to:
  /// **'Swaps'**
  String get historyFilterSwap;

  /// No description provided for @historyLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load history. Pull down to retry.'**
  String get historyLoadError;

  /// No description provided for @historyLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'History didn\'t load. Check your connection and try again.'**
  String get historyLoadFailed;

  /// No description provided for @historyLocalPending.
  ///
  /// In en, this message translates to:
  /// **'Sent from this phone, waiting for the network'**
  String get historyLocalPending;

  /// No description provided for @historyPartialError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load history for: {assets}'**
  String historyPartialError(Object assets);

  /// No description provided for @historyReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get historyReceived;

  /// No description provided for @historySelf.
  ///
  /// In en, this message translates to:
  /// **'To yourself'**
  String get historySelf;

  /// No description provided for @historySell.
  ///
  /// In en, this message translates to:
  /// **'Sale'**
  String get historySell;

  /// No description provided for @historySent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get historySent;

  /// No description provided for @historyShowHidden.
  ///
  /// In en, this message translates to:
  /// **'Show hidden'**
  String get historyShowHidden;

  /// No description provided for @historyStatusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get historyStatusConfirmed;

  /// No description provided for @historyStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get historyStatusFailed;

  /// No description provided for @historyStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get historyStatusPending;

  /// No description provided for @historySwap.
  ///
  /// In en, this message translates to:
  /// **'Swap'**
  String get historySwap;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTitle;

  /// No description provided for @historyToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get historyToday;

  /// No description provided for @historyYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get historyYesterday;

  /// No description provided for @home24h.
  ///
  /// In en, this message translates to:
  /// **'24h'**
  String get home24h;

  /// No description provided for @homeAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get homeAll;

  /// No description provided for @homeAssets.
  ///
  /// In en, this message translates to:
  /// **'Assets'**
  String get homeAssets;

  /// No description provided for @homeBalanceOf.
  ///
  /// In en, this message translates to:
  /// **'{symbol} balance'**
  String homeBalanceOf(Object symbol);

  /// No description provided for @homeBuy.
  ///
  /// In en, this message translates to:
  /// **'Buy'**
  String get homeBuy;

  /// No description provided for @homeChange24h.
  ///
  /// In en, this message translates to:
  /// **'{change} in 24h'**
  String homeChange24h(Object change);

  /// No description provided for @homeChartDemo.
  ///
  /// In en, this message translates to:
  /// **'Demo prices: CoinGecko is unavailable, the chart is simulated'**
  String get homeChartDemo;

  /// No description provided for @homeChartEmpty.
  ///
  /// In en, this message translates to:
  /// **'Buy assets to see the chart'**
  String get homeChartEmpty;

  /// No description provided for @homeChartError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the chart. Tap to retry.'**
  String get homeChartError;

  /// No description provided for @homeDemoWallet.
  ///
  /// In en, this message translates to:
  /// **'demo balance'**
  String get homeDemoWallet;

  /// No description provided for @homeEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Your wallet is empty. Get free test coins from the faucets below — they have no real value.'**
  String get homeEmptyText;

  /// No description provided for @homeEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Get test coins'**
  String get homeEmptyTitle;

  /// No description provided for @homeEstimate.
  ///
  /// In en, this message translates to:
  /// **'Estimated at mainnet prices'**
  String get homeEstimate;

  /// No description provided for @homeHideBalance.
  ///
  /// In en, this message translates to:
  /// **'Hide balance'**
  String get homeHideBalance;

  /// No description provided for @homeLastKnown.
  ///
  /// In en, this message translates to:
  /// **'Last known amount, not updated'**
  String get homeLastKnown;

  /// No description provided for @homeNoActivity.
  ///
  /// In en, this message translates to:
  /// **'No activity yet'**
  String get homeNoActivity;

  /// No description provided for @homeNoPrices.
  ///
  /// In en, this message translates to:
  /// **'Rates are unavailable, fiat values are hidden'**
  String get homeNoPrices;

  /// No description provided for @homeOffline.
  ///
  /// In en, this message translates to:
  /// **'No network connection, showing the latest data'**
  String get homeOffline;

  /// No description provided for @homeOfflineNoData.
  ///
  /// In en, this message translates to:
  /// **'No network connection. Pull down to retry.'**
  String get homeOfflineNoData;

  /// No description provided for @homeOfflineShort.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get homeOfflineShort;

  /// No description provided for @homePeriod1D.
  ///
  /// In en, this message translates to:
  /// **'in 24h'**
  String get homePeriod1D;

  /// No description provided for @homePeriod1M.
  ///
  /// In en, this message translates to:
  /// **'this month'**
  String get homePeriod1M;

  /// No description provided for @homePeriod1W.
  ///
  /// In en, this message translates to:
  /// **'this week'**
  String get homePeriod1W;

  /// No description provided for @homePeriod1Y.
  ///
  /// In en, this message translates to:
  /// **'this year'**
  String get homePeriod1Y;

  /// No description provided for @homePortfolio.
  ///
  /// In en, this message translates to:
  /// **'Portfolio value'**
  String get homePortfolio;

  /// No description provided for @homePriceAt.
  ///
  /// In en, this message translates to:
  /// **'rates as of {time}'**
  String homePriceAt(Object time);

  /// No description provided for @homePriceOf.
  ///
  /// In en, this message translates to:
  /// **'{symbol} price'**
  String homePriceOf(Object symbol);

  /// No description provided for @homeRange1D.
  ///
  /// In en, this message translates to:
  /// **'24h'**
  String get homeRange1D;

  /// No description provided for @homeRange1M.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get homeRange1M;

  /// No description provided for @homeRange1W.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get homeRange1W;

  /// No description provided for @homeRange1Y.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get homeRange1Y;

  /// No description provided for @homeReceive.
  ///
  /// In en, this message translates to:
  /// **'Receive'**
  String get homeReceive;

  /// No description provided for @homeRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent activity'**
  String get homeRecent;

  /// No description provided for @homeSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get homeSeeAll;

  /// No description provided for @homeSell.
  ///
  /// In en, this message translates to:
  /// **'Sell'**
  String get homeSell;

  /// No description provided for @homeSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get homeSend;

  /// No description provided for @homeShowBalance.
  ///
  /// In en, this message translates to:
  /// **'Show balance'**
  String get homeShowBalance;

  /// No description provided for @homeSwap.
  ///
  /// In en, this message translates to:
  /// **'Swap'**
  String get homeSwap;

  /// No description provided for @homeTestnetWallet.
  ///
  /// In en, this message translates to:
  /// **'testnets'**
  String get homeTestnetWallet;

  /// No description provided for @homeToggleHidden.
  ///
  /// In en, this message translates to:
  /// **'Hide or show amounts'**
  String get homeToggleHidden;

  /// No description provided for @homeTotalBalance.
  ///
  /// In en, this message translates to:
  /// **'Total balance'**
  String get homeTotalBalance;

  /// No description provided for @homeWalletName.
  ///
  /// In en, this message translates to:
  /// **'Main'**
  String get homeWalletName;

  /// No description provided for @importErrorChecksum.
  ///
  /// In en, this message translates to:
  /// **'The phrase failed the check. Check the word order.'**
  String get importErrorChecksum;

  /// No description provided for @importErrorCount.
  ///
  /// In en, this message translates to:
  /// **'12 or 24 words needed, now: {n}'**
  String importErrorCount(Object n);

  /// No description provided for @importErrorWord.
  ///
  /// In en, this message translates to:
  /// **'Word #{n} is not in the word list'**
  String importErrorWord(Object n);

  /// No description provided for @importModeCells.
  ///
  /// In en, this message translates to:
  /// **'Word by word'**
  String get importModeCells;

  /// No description provided for @importModeText.
  ///
  /// In en, this message translates to:
  /// **'As text'**
  String get importModeText;

  /// No description provided for @importPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'word1 word2 word3 …'**
  String get importPlaceholder;

  /// No description provided for @importSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your 12 or 24 word secret phrase.'**
  String get importSubtitle;

  /// No description provided for @importTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore wallet'**
  String get importTitle;

  /// No description provided for @importWordN.
  ///
  /// In en, this message translates to:
  /// **'Word {n}'**
  String importWordN(Object n);

  /// No description provided for @importWords12.
  ///
  /// In en, this message translates to:
  /// **'12 words'**
  String get importWords12;

  /// No description provided for @importWords24.
  ///
  /// In en, this message translates to:
  /// **'24 words'**
  String get importWords24;

  /// No description provided for @integrationsNameBankPayments.
  ///
  /// In en, this message translates to:
  /// **'Bank payments'**
  String get integrationsNameBankPayments;

  /// No description provided for @integrationsNameFxRates.
  ///
  /// In en, this message translates to:
  /// **'Exchange rates'**
  String get integrationsNameFxRates;

  /// No description provided for @integrationsNameMerchantQr.
  ///
  /// In en, this message translates to:
  /// **'Merchant QR payments'**
  String get integrationsNameMerchantQr;

  /// No description provided for @integrationsNameOffRamp.
  ///
  /// In en, this message translates to:
  /// **'Selling crypto to a card or account'**
  String get integrationsNameOffRamp;

  /// No description provided for @integrationsNameOnRamp.
  ///
  /// In en, this message translates to:
  /// **'Buying crypto with fiat'**
  String get integrationsNameOnRamp;

  /// No description provided for @integrationsNamePush.
  ///
  /// In en, this message translates to:
  /// **'Push notifications'**
  String get integrationsNamePush;

  /// No description provided for @integrationsNameSwap.
  ///
  /// In en, this message translates to:
  /// **'Crypto swap'**
  String get integrationsNameSwap;

  /// No description provided for @integrationsNameWalletPay.
  ///
  /// In en, this message translates to:
  /// **'Apple Pay and Google Pay via a payment provider'**
  String get integrationsNameWalletPay;

  /// No description provided for @integrationsNeedsPartner.
  ///
  /// In en, this message translates to:
  /// **'This feature needs a licensed partner. Until one is connected the operation is unavailable and no money is charged.'**
  String get integrationsNeedsPartner;

  /// No description provided for @integrationsNeedsSetup.
  ///
  /// In en, this message translates to:
  /// **'This feature is not set up yet. You can try it in DEMO mode.'**
  String get integrationsNeedsSetup;

  /// No description provided for @integrationsNotConfiguredTitle.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get integrationsNotConfiguredTitle;

  /// No description provided for @integrationsOpenModes.
  ///
  /// In en, this message translates to:
  /// **'App mode'**
  String get integrationsOpenModes;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System language'**
  String get languageSystem;

  /// No description provided for @legalPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get legalPrivacyTitle;

  /// No description provided for @legalStub.
  ///
  /// In en, this message translates to:
  /// **'This is a demo. Legal documents will be added in the production app.'**
  String get legalStub;

  /// No description provided for @legalTermsTitle.
  ///
  /// In en, this message translates to:
  /// **'Terms of Use'**
  String get legalTermsTitle;

  /// No description provided for @lockWalletNow.
  ///
  /// In en, this message translates to:
  /// **'Lock wallet now'**
  String get lockWalletNow;

  /// No description provided for @modeBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get modeBlocked;

  /// No description provided for @modeBlockerBackend.
  ///
  /// In en, this message translates to:
  /// **'Backend API (MONVEX_API_URL)'**
  String get modeBlockerBackend;

  /// No description provided for @modeBlockerBundleId.
  ///
  /// In en, this message translates to:
  /// **'The company\'s official Bundle ID / package'**
  String get modeBlockerBundleId;

  /// No description provided for @modeBlockerKeyProtection.
  ///
  /// In en, this message translates to:
  /// **'Phrase encrypted with a key bound to device biometrics'**
  String get modeBlockerKeyProtection;

  /// No description provided for @modeBlockerLegal.
  ///
  /// In en, this message translates to:
  /// **'Legal opinion and licences'**
  String get modeBlockerLegal;

  /// No description provided for @modeBlockerLicensedPartners.
  ///
  /// In en, this message translates to:
  /// **'Contracts with licensed partners for fiat operations'**
  String get modeBlockerLicensedPartners;

  /// No description provided for @modeBlockerMainnetConfig.
  ///
  /// In en, this message translates to:
  /// **'Main network configuration and reliable RPC providers'**
  String get modeBlockerMainnetConfig;

  /// No description provided for @modeBlockerSecurityAudit.
  ///
  /// In en, this message translates to:
  /// **'External security audit'**
  String get modeBlockerSecurityAudit;

  /// No description provided for @modeBlockersTitle.
  ///
  /// In en, this message translates to:
  /// **'What PRODUCTION needs'**
  String get modeBlockersTitle;

  /// No description provided for @modeConfirmText.
  ///
  /// In en, this message translates to:
  /// **'The screen will reload. Your wallet and phrase stay.'**
  String get modeConfirmText;

  /// No description provided for @modeConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Switch to {mode}?'**
  String modeConfirmTitle(Object mode);

  /// No description provided for @modeCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get modeCurrent;

  /// No description provided for @modeDescDEMO.
  ///
  /// In en, this message translates to:
  /// **'Demo balance on this device. Buy, sell and swap are simulated; no blockchain is used.'**
  String get modeDescDEMO;

  /// No description provided for @modeDescPRODUCTION.
  ///
  /// In en, this message translates to:
  /// **'Main networks and real money. Blocked until the conditions below are met.'**
  String get modeDescPRODUCTION;

  /// No description provided for @modeDescTESTNET.
  ///
  /// In en, this message translates to:
  /// **'Real transactions on the Sepolia, Nile and Testnet4 test networks. Coins have no value. Buy and swap are not connected.'**
  String get modeDescTESTNET;

  /// No description provided for @modeNameDEMO.
  ///
  /// In en, this message translates to:
  /// **'DEMO'**
  String get modeNameDEMO;

  /// No description provided for @modeNamePRODUCTION.
  ///
  /// In en, this message translates to:
  /// **'PRODUCTION'**
  String get modeNamePRODUCTION;

  /// No description provided for @modeNameTESTNET.
  ///
  /// In en, this message translates to:
  /// **'TESTNET'**
  String get modeNameTESTNET;

  /// No description provided for @modeProductionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'PRODUCTION is disabled in this build.'**
  String get modeProductionUnavailable;

  /// No description provided for @modeSimulatorNote.
  ///
  /// In en, this message translates to:
  /// **'On the demo page each phone has its own storage. The mode is chosen here, not by the page address.'**
  String get modeSimulatorNote;

  /// No description provided for @modeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The mode decides what money the app works with. Your phrase and addresses are the same in every mode.'**
  String get modeSubtitle;

  /// No description provided for @modeSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get modeSwitch;

  /// No description provided for @modeSwitched.
  ///
  /// In en, this message translates to:
  /// **'Mode: {mode}'**
  String modeSwitched(Object mode);

  /// No description provided for @modeTitle.
  ///
  /// In en, this message translates to:
  /// **'App mode'**
  String get modeTitle;

  /// No description provided for @notificationsAccount.
  ///
  /// In en, this message translates to:
  /// **'MONVEX account'**
  String get notificationsAccount;

  /// No description provided for @notificationsBuy.
  ///
  /// In en, this message translates to:
  /// **'Bought {amount}'**
  String notificationsBuy(Object amount);

  /// No description provided for @notificationsClear.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get notificationsClear;

  /// No description provided for @notificationsDevice.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get notificationsDevice;

  /// No description provided for @notificationsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Incoming payments, transfers and swaps will appear here'**
  String get notificationsEmpty;

  /// No description provided for @notificationsFailed.
  ///
  /// In en, this message translates to:
  /// **'Transfer of {amount} failed'**
  String notificationsFailed(Object amount);

  /// No description provided for @notificationsIn.
  ///
  /// In en, this message translates to:
  /// **'Received {amount}'**
  String notificationsIn(Object amount);

  /// No description provided for @notificationsMarkAll.
  ///
  /// In en, this message translates to:
  /// **'Mark all as read'**
  String get notificationsMarkAll;

  /// No description provided for @notificationsOut.
  ///
  /// In en, this message translates to:
  /// **'Sent {amount}'**
  String notificationsOut(Object amount);

  /// No description provided for @notificationsReceived.
  ///
  /// In en, this message translates to:
  /// **'Received {amount} {symbol}'**
  String notificationsReceived(Object amount, Object symbol);

  /// No description provided for @notificationsSell.
  ///
  /// In en, this message translates to:
  /// **'Sold {amount}'**
  String notificationsSell(Object amount);

  /// No description provided for @notificationsSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in to a MONVEX account to also get notifications from the server.'**
  String get notificationsSignIn;

  /// No description provided for @notificationsSwap.
  ///
  /// In en, this message translates to:
  /// **'Swapped {from} → {to}'**
  String notificationsSwap(Object from, Object to);

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @onboardingNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// No description provided for @onboardingSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onboardingSkip;

  /// No description provided for @onboardingText1.
  ///
  /// In en, this message translates to:
  /// **'The recovery phrase is created and encrypted on the device. MONVEX servers never see it.'**
  String get onboardingText1;

  /// No description provided for @onboardingText2.
  ///
  /// In en, this message translates to:
  /// **'Ethereum, TRON and Bitcoin test networks, with address checks before every transfer.'**
  String get onboardingText2;

  /// No description provided for @onboardingText3.
  ///
  /// In en, this message translates to:
  /// **'Start on test networks, where coins have no value, or switch to the demo balance in Settings.'**
  String get onboardingText3;

  /// No description provided for @onboardingTitle1.
  ///
  /// In en, this message translates to:
  /// **'Your keys stay on this phone'**
  String get onboardingTitle1;

  /// No description provided for @onboardingTitle2.
  ///
  /// In en, this message translates to:
  /// **'Send, receive, pay by QR'**
  String get onboardingTitle2;

  /// No description provided for @onboardingTitle3.
  ///
  /// In en, this message translates to:
  /// **'Try it without risk'**
  String get onboardingTitle3;

  /// No description provided for @payAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount, {symbol}'**
  String payAmountLabel(Object symbol);

  /// No description provided for @payChangeAmount.
  ///
  /// In en, this message translates to:
  /// **'Change amount'**
  String get payChangeAmount;

  /// No description provided for @payClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get payClear;

  /// No description provided for @payCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get payCopyLink;

  /// No description provided for @payCreateRequest.
  ///
  /// In en, this message translates to:
  /// **'Create QR code'**
  String get payCreateRequest;

  /// No description provided for @payFromQr.
  ///
  /// In en, this message translates to:
  /// **'Details come from a payment request. Check the address and amount before sending.'**
  String get payFromQr;

  /// No description provided for @payInvalid.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t recognize an address or payment link'**
  String get payInvalid;

  /// No description provided for @payLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Payment link copied'**
  String get payLinkCopied;

  /// No description provided for @payManualLabel.
  ///
  /// In en, this message translates to:
  /// **'Payment link or address'**
  String get payManualLabel;

  /// No description provided for @payRequestAmount.
  ///
  /// In en, this message translates to:
  /// **'Request amount'**
  String get payRequestAmount;

  /// No description provided for @payRequestExpired.
  ///
  /// In en, this message translates to:
  /// **'This payment request is no longer open.'**
  String get payRequestExpired;

  /// No description provided for @payRequestFrom.
  ///
  /// In en, this message translates to:
  /// **'Payment request: {name}'**
  String payRequestFrom(Object name);

  /// No description provided for @payRequestLabel.
  ///
  /// In en, this message translates to:
  /// **'Payment request'**
  String get payRequestLabel;

  /// No description provided for @payRequestModeMismatch.
  ///
  /// In en, this message translates to:
  /// **'This payment request was created in {mode} mode. Switch to that mode to pay it.'**
  String payRequestModeMismatch(Object mode);

  /// No description provided for @payScanHint.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at a QR code with an address or payment request'**
  String get payScanHint;

  /// No description provided for @payScanTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan to pay'**
  String get payScanTitle;

  /// No description provided for @payWebHint.
  ///
  /// In en, this message translates to:
  /// **'On a laptop it is easier to paste the link: on the other phone open Receive → Request amount → Copy link.'**
  String get payWebHint;

  /// No description provided for @payWrongNetwork.
  ///
  /// In en, this message translates to:
  /// **'This address or link is for another network (for example a main network). Only Sepolia, Nile and Testnet4 are supported.'**
  String get payWrongNetwork;

  /// No description provided for @pickerChooseNetwork.
  ///
  /// In en, this message translates to:
  /// **'Choose a network'**
  String get pickerChooseNetwork;

  /// No description provided for @pickerNetworks.
  ///
  /// In en, this message translates to:
  /// **'{count} networks'**
  String pickerNetworks(Object count);

  /// No description provided for @pinConfirmSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the same PIN again'**
  String get pinConfirmSubtitle;

  /// No description provided for @pinConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Repeat the PIN'**
  String get pinConfirmTitle;

  /// No description provided for @pinCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the wallet. Please start again.'**
  String get pinCreateFailed;

  /// No description provided for @pinCreating.
  ///
  /// In en, this message translates to:
  /// **'Creating your wallet…'**
  String get pinCreating;

  /// No description provided for @pinDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get pinDelete;

  /// No description provided for @pinEnterTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN'**
  String get pinEnterTitle;

  /// No description provided for @pinLocked.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in {time}'**
  String pinLocked(Object time);

  /// No description provided for @pinMismatch.
  ///
  /// In en, this message translates to:
  /// **'The PINs don\'t match. Try again.'**
  String get pinMismatch;

  /// No description provided for @pinSetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'6 digits to unlock and confirm'**
  String get pinSetSubtitle;

  /// No description provided for @pinSetTitle.
  ///
  /// In en, this message translates to:
  /// **'Create a PIN'**
  String get pinSetTitle;

  /// No description provided for @pinUseBiometrics.
  ///
  /// In en, this message translates to:
  /// **'Use biometrics'**
  String get pinUseBiometrics;

  /// No description provided for @pinWeak.
  ///
  /// In en, this message translates to:
  /// **'This PIN is too simple. Avoid repeated or sequential digits.'**
  String get pinWeak;

  /// No description provided for @pinWrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN. Attempts before lock: {n}'**
  String pinWrong(Object n);

  /// No description provided for @portfolioChange.
  ///
  /// In en, this message translates to:
  /// **'24h change'**
  String get portfolioChange;

  /// No description provided for @portfolioEmpty.
  ///
  /// In en, this message translates to:
  /// **'No assets yet'**
  String get portfolioEmpty;

  /// No description provided for @pricesDemoNote.
  ///
  /// In en, this message translates to:
  /// **'Demo prices, not market data'**
  String get pricesDemoNote;

  /// No description provided for @receiveCopied.
  ///
  /// In en, this message translates to:
  /// **'Address copied'**
  String get receiveCopied;

  /// No description provided for @receiveNetworkOnly.
  ///
  /// In en, this message translates to:
  /// **'Network: {network}'**
  String receiveNetworkOnly(Object network);

  /// No description provided for @receivePickTitle.
  ///
  /// In en, this message translates to:
  /// **'What to receive?'**
  String get receivePickTitle;

  /// No description provided for @receiveQrLabel.
  ///
  /// In en, this message translates to:
  /// **'Address QR code'**
  String get receiveQrLabel;

  /// No description provided for @receiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Receive {symbol}'**
  String receiveTitle(Object symbol);

  /// No description provided for @receiveUsdtWarning.
  ///
  /// In en, this message translates to:
  /// **'This is a TRON network address. Don\'t send USDT from Ethereum here.'**
  String get receiveUsdtWarning;

  /// No description provided for @receiveWarning.
  ///
  /// In en, this message translates to:
  /// **'Send only {asset} on {network} to this address. Coins from another network may be lost.'**
  String receiveWarning(Object asset, Object network);

  /// No description provided for @receiveYourAddress.
  ///
  /// In en, this message translates to:
  /// **'Your address'**
  String get receiveYourAddress;

  /// No description provided for @resetConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete wallet'**
  String get resetConfirm;

  /// No description provided for @resetForgotText.
  ///
  /// In en, this message translates to:
  /// **'A PIN can\'t be recovered. Delete the wallet from this phone and restore it with your secret phrase — your funds stay where they are.'**
  String get resetForgotText;

  /// No description provided for @resetForgotTitle.
  ///
  /// In en, this message translates to:
  /// **'Forgot your PIN?'**
  String get resetForgotTitle;

  /// No description provided for @resetPinReason.
  ///
  /// In en, this message translates to:
  /// **'Confirm wallet deletion'**
  String get resetPinReason;

  /// No description provided for @resetText.
  ///
  /// In en, this message translates to:
  /// **'The wallet will be removed from this phone. You can only restore it with your secret phrase.'**
  String get resetText;

  /// No description provided for @resetTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete wallet'**
  String get resetTitle;

  /// No description provided for @resetTypeWord.
  ///
  /// In en, this message translates to:
  /// **'Type {word} to confirm'**
  String resetTypeWord(Object word);

  /// No description provided for @resetWarning.
  ///
  /// In en, this message translates to:
  /// **'Without the secret phrase, access to your funds will be lost forever.'**
  String get resetWarning;

  /// No description provided for @resultDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get resultDone;

  /// No description provided for @resultError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get resultError;

  /// No description provided for @resultErrorsKey.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t access the wallet key.'**
  String get resultErrorsKey;

  /// No description provided for @resultErrorsNetwork.
  ///
  /// In en, this message translates to:
  /// **'No network connection. The transaction wasn\'t sent.'**
  String get resultErrorsNetwork;

  /// No description provided for @resultErrorsRejected.
  ///
  /// In en, this message translates to:
  /// **'The network rejected the transaction.'**
  String get resultErrorsRejected;

  /// No description provided for @resultErrorsRejectedWith.
  ///
  /// In en, this message translates to:
  /// **'The network rejected the transaction: {message}'**
  String resultErrorsRejectedWith(Object message);

  /// No description provided for @resultErrorsTampered.
  ///
  /// In en, this message translates to:
  /// **'The node returned a transaction that doesn\'t match yours. Signing was cancelled.'**
  String get resultErrorsTampered;

  /// No description provided for @resultOpenExplorer.
  ///
  /// In en, this message translates to:
  /// **'Open in explorer'**
  String get resultOpenExplorer;

  /// No description provided for @resultPendingNote.
  ///
  /// In en, this message translates to:
  /// **'The transaction will show in history as “Pending”.'**
  String get resultPendingNote;

  /// No description provided for @resultRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get resultRetry;

  /// No description provided for @resultSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get resultSending;

  /// No description provided for @resultSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get resultSent;

  /// No description provided for @resultUnknown.
  ///
  /// In en, this message translates to:
  /// **'No answer from the network'**
  String get resultUnknown;

  /// No description provided for @resultUnknownHistory.
  ///
  /// In en, this message translates to:
  /// **'Open history'**
  String get resultUnknownHistory;

  /// No description provided for @resultUnknownText.
  ///
  /// In en, this message translates to:
  /// **'The transfer was signed and handed over, but the network did not reply. It may still go through. Do not send it again yet: MONVEX keeps checking and shows the result in History.'**
  String get resultUnknownText;

  /// No description provided for @scanAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow camera'**
  String get scanAllow;

  /// No description provided for @scanHint.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at the address QR code'**
  String get scanHint;

  /// No description provided for @scanPermission.
  ///
  /// In en, this message translates to:
  /// **'Camera access is needed to scan an address.'**
  String get scanPermission;

  /// No description provided for @scanTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan QR'**
  String get scanTitle;

  /// No description provided for @scanUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This QR code uses a format MONVEX does not support, such as a token contract call.'**
  String get scanUnsupported;

  /// No description provided for @securityActiveNow.
  ///
  /// In en, this message translates to:
  /// **'active now'**
  String get securityActiveNow;

  /// No description provided for @securityActivity.
  ///
  /// In en, this message translates to:
  /// **'Security events on this device'**
  String get securityActivity;

  /// No description provided for @securityBiometricNote.
  ///
  /// In en, this message translates to:
  /// **'The operating system releases the wallet key only after your fingerprint or face matches. Adding a new fingerprint or face turns this off until you enter the PIN again.'**
  String get securityBiometricNote;

  /// No description provided for @securityBrowser.
  ///
  /// In en, this message translates to:
  /// **'Browser'**
  String get securityBrowser;

  /// No description provided for @securityCheckAutoLock.
  ///
  /// In en, this message translates to:
  /// **'Auto-lock within 1 minute'**
  String get securityCheckAutoLock;

  /// No description provided for @securityCheckBio.
  ///
  /// In en, this message translates to:
  /// **'Biometric login'**
  String get securityCheckBio;

  /// No description provided for @securityCheckBioNA.
  ///
  /// In en, this message translates to:
  /// **'Biometrics unavailable on this device'**
  String get securityCheckBioNA;

  /// No description provided for @securityCheckHide.
  ///
  /// In en, this message translates to:
  /// **'Balance hidden on launch'**
  String get securityCheckHide;

  /// No description provided for @securityCheckPin.
  ///
  /// In en, this message translates to:
  /// **'PIN code is set'**
  String get securityCheckPin;

  /// No description provided for @securityDemoPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone {id}'**
  String securityDemoPhone(Object id);

  /// No description provided for @securityDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get securityDevices;

  /// No description provided for @securityEventBioOff.
  ///
  /// In en, this message translates to:
  /// **'Biometrics turned off'**
  String get securityEventBioOff;

  /// No description provided for @securityEventBioOn.
  ///
  /// In en, this message translates to:
  /// **'Biometrics turned on'**
  String get securityEventBioOn;

  /// No description provided for @securityEventCreated.
  ///
  /// In en, this message translates to:
  /// **'Wallet created'**
  String get securityEventCreated;

  /// No description provided for @securityEventPinChanged.
  ///
  /// In en, this message translates to:
  /// **'PIN changed'**
  String get securityEventPinChanged;

  /// No description provided for @securityEventPinFailed.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN'**
  String get securityEventPinFailed;

  /// No description provided for @securityEventSeedViewed.
  ///
  /// In en, this message translates to:
  /// **'Recovery phrase viewed'**
  String get securityEventSeedViewed;

  /// No description provided for @securityEventUnlockBio.
  ///
  /// In en, this message translates to:
  /// **'Unlocked with biometrics'**
  String get securityEventUnlockBio;

  /// No description provided for @securityEventUnlockPin.
  ///
  /// In en, this message translates to:
  /// **'Unlocked with PIN'**
  String get securityEventUnlockPin;

  /// No description provided for @securityHideOnStart.
  ///
  /// In en, this message translates to:
  /// **'Hide balance on launch'**
  String get securityHideOnStart;

  /// No description provided for @securityLevel.
  ///
  /// In en, this message translates to:
  /// **'Protection level'**
  String get securityLevel;

  /// No description provided for @securityLevelHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get securityLevelHigh;

  /// No description provided for @securityLevelLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get securityLevelLow;

  /// No description provided for @securityLevelMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get securityLevelMedium;

  /// No description provided for @securityLogin.
  ///
  /// In en, this message translates to:
  /// **'Sign-in'**
  String get securityLogin;

  /// No description provided for @securityNoActivity.
  ///
  /// In en, this message translates to:
  /// **'No events yet'**
  String get securityNoActivity;

  /// No description provided for @securityPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get securityPrivacy;

  /// No description provided for @securityRecovery.
  ///
  /// In en, this message translates to:
  /// **'Recovery'**
  String get securityRecovery;

  /// No description provided for @securityRowHint.
  ///
  /// In en, this message translates to:
  /// **'PIN, biometrics, devices'**
  String get securityRowHint;

  /// No description provided for @securityScreenshotText.
  ///
  /// In en, this message translates to:
  /// **'Delete the screenshot. Anyone who sees it can take your funds. Keep the phrase on paper only.'**
  String get securityScreenshotText;

  /// No description provided for @securityScreenshotTitle.
  ///
  /// In en, this message translates to:
  /// **'Screenshot of your secret phrase'**
  String get securityScreenshotTitle;

  /// No description provided for @securityScreenshots.
  ///
  /// In en, this message translates to:
  /// **'Screenshot protection'**
  String get securityScreenshots;

  /// No description provided for @securityScreenshotsValue.
  ///
  /// In en, this message translates to:
  /// **'Phrase screens'**
  String get securityScreenshotsValue;

  /// No description provided for @securityThisDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get securityThisDevice;

  /// No description provided for @securityTitle.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get securityTitle;

  /// No description provided for @seedDone.
  ///
  /// In en, this message translates to:
  /// **'I\'ve written it down'**
  String get seedDone;

  /// No description provided for @seedInstructions.
  ///
  /// In en, this message translates to:
  /// **'Write the words down on paper, in order. Don\'t take photos or keep them in notes.'**
  String get seedInstructions;

  /// No description provided for @seedNoPhoto.
  ///
  /// In en, this message translates to:
  /// **'Never show the phrase to anyone. Screenshots are blocked on this screen.'**
  String get seedNoPhoto;

  /// No description provided for @seedRegenerated.
  ///
  /// In en, this message translates to:
  /// **'This is a new phrase. The previous one is no longer valid — write this one down.'**
  String get seedRegenerated;

  /// No description provided for @seedReveal.
  ///
  /// In en, this message translates to:
  /// **'Reveal'**
  String get seedReveal;

  /// No description provided for @seedTitle.
  ///
  /// In en, this message translates to:
  /// **'Secret phrase'**
  String get seedTitle;

  /// No description provided for @sellAuthReason.
  ///
  /// In en, this message translates to:
  /// **'Confirm the demo sale'**
  String get sellAuthReason;

  /// No description provided for @sellCard.
  ///
  /// In en, this message translates to:
  /// **'Card number for payout'**
  String get sellCard;

  /// No description provided for @sellCardHint.
  ///
  /// In en, this message translates to:
  /// **'The number is checked on the device and never stored'**
  String get sellCardHint;

  /// No description provided for @sellCardInvalid.
  ///
  /// In en, this message translates to:
  /// **'Check the card number'**
  String get sellCardInvalid;

  /// No description provided for @sellEnterAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount to see the quote'**
  String get sellEnterAmount;

  /// No description provided for @sellReceiveIn.
  ///
  /// In en, this message translates to:
  /// **'Receive in'**
  String get sellReceiveIn;

  /// No description provided for @sellSell.
  ///
  /// In en, this message translates to:
  /// **'Sell'**
  String get sellSell;

  /// No description provided for @sellSuccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Sale order created'**
  String get sellSuccessTitle;

  /// No description provided for @sellTitle.
  ///
  /// In en, this message translates to:
  /// **'Sell'**
  String get sellTitle;

  /// No description provided for @sellYouGet.
  ///
  /// In en, this message translates to:
  /// **'You get ≈ {amount}'**
  String sellYouGet(Object amount);

  /// No description provided for @sellYouSell.
  ///
  /// In en, this message translates to:
  /// **'You sell'**
  String get sellYouSell;

  /// No description provided for @sendAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get sendAmount;

  /// No description provided for @sendAuthReason.
  ///
  /// In en, this message translates to:
  /// **'Confirm sending {amount}'**
  String sendAuthReason(Object amount);

  /// No description provided for @sendAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get sendAvailable;

  /// No description provided for @sendBtcReceiveOnly.
  ///
  /// In en, this message translates to:
  /// **'Sending BTC is not available yet. You can receive Testnet4 BTC.'**
  String get sendBtcReceiveOnly;

  /// No description provided for @sendContactMatch.
  ///
  /// In en, this message translates to:
  /// **'Contact: {name}'**
  String sendContactMatch(Object name);

  /// No description provided for @sendErrorsAddressChecksum.
  ///
  /// In en, this message translates to:
  /// **'The address has a typo: the checksum doesn\'t match'**
  String get sendErrorsAddressChecksum;

  /// No description provided for @sendErrorsAddressFormat.
  ///
  /// In en, this message translates to:
  /// **'This doesn\'t look like an address on this network'**
  String get sendErrorsAddressFormat;

  /// No description provided for @sendErrorsAddressNetwork.
  ///
  /// In en, this message translates to:
  /// **'This is an address from another network. A {network} address is needed'**
  String sendErrorsAddressNetwork(Object network);

  /// No description provided for @sendErrorsAmountFormat.
  ///
  /// In en, this message translates to:
  /// **'Invalid amount'**
  String get sendErrorsAmountFormat;

  /// No description provided for @sendErrorsAmountZero.
  ///
  /// In en, this message translates to:
  /// **'The amount must be greater than zero'**
  String get sendErrorsAmountZero;

  /// No description provided for @sendErrorsInsufficientFunds.
  ///
  /// In en, this message translates to:
  /// **'Insufficient funds'**
  String get sendErrorsInsufficientFunds;

  /// No description provided for @sendErrorsInsufficientWithFee.
  ///
  /// In en, this message translates to:
  /// **'Not enough funds to cover the network fee'**
  String get sendErrorsInsufficientWithFee;

  /// No description provided for @sendErrorsNeedFeeCoin.
  ///
  /// In en, this message translates to:
  /// **'~{amount} more {symbol} needed for the network fee'**
  String sendErrorsNeedFeeCoin(Object amount, Object symbol);

  /// No description provided for @sendFeeEstimate.
  ///
  /// In en, this message translates to:
  /// **'Network fee'**
  String get sendFeeEstimate;

  /// No description provided for @sendFeeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t estimate the fee'**
  String get sendFeeUnavailable;

  /// No description provided for @sendMax.
  ///
  /// In en, this message translates to:
  /// **'Max'**
  String get sendMax;

  /// No description provided for @sendNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network: {network}'**
  String sendNetwork(Object network);

  /// No description provided for @sendNetworkSelect.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get sendNetworkSelect;

  /// No description provided for @sendNotInMode.
  ///
  /// In en, this message translates to:
  /// **'This asset can\'t be sent in the current mode.'**
  String get sendNotInMode;

  /// No description provided for @sendPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get sendPaste;

  /// No description provided for @sendPickTitle.
  ///
  /// In en, this message translates to:
  /// **'What to send?'**
  String get sendPickTitle;

  /// No description provided for @sendRecipient.
  ///
  /// In en, this message translates to:
  /// **'Recipient address'**
  String get sendRecipient;

  /// No description provided for @sendScan.
  ///
  /// In en, this message translates to:
  /// **'Scan QR'**
  String get sendScan;

  /// No description provided for @sendTitle.
  ///
  /// In en, this message translates to:
  /// **'Send {symbol}'**
  String sendTitle(Object symbol);

  /// No description provided for @sendToggleCurrency.
  ///
  /// In en, this message translates to:
  /// **'Enter in fiat or in coin'**
  String get sendToggleCurrency;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @settingsAccountHint.
  ///
  /// In en, this message translates to:
  /// **'Notifications and transfer tracking'**
  String get settingsAccountHint;

  /// No description provided for @settingsAutoLock.
  ///
  /// In en, this message translates to:
  /// **'Auto-lock'**
  String get settingsAutoLock;

  /// No description provided for @settingsBiometrics.
  ///
  /// In en, this message translates to:
  /// **'Biometrics'**
  String get settingsBiometrics;

  /// No description provided for @settingsBiometricsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get settingsBiometricsUnavailable;

  /// No description provided for @settingsChangePin.
  ///
  /// In en, this message translates to:
  /// **'Change PIN'**
  String get settingsChangePin;

  /// No description provided for @settingsCurrency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get settingsCurrency;

  /// No description provided for @settingsDeleteWallet.
  ///
  /// In en, this message translates to:
  /// **'Delete wallet'**
  String get settingsDeleteWallet;

  /// No description provided for @settingsGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get settingsGeneral;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLegacyNote.
  ///
  /// In en, this message translates to:
  /// **'Wallets from the previous MONVEX app are restored with the recovery phrase; addresses stay the same.'**
  String get settingsLegacyNote;

  /// No description provided for @settingsLockMin.
  ///
  /// In en, this message translates to:
  /// **'{n} min'**
  String settingsLockMin(Object n);

  /// No description provided for @settingsLockNow.
  ///
  /// In en, this message translates to:
  /// **'Immediately'**
  String get settingsLockNow;

  /// No description provided for @settingsMode.
  ///
  /// In en, this message translates to:
  /// **'App mode'**
  String get settingsMode;

  /// No description provided for @settingsNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get settingsNetwork;

  /// No description provided for @settingsNetworkDemo.
  ///
  /// In en, this message translates to:
  /// **'Demo ledger'**
  String get settingsNetworkDemo;

  /// No description provided for @settingsNetworkTest.
  ///
  /// In en, this message translates to:
  /// **'Testnet'**
  String get settingsNetworkTest;

  /// No description provided for @settingsNotifications.
  ///
  /// In en, this message translates to:
  /// **'Transfer notifications'**
  String get settingsNotifications;

  /// No description provided for @settingsPayments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get settingsPayments;

  /// No description provided for @settingsProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile and account'**
  String get settingsProfile;

  /// No description provided for @settingsRestartOk.
  ///
  /// In en, this message translates to:
  /// **'Restart'**
  String get settingsRestartOk;

  /// No description provided for @settingsRestartText.
  ///
  /// In en, this message translates to:
  /// **'The app needs to restart to change the text direction.'**
  String get settingsRestartText;

  /// No description provided for @settingsRestartTitle.
  ///
  /// In en, this message translates to:
  /// **'The app will restart'**
  String get settingsRestartTitle;

  /// No description provided for @settingsSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get settingsSecurity;

  /// No description provided for @settingsShowSeed.
  ///
  /// In en, this message translates to:
  /// **'Show secret phrase'**
  String get settingsShowSeed;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// No description provided for @settingsThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsThemeSystem;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @showSeedAck.
  ///
  /// In en, this message translates to:
  /// **'I understand the risk'**
  String get showSeedAck;

  /// No description provided for @showSeedAuthReason.
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN to view the phrase'**
  String get showSeedAuthReason;

  /// No description provided for @showSeedShow.
  ///
  /// In en, this message translates to:
  /// **'Show phrase'**
  String get showSeedShow;

  /// No description provided for @showSeedTitle.
  ///
  /// In en, this message translates to:
  /// **'Secret phrase'**
  String get showSeedTitle;

  /// No description provided for @showSeedWarningText.
  ///
  /// In en, this message translates to:
  /// **'Anyone who sees the phrase gets full access to your funds. Support will never ask for it.'**
  String get showSeedWarningText;

  /// No description provided for @showSeedWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Make sure nobody is watching'**
  String get showSeedWarningTitle;

  /// No description provided for @swapAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get swapAmount;

  /// No description provided for @swapAuthReason.
  ///
  /// In en, this message translates to:
  /// **'Confirm the swap'**
  String get swapAuthReason;

  /// No description provided for @swapFee.
  ///
  /// In en, this message translates to:
  /// **'Swap fee {pct}%'**
  String swapFee(Object pct);

  /// No description provided for @swapFlip.
  ///
  /// In en, this message translates to:
  /// **'Swap direction'**
  String get swapFlip;

  /// No description provided for @swapFrom.
  ///
  /// In en, this message translates to:
  /// **'You give'**
  String get swapFrom;

  /// No description provided for @swapRate.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get swapRate;

  /// No description provided for @swapSubmit.
  ///
  /// In en, this message translates to:
  /// **'Swap'**
  String get swapSubmit;

  /// No description provided for @swapSuccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Swap complete'**
  String get swapSuccessTitle;

  /// No description provided for @swapTitle.
  ///
  /// In en, this message translates to:
  /// **'Swap'**
  String get swapTitle;

  /// No description provided for @swapTo.
  ///
  /// In en, this message translates to:
  /// **'You get'**
  String get swapTo;

  /// No description provided for @swapTooSmall.
  ///
  /// In en, this message translates to:
  /// **'Amount is too small to swap'**
  String get swapTooSmall;

  /// No description provided for @swapYouGet.
  ///
  /// In en, this message translates to:
  /// **'You will get'**
  String get swapYouGet;

  /// No description provided for @tabsAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get tabsAnalytics;

  /// No description provided for @tabsHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get tabsHistory;

  /// No description provided for @tabsPortfolio.
  ///
  /// In en, this message translates to:
  /// **'Portfolio'**
  String get tabsPortfolio;

  /// No description provided for @tabsSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabsSettings;

  /// No description provided for @tabsWallet.
  ///
  /// In en, this message translates to:
  /// **'Wallet'**
  String get tabsWallet;

  /// No description provided for @testnetLabel.
  ///
  /// In en, this message translates to:
  /// **'Testnet'**
  String get testnetLabel;

  /// No description provided for @txAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get txAmount;

  /// No description provided for @txConfirmations.
  ///
  /// In en, this message translates to:
  /// **'Confirmations: {n} of {total}'**
  String txConfirmations(Object n, Object total);

  /// No description provided for @txDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get txDate;

  /// No description provided for @txDemoHash.
  ///
  /// In en, this message translates to:
  /// **'Demo hash: this transaction does not exist on a blockchain.'**
  String get txDemoHash;

  /// No description provided for @txFee.
  ///
  /// In en, this message translates to:
  /// **'Fee'**
  String get txFee;

  /// No description provided for @txFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get txFrom;

  /// No description provided for @txHash.
  ///
  /// In en, this message translates to:
  /// **'Transaction hash'**
  String get txHash;

  /// No description provided for @txHashCopied.
  ///
  /// In en, this message translates to:
  /// **'Hash copied'**
  String get txHashCopied;

  /// No description provided for @txNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get txNetwork;

  /// No description provided for @txOpenExplorer.
  ///
  /// In en, this message translates to:
  /// **'Open in explorer'**
  String get txOpenExplorer;

  /// No description provided for @txSimulated.
  ///
  /// In en, this message translates to:
  /// **'Simulated'**
  String get txSimulated;

  /// No description provided for @txStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get txStatus;

  /// No description provided for @txStepConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed by the network'**
  String get txStepConfirmed;

  /// No description provided for @txStepFailed.
  ///
  /// In en, this message translates to:
  /// **'The network rejected the transaction'**
  String get txStepFailed;

  /// No description provided for @txStepIncluded.
  ///
  /// In en, this message translates to:
  /// **'Included in a block'**
  String get txStepIncluded;

  /// No description provided for @txStepSent.
  ///
  /// In en, this message translates to:
  /// **'Sent to the network'**
  String get txStepSent;

  /// No description provided for @txTitle.
  ///
  /// In en, this message translates to:
  /// **'Transaction'**
  String get txTitle;

  /// No description provided for @txTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get txTo;

  /// No description provided for @txTracked.
  ///
  /// In en, this message translates to:
  /// **'MONVEX tracking: {status}'**
  String txTracked(Object status);

  /// No description provided for @txType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get txType;

  /// No description provided for @txUncertain.
  ///
  /// In en, this message translates to:
  /// **'Checking whether the network received it'**
  String get txUncertain;

  /// No description provided for @unlockBioPrompt.
  ///
  /// In en, this message translates to:
  /// **'Unlock {app}'**
  String unlockBioPrompt(Object app);

  /// No description provided for @unlockBiometricFailed.
  ///
  /// In en, this message translates to:
  /// **'Biometrics didn\'t work. Enter your PIN.'**
  String get unlockBiometricFailed;

  /// No description provided for @unlockForgot.
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN?'**
  String get unlockForgot;

  /// No description provided for @unlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN'**
  String get unlockTitle;

  /// No description provided for @verifyBackToPhrase.
  ///
  /// In en, this message translates to:
  /// **'View the phrase again'**
  String get verifyBackToPhrase;

  /// No description provided for @verifySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick the right words. If you make a mistake, we\'ll create a new phrase and you\'ll need to write it down again.'**
  String get verifySubtitle;

  /// No description provided for @verifyTitle.
  ///
  /// In en, this message translates to:
  /// **'Check your phrase'**
  String get verifyTitle;

  /// No description provided for @verifyWordN.
  ///
  /// In en, this message translates to:
  /// **'Word #{n}'**
  String verifyWordN(Object n);

  /// No description provided for @verifyWrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong word. Check what you wrote down.'**
  String get verifyWrong;

  /// No description provided for @verifyWrongRestart.
  ///
  /// In en, this message translates to:
  /// **'Wrong word. For safety, we\'re creating a new phrase — write it down again.'**
  String get verifyWrongRestart;

  /// No description provided for @walletErrorStorage.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the secure storage of this device.'**
  String get walletErrorStorage;

  /// No description provided for @welcomeCreate.
  ///
  /// In en, this message translates to:
  /// **'Create wallet'**
  String get welcomeCreate;

  /// No description provided for @welcomeImport.
  ///
  /// In en, this message translates to:
  /// **'I already have a wallet'**
  String get welcomeImport;

  /// No description provided for @welcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your keys. Your coins.'**
  String get welcomeSubtitle;

  /// No description provided for @welcomeTerms.
  ///
  /// In en, this message translates to:
  /// **'By continuing, you agree to the'**
  String get welcomeTerms;

  /// No description provided for @welcomeTermsLink.
  ///
  /// In en, this message translates to:
  /// **'Terms of Use'**
  String get welcomeTermsLink;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en', 'ru', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
