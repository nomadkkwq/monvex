// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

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
  String get analyticsAllocation => 'توزيع المحفظة';

  @override
  String get analyticsByType => 'حسب نوع العملية';

  @override
  String get analyticsCashflow => 'حركة الأموال';

  @override
  String get analyticsCatBuy => 'المشتريات';

  @override
  String get analyticsCatFees => 'الرسوم';

  @override
  String get analyticsCatIn => 'المستلم';

  @override
  String get analyticsCatOut => 'المرسل';

  @override
  String get analyticsCatSell => 'المبيعات';

  @override
  String get analyticsCatSwap => 'التبديلات';

  @override
  String get analyticsCount => 'العمليات';

  @override
  String get analyticsFees => 'الرسوم';

  @override
  String get analyticsInflow => 'الوارد';

  @override
  String get analyticsMonth => 'شهر';

  @override
  String get analyticsNote => 'المبالغ محسوبة بالسعر الحالي';

  @override
  String get analyticsOutflow => 'المصروف';

  @override
  String get analyticsTitle => 'التحليلات';

  @override
  String get analyticsTotal => 'الإجمالي';

  @override
  String get analyticsWeek => 'أسبوع';

  @override
  String get assetContract => 'Token contract';

  @override
  String get assetEstimateNote =>
      'تُعرض العملات التجريبية بأسعار الشبكة الرئيسية — هذا تقدير فقط.';

  @override
  String get assetExplorer => 'View address in explorer';

  @override
  String get assetPrice => 'السعر';

  @override
  String get biometricsEnable => 'تفعيل';

  @override
  String get biometricsFace => 'بصمة الوجه';

  @override
  String get biometricsFailed =>
      'تعذر التحقق. يمكنك التفعيل لاحقًا من الإعدادات.';

  @override
  String get biometricsFinger => 'بصمة الإصبع';

  @override
  String get biometricsLater => 'لاحقًا';

  @override
  String get biometricsPrompt => 'أكّد تفعيل البصمة الحيوية';

  @override
  String get biometricsSubtitle => 'سيبقى رمز PIN دائمًا وسيلة احتياطية.';

  @override
  String biometricsTitle(Object name) {
    return 'تفعيل $name لفتح القفل والتأكيد؟';
  }

  @override
  String get buyAsset => 'ماذا تشتري';

  @override
  String get buyAuthReason => 'أكّد عملية الشراء التجريبية';

  @override
  String get buyBuy => 'شراء';

  @override
  String get buyCard => 'بطاقة بنكية';

  @override
  String get buyConfirmPay => 'تأكيد';

  @override
  String get buyDemoMerchant => 'شريك تجريبي';

  @override
  String get buyEnterAmount => 'أدخل مبلغًا لرؤية العرض';

  @override
  String buyLimits(Object min, Object max) {
    return 'من $min إلى $max';
  }

  @override
  String buyMax(Object amount) {
    return 'الحد الأقصى $amount';
  }

  @override
  String get buyMethod => 'طريقة الدفع';

  @override
  String buyMin(Object amount) {
    return 'الحد الأدنى $amount';
  }

  @override
  String get buyNetworkFee => 'رسوم الشبكة';

  @override
  String get buyPartnerNote =>
      'في الإصدار الفعلي يعالج شريك مرخّص الدفع ويسلّم العملات.';

  @override
  String get buyPayTo => 'الدفع إلى';

  @override
  String get buyPaymentCard => 'البطاقة';

  @override
  String buyProviderFee(Object pct) {
    return 'رسوم المزوّد $pct%';
  }

  @override
  String get buyRate => 'السعر';

  @override
  String buyRefreshIn(Object sec) {
    return 'يتحدث السعر خلال $sec ث';
  }

  @override
  String get buySuccessTitle => 'اكتمل الشراء';

  @override
  String get buyTitle => 'شراء';

  @override
  String get buyTotal => 'الإجمالي';

  @override
  String buyYouGet(Object amount, Object symbol) {
    return 'ستحصل على ≈ $amount $symbol';
  }

  @override
  String get buyYouPay => 'تدفع';

  @override
  String get changePinCurrent => 'أدخل رمز PIN الحالي';

  @override
  String get changePinDone => 'تم تغيير رمز PIN';

  @override
  String get changePinNew => 'رمز PIN جديد';

  @override
  String get changePinTitle => 'تغيير رمز PIN';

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
  String get commonBack => 'رجوع';

  @override
  String get commonCancel => 'إلغاء';

  @override
  String get commonClose => 'إغلاق';

  @override
  String get commonConnecting => 'Connecting…';

  @override
  String get commonContinue => 'متابعة';

  @override
  String get commonCopy => 'نسخ';

  @override
  String get commonEdit => 'تعديل';

  @override
  String get commonLoading => 'جارٍ التحميل…';

  @override
  String get commonRetry => 'إعادة المحاولة';

  @override
  String get commonSave => 'حفظ';

  @override
  String get commonShare => 'مشاركة';

  @override
  String get commonSoon => 'قريبًا';

  @override
  String get commonTestnetBanner => 'شبكة تجريبية · العملات بلا قيمة';

  @override
  String get commonUsePin => 'استخدام رمز PIN';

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
      'عنوان المستلم غير مفعّل بعد — ستفرض الشبكة رسوم تفعيل.';

  @override
  String get confirmAsset => 'الأصل';

  @override
  String get confirmConfirm => 'تأكيد';

  @override
  String confirmEnergy(Object energy) {
    return 'الطاقة: ~$energy';
  }

  @override
  String get confirmFee => 'رسوم الشبكة (تقديرية)';

  @override
  String get confirmLookalikeCheck => 'تحققت من العنوان كاملًا';

  @override
  String confirmLookalikeText(Object known) {
    return 'يُنشئ المحتالون عناوين بالأحرف الأولى والأخيرة نفسها. قارن العنوان كاملًا. المستلم السابق: $known';
  }

  @override
  String get confirmLookalikeTitle => 'العنوان يشبه مستلمًا سابقًا لكنه مختلف';

  @override
  String get confirmNetwork => 'الشبكة';

  @override
  String get confirmSelfSend => 'أنت ترسل إلى عنوانك. ستُخصم الرسوم فقط.';

  @override
  String get confirmTitle => 'التأكيد';

  @override
  String get confirmTo => 'المستلم';

  @override
  String get confirmTotal => 'الإجمالي';

  @override
  String confirmUnresolved(Object amount, Object to) {
    return 'An earlier transfer of $amount to $to got no answer from the network. It may still go through. Sending again could pay twice.';
  }

  @override
  String get confirmUnresolvedCheck =>
      'I understand and want to send another transfer';

  @override
  String get contactsAdd => 'إضافة جهة اتصال';

  @override
  String get contactsAddress => 'العنوان';

  @override
  String get contactsDelete => 'حذف جهة الاتصال';

  @override
  String get contactsDeleted => 'تم حذف جهة الاتصال';

  @override
  String get contactsEditTitle => 'جهة الاتصال';

  @override
  String get contactsEmpty =>
      'احفظ العناوين التي ترسل إليها كثيرًا حتى لا تكتبها مجددًا';

  @override
  String get contactsName => 'الاسم';

  @override
  String get contactsNamePlaceholder => 'مثلًا: أحمد';

  @override
  String get contactsNetwork => 'الشبكة';

  @override
  String get contactsNewTitle => 'جهة اتصال جديدة';

  @override
  String get contactsSaveRecipient => 'حفظ في دفتر العناوين';

  @override
  String get contactsSaved => 'تم حفظ جهة الاتصال';

  @override
  String get contactsTitle => 'دفتر العناوين';

  @override
  String get copied => 'Copied';

  @override
  String get createWarningC1 =>
      'إذا فقدت العبارة، فلن يتمكن أحد من استعادة أموالي';

  @override
  String get createWarningC2 => 'أي شخص يعرف العبارة يمكنه أخذ كل أموالي';

  @override
  String get createWarningC3 => 'الدعم لن يطلب مني هذه العبارة أبدًا';

  @override
  String get createWarningShow => 'إظهار العبارة';

  @override
  String get createWarningTitle => 'ستظهر لك الآن العبارة السرية';

  @override
  String get currencyAED => 'درهم إماراتي';

  @override
  String get currencyCNY => 'اليوان الصيني';

  @override
  String get currencyEUR => 'يورو';

  @override
  String get currencyKZT => 'تنغي كازاخستاني';

  @override
  String get currencyUSD => 'دولار أمريكي';

  @override
  String get demoBanner => 'رصيد تجريبي · بدون بلوكتشين';

  @override
  String get demoCreditedNote =>
      'الوضع التجريبي: أُضيفت العملات إلى الرصيد التجريبي. لا يوجد دفع حقيقي ولا معاملة على البلوكتشين.';

  @override
  String get demoDebitedNote =>
      'الوضع التجريبي: خُصمت العملات من الرصيد التجريبي. لا يوجد دفع حقيقي ولا معاملة على البلوكتشين.';

  @override
  String get demoEmptyText =>
      'اشترِ عملات بزر «شراء» وستظهر فورًا في الرصيد التجريبي. بعدها يمكنك تحويلها إلى الهاتف الثاني.';

  @override
  String get demoEmptyTitle => 'المحفظة فارغة';

  @override
  String get demoLabel => 'Demo';

  @override
  String get demoPaymentNotProcessed => 'عرض توضيحي: لا يتم أي دفع';

  @override
  String demoReceived(Object amount, Object symbol) {
    return 'تم استلام $amount $symbol';
  }

  @override
  String get demoReference => 'رقم العملية التجريبية';

  @override
  String get demoShort => 'عرض';

  @override
  String get demoSuccessNote =>
      'عرض توضيحي: لم يتم أي دفع ولم تُضف أي عملات. في الإصدار الفعلي يتولى شريك مرخّص العملية.';

  @override
  String get demoSwapBadge => 'عرض توضيحي: يتم التبديل على الرصيد التجريبي';

  @override
  String get demoSwapNote =>
      'الوضع التجريبي: تم التبديل على الرصيد التجريبي. لا توجد صفقة حقيقية ولا معاملة على البلوكتشين.';

  @override
  String get errorsGeneric => 'حدث خطأ ما. حاول مرة أخرى.';

  @override
  String get errorsNetwork => 'No connection. Check the network and try again.';

  @override
  String get errorsNoSecureRandom =>
      'لا يتوفر في هذا الجهاز مولّد أرقام عشوائية آمن. لا يمكن إنشاء محفظة.';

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
  String get historyAll => 'الكل';

  @override
  String get historyAllAssets => 'كل الأصول';

  @override
  String get historyBuy => 'شراء';

  @override
  String get historyEmpty => 'لا توجد معاملات بعد';

  @override
  String get historyFilterIn => 'الواردة';

  @override
  String get historyFilterOut => 'الصادرة';

  @override
  String get historyFilterRamp => 'الشراء والبيع';

  @override
  String get historyFilterSwap => 'التبديلات';

  @override
  String get historyLoadError =>
      'تعذر تحميل السجل. اسحب للأسفل لإعادة المحاولة.';

  @override
  String get historyLoadFailed =>
      'تعذّر تحميل السجل. تحقق من الاتصال وحاول مرة أخرى.';

  @override
  String get historyLocalPending =>
      'Sent from this phone, waiting for the network';

  @override
  String historyPartialError(Object assets) {
    return 'تعذر تحميل السجل لـ: $assets';
  }

  @override
  String get historyReceived => 'مستلَم';

  @override
  String get historySelf => 'إلى نفسك';

  @override
  String get historySell => 'بيع';

  @override
  String get historySent => 'مُرسَل';

  @override
  String get historyShowHidden => 'إظهار المخفية';

  @override
  String get historyStatusConfirmed => 'مكتملة';

  @override
  String get historyStatusFailed => 'فشلت';

  @override
  String get historyStatusPending => 'قيد المعالجة';

  @override
  String get historySwap => 'تبديل';

  @override
  String get historyTitle => 'السجل';

  @override
  String get historyToday => 'اليوم';

  @override
  String get historyYesterday => 'أمس';

  @override
  String get home24h => '24 ساعة';

  @override
  String get homeAll => 'الكل';

  @override
  String get homeAssets => 'الأصول';

  @override
  String homeBalanceOf(Object symbol) {
    return 'رصيد $symbol';
  }

  @override
  String get homeBuy => 'شراء';

  @override
  String homeChange24h(Object change) {
    return '$change in 24h';
  }

  @override
  String get homeChartDemo =>
      'أسعار تجريبية: CoinGecko غير متاح، والرسم البياني محاكاة';

  @override
  String get homeChartEmpty => 'اشترِ أصولًا لرؤية الرسم البياني';

  @override
  String get homeChartError =>
      'تعذّر تحميل الرسم البياني. اضغط لإعادة المحاولة.';

  @override
  String get homeDemoWallet => 'رصيد تجريبي';

  @override
  String get homeEmptyText =>
      'محفظتك فارغة. احصل على عملات تجريبية مجانية من الصنابير أدناه — ليست لها قيمة حقيقية.';

  @override
  String get homeEmptyTitle => 'احصل على عملات تجريبية';

  @override
  String get homeEstimate => 'تقدير بأسعار الشبكة الرئيسية';

  @override
  String get homeHideBalance => 'إخفاء الرصيد';

  @override
  String get homeLastKnown => 'Last known amount, not updated';

  @override
  String get homeNoActivity => 'لا توجد عمليات بعد';

  @override
  String get homeNoPrices => 'الأسعار غير متاحة، لا تظهر القيم بالعملة';

  @override
  String get homeOffline => 'لا يوجد اتصال بالشبكة، تُعرض آخر البيانات';

  @override
  String get homeOfflineNoData =>
      'لا يوجد اتصال بالشبكة. اسحب للأسفل لإعادة المحاولة.';

  @override
  String get homeOfflineShort => 'غير متصل';

  @override
  String get homePeriod1D => 'خلال 24 ساعة';

  @override
  String get homePeriod1M => 'هذا الشهر';

  @override
  String get homePeriod1W => 'هذا الأسبوع';

  @override
  String get homePeriod1Y => 'هذا العام';

  @override
  String get homePortfolio => 'قيمة المحفظة';

  @override
  String homePriceAt(Object time) {
    return 'الأسعار حتى $time';
  }

  @override
  String homePriceOf(Object symbol) {
    return 'سعر $symbol';
  }

  @override
  String get homeRange1D => '24س';

  @override
  String get homeRange1M => 'شهر';

  @override
  String get homeRange1W => 'أسبوع';

  @override
  String get homeRange1Y => 'سنة';

  @override
  String get homeReceive => 'استلام';

  @override
  String get homeRecent => 'آخر العمليات';

  @override
  String get homeSeeAll => 'عرض الكل';

  @override
  String get homeSell => 'بيع';

  @override
  String get homeSend => 'إرسال';

  @override
  String get homeShowBalance => 'إظهار الرصيد';

  @override
  String get homeSwap => 'تبديل';

  @override
  String get homeTestnetWallet => 'شبكات تجريبية';

  @override
  String get homeToggleHidden => 'إخفاء المبالغ أو إظهارها';

  @override
  String get homeTotalBalance => 'الرصيد الإجمالي';

  @override
  String get homeWalletName => 'الرئيسية';

  @override
  String get importErrorChecksum =>
      'لم تجتز العبارة التحقق. تحقق من ترتيب الكلمات.';

  @override
  String importErrorCount(Object n) {
    return 'مطلوب 12 أو 24 كلمة، الحالي: $n';
  }

  @override
  String importErrorWord(Object n) {
    return 'الكلمة رقم $n غير موجودة في القاموس';
  }

  @override
  String get importModeCells => 'كلمة بكلمة';

  @override
  String get importModeText => 'نص واحد';

  @override
  String get importPlaceholder => 'word1 word2 word3 …';

  @override
  String get importSubtitle => 'أدخل عبارتك السرية المكونة من 12 أو 24 كلمة.';

  @override
  String get importTitle => 'استعادة المحفظة';

  @override
  String importWordN(Object n) {
    return 'الكلمة $n';
  }

  @override
  String get importWords12 => '12 كلمة';

  @override
  String get importWords24 => '24 كلمة';

  @override
  String get integrationsNameBankPayments => 'المدفوعات المصرفية';

  @override
  String get integrationsNameFxRates => 'أسعار الصرف';

  @override
  String get integrationsNameMerchantQr => 'مدفوعات QR للتجار';

  @override
  String get integrationsNameOffRamp => 'بيع العملات المشفرة إلى بطاقة أو حساب';

  @override
  String get integrationsNameOnRamp => 'شراء العملات المشفرة بالعملة الورقية';

  @override
  String get integrationsNamePush => 'الإشعارات الفورية';

  @override
  String get integrationsNameSwap => 'مبادلة العملات المشفرة';

  @override
  String get integrationsNameWalletPay => 'Apple Pay وGoogle Pay عبر مزوّد دفع';

  @override
  String get integrationsNeedsPartner =>
      'تتطلب هذه الميزة شريكًا مرخّصًا. حتى يتم ربطه تبقى العملية غير متاحة ولا تُخصم أي أموال.';

  @override
  String get integrationsNeedsSetup =>
      'هذه الميزة غير مهيأة بعد. يمكنك تجربتها في وضع DEMO.';

  @override
  String get integrationsNotConfiguredTitle => 'غير متصل';

  @override
  String get integrationsOpenModes => 'وضع التطبيق';

  @override
  String get languageSystem => 'System language';

  @override
  String get legalPrivacyTitle => 'سياسة الخصوصية';

  @override
  String get legalStub =>
      'هذا إصدار تجريبي. ستُضاف المستندات القانونية في الإصدار الفعلي.';

  @override
  String get legalTermsTitle => 'شروط الاستخدام';

  @override
  String get lockWalletNow => 'Lock wallet now';

  @override
  String get modeBlocked => 'مقفل';

  @override
  String get modeBlockerBackend => 'واجهة الخادم (MONVEX_API_URL)';

  @override
  String get modeBlockerBundleId => 'معرّف Bundle ID / الحزمة الرسمي للشركة';

  @override
  String get modeBlockerKeyProtection =>
      'تشفير العبارة بمفتاح مرتبط بالقياسات الحيوية للجهاز';

  @override
  String get modeBlockerLegal => 'رأي قانوني وتراخيص';

  @override
  String get modeBlockerLicensedPartners =>
      'عقود مع شركاء مرخّصين للعمليات بالعملات الورقية';

  @override
  String get modeBlockerMainnetConfig =>
      'إعداد الشبكات الرئيسية ومزوّدو RPC موثوقون';

  @override
  String get modeBlockerSecurityAudit => 'تدقيق أمني خارجي';

  @override
  String get modeBlockersTitle => 'متطلبات PRODUCTION';

  @override
  String get modeConfirmText => 'ستُعاد تهيئة الشاشة. تبقى المحفظة والعبارة.';

  @override
  String modeConfirmTitle(Object mode) {
    return 'التبديل إلى $mode؟';
  }

  @override
  String get modeCurrent => 'الحالي';

  @override
  String get modeDescDEMO =>
      'رصيد تجريبي على هذا الجهاز. الشراء والبيع والمبادلة محاكاة، ولا تُستخدم سلسلة الكتل.';

  @override
  String get modeDescPRODUCTION =>
      'الشبكات الرئيسية والأموال الحقيقية. مقفل حتى تتحقق الشروط أدناه.';

  @override
  String get modeDescTESTNET =>
      'معاملات حقيقية على شبكات Sepolia وNile وTestnet4 التجريبية. العملات بلا قيمة. الشراء والمبادلة غير متصلين.';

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
      'في صفحة العرض لكل هاتف تخزين خاص به. يُختار الوضع هنا وليس من عنوان الصفحة.';

  @override
  String get modeSubtitle =>
      'يحدد الوضع نوع الأموال التي يتعامل معها التطبيق. العبارة والعناوين نفسها في كل الأوضاع.';

  @override
  String get modeSwitch => 'تبديل';

  @override
  String modeSwitched(Object mode) {
    return 'الوضع: $mode';
  }

  @override
  String get modeTitle => 'وضع التطبيق';

  @override
  String get notificationsAccount => 'MONVEX account';

  @override
  String notificationsBuy(Object amount) {
    return 'تم شراء $amount';
  }

  @override
  String get notificationsClear => 'مسح الكل';

  @override
  String get notificationsDevice => 'On this device';

  @override
  String get notificationsEmpty => 'ستظهر هنا الإيداعات والتحويلات والتبديلات';

  @override
  String notificationsFailed(Object amount) {
    return 'فشل تحويل $amount';
  }

  @override
  String notificationsIn(Object amount) {
    return 'تم استلام $amount';
  }

  @override
  String get notificationsMarkAll => 'Mark all as read';

  @override
  String notificationsOut(Object amount) {
    return 'تم إرسال $amount';
  }

  @override
  String notificationsReceived(Object amount, Object symbol) {
    return 'تم استلام $amount $symbol';
  }

  @override
  String notificationsSell(Object amount) {
    return 'تم بيع $amount';
  }

  @override
  String get notificationsSignIn =>
      'Sign in to a MONVEX account to also get notifications from the server.';

  @override
  String notificationsSwap(Object from, Object to) {
    return 'تبديل $from ← $to';
  }

  @override
  String get notificationsTitle => 'الإشعارات';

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
    return 'المبلغ، $symbol';
  }

  @override
  String get payChangeAmount => 'تغيير المبلغ';

  @override
  String get payClear => 'مسح';

  @override
  String get payCopyLink => 'نسخ الرابط';

  @override
  String get payCreateRequest => 'إنشاء رمز QR';

  @override
  String get payFromQr =>
      'البيانات من طلب الدفع. تحقق من العنوان والمبلغ قبل الإرسال.';

  @override
  String get payInvalid => 'تعذّر التعرف على العنوان أو رابط الدفع';

  @override
  String get payLinkCopied => 'تم نسخ رابط الدفع';

  @override
  String get payManualLabel => 'رابط الدفع أو العنوان';

  @override
  String get payRequestAmount => 'طلب مبلغ';

  @override
  String get payRequestExpired => 'This payment request is no longer open.';

  @override
  String payRequestFrom(Object name) {
    return 'Payment request: $name';
  }

  @override
  String get payRequestLabel => 'طلب الدفع';

  @override
  String payRequestModeMismatch(Object mode) {
    return 'This payment request was created in $mode mode. Switch to that mode to pay it.';
  }

  @override
  String get payScanHint => 'وجّه الكاميرا إلى رمز QR لعنوان أو طلب دفع';

  @override
  String get payScanTitle => 'امسح وادفع';

  @override
  String get payWebHint =>
      'على الحاسوب يسهل لصق الرابط: في الهاتف الآخر افتح «استلام» ← «طلب مبلغ» ← «نسخ الرابط».';

  @override
  String get payWrongNetwork =>
      'This address or link is for another network (for example a main network). Only Sepolia, Nile and Testnet4 are supported.';

  @override
  String get pickerChooseNetwork => 'اختر الشبكة';

  @override
  String pickerNetworks(Object count) {
    return '$count شبكات';
  }

  @override
  String get pinConfirmSubtitle => 'أدخل الرمز نفسه مرة أخرى';

  @override
  String get pinConfirmTitle => 'أعد إدخال رمز PIN';

  @override
  String get pinCreateFailed => 'تعذر حفظ المحفظة. ابدأ من جديد.';

  @override
  String get pinCreating => 'جارٍ إنشاء المحفظة…';

  @override
  String get pinDelete => 'حذف';

  @override
  String get pinEnterTitle => 'أدخل رمز PIN';

  @override
  String pinLocked(Object time) {
    return 'محاولات كثيرة. حاول مجددًا بعد $time';
  }

  @override
  String get pinMismatch => 'رمزا PIN غير متطابقين. حاول مرة أخرى.';

  @override
  String get pinSetSubtitle => '6 أرقام لفتح القفل والتأكيد';

  @override
  String get pinSetTitle => 'أنشئ رمز PIN';

  @override
  String get pinUseBiometrics => 'استخدام البصمة الحيوية';

  @override
  String get pinWeak => 'رمز PIN بسيط جدًا. تجنب الأرقام المكررة أو المتتالية.';

  @override
  String pinWrong(Object n) {
    return 'رمز PIN خاطئ. المحاولات المتبقية قبل القفل: $n';
  }

  @override
  String get portfolioChange => '24h change';

  @override
  String get portfolioEmpty => 'No assets yet';

  @override
  String get pricesDemoNote => 'Demo prices, not market data';

  @override
  String get receiveCopied => 'تم نسخ العنوان';

  @override
  String receiveNetworkOnly(Object network) {
    return 'Network: $network';
  }

  @override
  String get receivePickTitle => 'ماذا تريد أن تستلم؟';

  @override
  String get receiveQrLabel => 'رمز QR للعنوان';

  @override
  String receiveTitle(Object symbol) {
    return 'استلام $symbol';
  }

  @override
  String get receiveUsdtWarning =>
      'هذا عنوان على شبكة TRON. لا ترسل إليه USDT من شبكة Ethereum.';

  @override
  String receiveWarning(Object asset, Object network) {
    return 'أرسل إلى هذا العنوان $asset على شبكة $network فقط. قد تضيع العملات من شبكة أخرى.';
  }

  @override
  String get receiveYourAddress => 'عنوانك';

  @override
  String get resetConfirm => 'حذف المحفظة';

  @override
  String get resetForgotText =>
      'لا يمكن استرداد رمز PIN. احذف المحفظة من هذا الهاتف واستعدها بالعبارة السرية — ستبقى أموالك كما هي.';

  @override
  String get resetForgotTitle => 'نسيت رمز PIN؟';

  @override
  String get resetPinReason => 'أكّد حذف المحفظة';

  @override
  String get resetText =>
      'ستُحذف المحفظة من هذا الهاتف. لا يمكن استعادتها إلا بالعبارة السرية.';

  @override
  String get resetTitle => 'حذف المحفظة';

  @override
  String resetTypeWord(Object word) {
    return 'اكتب $word للتأكيد';
  }

  @override
  String get resetWarning =>
      'بدون العبارة السرية ستفقد الوصول إلى أموالك نهائيًا.';

  @override
  String get resultDone => 'تم';

  @override
  String get resultError => 'خطأ';

  @override
  String get resultErrorsKey => 'تعذر الوصول إلى مفتاح المحفظة.';

  @override
  String get resultErrorsNetwork => 'لا يوجد اتصال بالشبكة. لم تُرسل المعاملة.';

  @override
  String get resultErrorsRejected => 'رفضت الشبكة المعاملة.';

  @override
  String resultErrorsRejectedWith(Object message) {
    return 'رفضت الشبكة المعاملة: $message';
  }

  @override
  String get resultErrorsTampered =>
      'أعادت العقدة معاملة لا تطابق معاملتك. أُلغي التوقيع.';

  @override
  String get resultOpenExplorer => 'فتح في المستكشف';

  @override
  String get resultPendingNote =>
      'ستظهر المعاملة في السجل بحالة «قيد المعالجة».';

  @override
  String get resultRetry => 'حاول مرة أخرى';

  @override
  String get resultSending => 'جارٍ الإرسال…';

  @override
  String get resultSent => 'تم الإرسال';

  @override
  String get resultUnknown => 'No answer from the network';

  @override
  String get resultUnknownHistory => 'Open history';

  @override
  String get resultUnknownText =>
      'The transfer was signed and handed over, but the network did not reply. It may still go through. Do not send it again yet: MONVEX keeps checking and shows the result in History.';

  @override
  String get scanAllow => 'السماح بالكاميرا';

  @override
  String get scanHint => 'وجّه الكاميرا نحو رمز QR للعنوان';

  @override
  String get scanPermission => 'يلزم الوصول إلى الكاميرا لمسح العنوان.';

  @override
  String get scanTitle => 'مسح رمز QR';

  @override
  String get scanUnsupported =>
      'This QR code uses a format MONVEX does not support, such as a token contract call.';

  @override
  String get securityActiveNow => 'نشط الآن';

  @override
  String get securityActivity => 'النشاط';

  @override
  String get securityBiometricNote =>
      'The operating system releases the wallet key only after your fingerprint or face matches. Adding a new fingerprint or face turns this off until you enter the PIN again.';

  @override
  String get securityBrowser => 'المتصفح';

  @override
  String get securityCheckAutoLock => 'قفل تلقائي خلال دقيقة';

  @override
  String get securityCheckBio => 'الدخول بالقياسات الحيوية';

  @override
  String get securityCheckBioNA => 'القياسات الحيوية غير متاحة على هذا الجهاز';

  @override
  String get securityCheckHide => 'إخفاء الرصيد عند التشغيل';

  @override
  String get securityCheckPin => 'تم تعيين رمز PIN';

  @override
  String securityDemoPhone(Object id) {
    return 'الهاتف $id';
  }

  @override
  String get securityDevices => 'الأجهزة';

  @override
  String get securityEventBioOff => 'تم إيقاف القياسات الحيوية';

  @override
  String get securityEventBioOn => 'تم تفعيل القياسات الحيوية';

  @override
  String get securityEventCreated => 'تم إنشاء المحفظة';

  @override
  String get securityEventPinChanged => 'تم تغيير PIN';

  @override
  String get securityEventPinFailed => 'رمز PIN خاطئ';

  @override
  String get securityEventSeedViewed => 'تم عرض عبارة الاسترداد';

  @override
  String get securityEventUnlockBio => 'فتح بالقياسات الحيوية';

  @override
  String get securityEventUnlockPin => 'فتح باستخدام PIN';

  @override
  String get securityHideOnStart => 'إخفاء الرصيد عند التشغيل';

  @override
  String get securityLevel => 'مستوى الحماية';

  @override
  String get securityLevelHigh => 'مرتفع';

  @override
  String get securityLevelLow => 'منخفض';

  @override
  String get securityLevelMedium => 'متوسط';

  @override
  String get securityLogin => 'الدخول';

  @override
  String get securityNoActivity => 'لا توجد أحداث بعد';

  @override
  String get securityPrivacy => 'الخصوصية';

  @override
  String get securityRecovery => 'الاستعادة';

  @override
  String get securityRowHint => 'PIN، القياسات الحيوية، الأجهزة';

  @override
  String get securityScreenshotText =>
      'احذف اللقطة. أي شخص يراها يمكنه سرقة أموالك. احتفظ بالعبارة على الورق فقط.';

  @override
  String get securityScreenshotTitle => 'لقطة شاشة للعبارة السرية';

  @override
  String get securityScreenshots => 'الحماية من لقطات الشاشة';

  @override
  String get securityScreenshotsValue => 'شاشات العبارة';

  @override
  String get securityThisDevice => 'هذا الجهاز';

  @override
  String get securityTitle => 'الأمان';

  @override
  String get seedDone => 'لقد كتبتها';

  @override
  String get seedInstructions =>
      'اكتب الكلمات على ورقة بالترتيب. لا تصوّرها ولا تحفظها في الملاحظات.';

  @override
  String get seedNoPhoto =>
      'لا تُظهر العبارة لأي شخص. لقطات الشاشة محظورة هنا.';

  @override
  String get seedRegenerated =>
      'هذه عبارة جديدة. السابقة لم تعد صالحة — اكتب هذه.';

  @override
  String get seedReveal => 'إظهار';

  @override
  String get seedTitle => 'العبارة السرية';

  @override
  String get sellAuthReason => 'أكّد عملية البيع التجريبية';

  @override
  String get sellCard => 'رقم البطاقة للاستلام';

  @override
  String get sellCardHint => 'يُتحقق من الرقم على الجهاز ولا يُحفظ أبدًا';

  @override
  String get sellCardInvalid => 'تحقق من رقم البطاقة';

  @override
  String get sellEnterAmount => 'أدخل مبلغًا لرؤية العرض';

  @override
  String get sellReceiveIn => 'الاستلام بعملة';

  @override
  String get sellSell => 'بيع';

  @override
  String get sellSuccessTitle => 'تم إنشاء طلب البيع';

  @override
  String get sellTitle => 'بيع';

  @override
  String sellYouGet(Object amount) {
    return 'ستحصل على ≈ $amount';
  }

  @override
  String get sellYouSell => 'تبيع';

  @override
  String get sendAmount => 'المبلغ';

  @override
  String sendAuthReason(Object amount) {
    return 'أكّد إرسال $amount';
  }

  @override
  String get sendAvailable => 'المتاح';

  @override
  String get sendBtcReceiveOnly =>
      'Sending BTC is not available yet. You can receive Testnet4 BTC.';

  @override
  String sendContactMatch(Object name) {
    return 'جهة الاتصال: $name';
  }

  @override
  String get sendErrorsAddressChecksum =>
      'في العنوان خطأ: المجموع الاختباري غير مطابق';

  @override
  String get sendErrorsAddressFormat => 'هذا لا يبدو عنوانًا على هذه الشبكة';

  @override
  String sendErrorsAddressNetwork(Object network) {
    return 'هذا عنوان من شبكة أخرى. المطلوب عنوان $network';
  }

  @override
  String get sendErrorsAmountFormat => 'مبلغ غير صالح';

  @override
  String get sendErrorsAmountZero => 'يجب أن يكون المبلغ أكبر من صفر';

  @override
  String get sendErrorsInsufficientFunds => 'الرصيد غير كافٍ';

  @override
  String get sendErrorsInsufficientWithFee =>
      'الرصيد لا يكفي لتغطية رسوم الشبكة';

  @override
  String sendErrorsNeedFeeCoin(Object amount, Object symbol) {
    return 'تحتاج إلى ~$amount $symbol إضافية لرسوم الشبكة';
  }

  @override
  String get sendFeeEstimate => 'رسوم الشبكة';

  @override
  String get sendFeeUnavailable => 'تعذر تقدير الرسوم';

  @override
  String get sendMax => 'الحد الأقصى';

  @override
  String sendNetwork(Object network) {
    return 'الشبكة: $network';
  }

  @override
  String get sendNetworkSelect => 'الشبكة';

  @override
  String get sendNotInMode => 'This asset can\'t be sent in the current mode.';

  @override
  String get sendPaste => 'لصق';

  @override
  String get sendPickTitle => 'ماذا تريد أن ترسل؟';

  @override
  String get sendRecipient => 'عنوان المستلم';

  @override
  String get sendScan => 'مسح رمز QR';

  @override
  String sendTitle(Object symbol) {
    return 'إرسال $symbol';
  }

  @override
  String get sendToggleCurrency => 'التبديل بين العملة والعملة الرقمية';

  @override
  String get settingsAbout => 'حول التطبيق';

  @override
  String get settingsAccountHint => 'Notifications and transfer tracking';

  @override
  String get settingsAutoLock => 'القفل التلقائي';

  @override
  String get settingsBiometrics => 'البصمة الحيوية';

  @override
  String get settingsBiometricsUnavailable => 'غير متاحة';

  @override
  String get settingsChangePin => 'تغيير رمز PIN';

  @override
  String get settingsCurrency => 'العملة';

  @override
  String get settingsDeleteWallet => 'حذف المحفظة';

  @override
  String get settingsGeneral => 'عام';

  @override
  String get settingsLanguage => 'اللغة';

  @override
  String get settingsLegacyNote =>
      'Wallets from the previous MONVEX app are restored with the recovery phrase; addresses stay the same.';

  @override
  String settingsLockMin(Object n) {
    return '$n د';
  }

  @override
  String get settingsLockNow => 'فورًا';

  @override
  String get settingsMode => 'وضع التطبيق';

  @override
  String get settingsNetwork => 'الشبكة';

  @override
  String get settingsNetworkDemo => 'سجل تجريبي';

  @override
  String get settingsNetworkTest => 'تجريبية';

  @override
  String get settingsNotifications => 'إشعارات التحويلات';

  @override
  String get settingsPayments => 'المدفوعات';

  @override
  String get settingsProfile => 'Profile and account';

  @override
  String get settingsRestartOk => 'إعادة التشغيل';

  @override
  String get settingsRestartText =>
      'يجب إعادة تشغيل التطبيق لتغيير اتجاه النص.';

  @override
  String get settingsRestartTitle => 'سيُعاد تشغيل التطبيق';

  @override
  String get settingsSecurity => 'الأمان';

  @override
  String get settingsShowSeed => 'إظهار العبارة السرية';

  @override
  String get settingsTheme => 'المظهر';

  @override
  String get settingsThemeDark => 'داكن';

  @override
  String get settingsThemeLight => 'فاتح';

  @override
  String get settingsThemeSystem => 'حسب النظام';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get showSeedAck => 'أفهم المخاطر';

  @override
  String get showSeedAuthReason => 'أدخل رمز PIN لعرض العبارة';

  @override
  String get showSeedShow => 'إظهار العبارة';

  @override
  String get showSeedTitle => 'العبارة السرية';

  @override
  String get showSeedWarningText =>
      'من يرى العبارة يحصل على وصول كامل إلى أموالك. الدعم لن يطلبها أبدًا.';

  @override
  String get showSeedWarningTitle => 'تأكد من عدم وجود أحد بجانبك';

  @override
  String get swapAmount => 'المبلغ';

  @override
  String get swapAuthReason => 'أكّد التبديل';

  @override
  String swapFee(Object pct) {
    return 'رسوم التبديل $pct%';
  }

  @override
  String get swapFlip => 'عكس الاتجاه';

  @override
  String get swapFrom => 'تدفع';

  @override
  String get swapRate => 'السعر';

  @override
  String get swapSubmit => 'تبديل';

  @override
  String get swapSuccessTitle => 'تم التبديل';

  @override
  String get swapTitle => 'تبديل';

  @override
  String get swapTo => 'تحصل على';

  @override
  String get swapTooSmall => 'المبلغ صغير جدًا للتبديل';

  @override
  String get swapYouGet => 'ستحصل على';

  @override
  String get tabsAnalytics => 'التحليلات';

  @override
  String get tabsHistory => 'السجل';

  @override
  String get tabsPortfolio => 'Portfolio';

  @override
  String get tabsSettings => 'الإعدادات';

  @override
  String get tabsWallet => 'المحفظة';

  @override
  String get testnetLabel => 'Testnet';

  @override
  String get txAmount => 'المبلغ';

  @override
  String txConfirmations(Object n, Object total) {
    return 'Confirmations: $n of $total';
  }

  @override
  String get txDate => 'التاريخ';

  @override
  String get txDemoHash =>
      'تجزئة تجريبية: هذه المعاملة غير موجودة على سلسلة الكتل.';

  @override
  String get txFee => 'الرسوم';

  @override
  String get txFrom => 'من';

  @override
  String get txHash => 'رمز المعاملة';

  @override
  String get txHashCopied => 'تم نسخ الرمز';

  @override
  String get txNetwork => 'الشبكة';

  @override
  String get txOpenExplorer => 'فتح في المستكشف';

  @override
  String get txSimulated => 'Simulated';

  @override
  String get txStatus => 'الحالة';

  @override
  String get txStepConfirmed => 'Confirmed by the network';

  @override
  String get txStepFailed => 'The network rejected the transaction';

  @override
  String get txStepIncluded => 'Included in a block';

  @override
  String get txStepSent => 'Sent to the network';

  @override
  String get txTitle => 'المعاملة';

  @override
  String get txTo => 'إلى';

  @override
  String txTracked(Object status) {
    return 'MONVEX tracking: $status';
  }

  @override
  String get txType => 'النوع';

  @override
  String get txUncertain => 'Checking whether the network received it';

  @override
  String unlockBioPrompt(Object app) {
    return 'فتح $app';
  }

  @override
  String get unlockBiometricFailed =>
      'Biometrics didn\'t work. Enter your PIN.';

  @override
  String get unlockForgot => 'نسيت رمز PIN؟';

  @override
  String get unlockTitle => 'أدخل رمز PIN';

  @override
  String get verifyBackToPhrase => 'عرض العبارة مرة أخرى';

  @override
  String get verifySubtitle =>
      'اختر الكلمات الصحيحة. إذا أخطأت، سننشئ عبارة جديدة وعليك كتابتها من جديد.';

  @override
  String get verifyTitle => 'التحقق من العبارة';

  @override
  String verifyWordN(Object n) {
    return 'الكلمة رقم $n';
  }

  @override
  String get verifyWrong => 'كلمة خاطئة. تحقق مما كتبته.';

  @override
  String get verifyWrongRestart =>
      'كلمة خاطئة. للأمان ننشئ عبارة جديدة — اكتبها من جديد.';

  @override
  String get walletErrorStorage =>
      'Couldn\'t read the secure storage of this device.';

  @override
  String get welcomeCreate => 'إنشاء محفظة';

  @override
  String get welcomeImport => 'لديّ محفظة بالفعل';

  @override
  String get welcomeSubtitle => 'مفاتيحك. عملاتك.';

  @override
  String get welcomeTerms => 'بالمتابعة، أنت توافق على';

  @override
  String get welcomeTermsLink => 'شروط الاستخدام';
}
