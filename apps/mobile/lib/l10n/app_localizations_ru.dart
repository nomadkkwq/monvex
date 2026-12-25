// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get accountDisplayName => 'Имя (необязательно)';

  @override
  String get accountEditName => 'Изменить имя';

  @override
  String get accountEmail => 'E-mail';

  @override
  String get accountEmailTaken => 'Аккаунт с таким e-mail уже существует.';

  @override
  String get accountInvalidCredentials => 'Неверный e-mail или пароль.';

  @override
  String get accountInvalidEmail => 'Введите корректный e-mail.';

  @override
  String get accountName => 'Имя';

  @override
  String get accountNoAccount => 'Без аккаунта';

  @override
  String get accountNotConfigured =>
      'В этой сборке не указан адрес API MONVEX (MONVEX_API_URL), поэтому аккаунты недоступны.';

  @override
  String get accountPassword => 'Пароль';

  @override
  String get accountPasswordHint => 'Не меньше 10 символов';

  @override
  String get accountSignIn => 'Войти';

  @override
  String get accountSignOut => 'Выйти';

  @override
  String get accountSignUp => 'Создать аккаунт';

  @override
  String accountSignedInAs(Object email) {
    return 'Вы вошли как $email';
  }

  @override
  String get accountSubtitle =>
      'Необязательно. Аккаунт добавляет уведомления и отслеживание переводов. Секретная фраза и ключи никогда не покидают телефон.';

  @override
  String get accountTitle => 'Аккаунт MONVEX';

  @override
  String get accountWeakPassword => 'Выберите пароль длиннее и сложнее.';

  @override
  String get analyticsAllocation => 'Распределение портфеля';

  @override
  String get analyticsByType => 'По типам операций';

  @override
  String get analyticsCashflow => 'Движение средств';

  @override
  String get analyticsCatBuy => 'Покупки';

  @override
  String get analyticsCatFees => 'Комиссии';

  @override
  String get analyticsCatIn => 'Получено';

  @override
  String get analyticsCatOut => 'Отправлено';

  @override
  String get analyticsCatSell => 'Продажи';

  @override
  String get analyticsCatSwap => 'Обмены';

  @override
  String get analyticsCount => 'Операций';

  @override
  String get analyticsFees => 'Комиссии';

  @override
  String get analyticsInflow => 'Поступления';

  @override
  String get analyticsMonth => 'Месяц';

  @override
  String get analyticsNote => 'Суммы пересчитаны по текущему курсу';

  @override
  String get analyticsOutflow => 'Расходы';

  @override
  String get analyticsTitle => 'Аналитика';

  @override
  String get analyticsTotal => 'Всего';

  @override
  String get analyticsWeek => 'Неделя';

  @override
  String get assetContract => 'Контракт токена';

  @override
  String get assetEstimateNote =>
      'Тестовые монеты показаны по курсу основной сети — это только оценка.';

  @override
  String get assetExplorer => 'Адрес в обозревателе';

  @override
  String get assetPrice => 'Курс';

  @override
  String get biometricsEnable => 'Включить';

  @override
  String get biometricsFace => 'Face ID';

  @override
  String get biometricsFailed =>
      'Не удалось подтвердить. Можно включить позже в настройках.';

  @override
  String get biometricsFinger => 'Отпечаток пальца';

  @override
  String get biometricsLater => 'Позже';

  @override
  String get biometricsPrompt => 'Подтвердите включение биометрии';

  @override
  String get biometricsSubtitle =>
      'PIN-код всегда останется запасным способом.';

  @override
  String biometricsTitle(Object name) {
    return 'Включить $name для входа и подтверждений?';
  }

  @override
  String get buyAsset => 'Что купить';

  @override
  String get buyAuthReason => 'Подтвердите демо-покупку';

  @override
  String get buyBuy => 'Купить';

  @override
  String get buyCard => 'Банковская карта';

  @override
  String get buyConfirmPay => 'Подтвердить';

  @override
  String get buyDemoMerchant => 'Демо-партнёр';

  @override
  String get buyEnterAmount => 'Введите сумму, чтобы увидеть расчёт';

  @override
  String buyLimits(Object min, Object max) {
    return 'От $min до $max';
  }

  @override
  String buyMax(Object amount) {
    return 'Максимальная сумма — $amount';
  }

  @override
  String get buyMethod => 'Способ оплаты';

  @override
  String buyMin(Object amount) {
    return 'Минимальная сумма — $amount';
  }

  @override
  String get buyNetworkFee => 'Комиссия сети';

  @override
  String get buyPartnerNote =>
      'В рабочей версии оплату и выдачу монет проводит лицензированный партнёр.';

  @override
  String get buyPayTo => 'Получатель платежа';

  @override
  String get buyPaymentCard => 'Карта';

  @override
  String buyProviderFee(Object pct) {
    return 'Комиссия провайдера $pct%';
  }

  @override
  String get buyRate => 'Курс';

  @override
  String buyRefreshIn(Object sec) {
    return 'Курс обновится через $sec с';
  }

  @override
  String get buySuccessTitle => 'Покупка оформлена';

  @override
  String get buyTitle => 'Купить';

  @override
  String get buyTotal => 'К оплате';

  @override
  String buyYouGet(Object amount, Object symbol) {
    return 'Вы получите ≈ $amount $symbol';
  }

  @override
  String get buyYouPay => 'Вы платите';

  @override
  String get changePinCurrent => 'Введите текущий PIN';

  @override
  String get changePinDone => 'PIN-код изменён';

  @override
  String get changePinNew => 'Новый PIN-код';

  @override
  String get changePinTitle => 'Смена PIN';

  @override
  String get chartHigh => 'Максимум';

  @override
  String get chartHoldingsNote =>
      'Сегодняшние активы по прошлым ценам. Это не история вашего баланса.';

  @override
  String get chartLow => 'Минимум';

  @override
  String get chartNoApi =>
      'Для графика нужен MONVEX API, а в этой сборке его адрес не задан.';

  @override
  String chartSummary(
    Object range,
    Object from,
    Object to,
    Object low,
    Object high,
  ) {
    return 'График, $range: от $from до $to. Минимум $low, максимум $high.';
  }

  @override
  String get commonBack => 'Назад';

  @override
  String get commonCancel => 'Отмена';

  @override
  String get commonClose => 'Закрыть';

  @override
  String get commonConnecting => 'Подключение…';

  @override
  String get commonContinue => 'Продолжить';

  @override
  String get commonCopy => 'Копировать';

  @override
  String get commonEdit => 'Изменить';

  @override
  String get commonLoading => 'Загрузка…';

  @override
  String get commonRetry => 'Повторить';

  @override
  String get commonSave => 'Сохранить';

  @override
  String get commonShare => 'Поделиться';

  @override
  String get commonSoon => 'Скоро';

  @override
  String get commonTestnetBanner => 'ТЕСТОВАЯ СЕТЬ · МОНЕТЫ БЕЗ ЦЕННОСТИ';

  @override
  String get commonUsePin => 'Ввести PIN';

  @override
  String get confirmAction => 'Вы подписываете';

  @override
  String get confirmActionCoin => 'Перевод монет';

  @override
  String confirmActionToken(Object contract) {
    return 'Перевод токена: transfer() контракта $contract. Никто не получает права тратить ваши токены.';
  }

  @override
  String get confirmActivation =>
      'Адрес получателя ещё не активирован — сеть возьмёт плату за активацию.';

  @override
  String get confirmAsset => 'Актив';

  @override
  String get confirmConfirm => 'Подтвердить';

  @override
  String confirmEnergy(Object energy) {
    return 'Энергия: ~$energy';
  }

  @override
  String get confirmFee => 'Комиссия сети (оценка)';

  @override
  String get confirmLookalikeCheck => 'Я сверил(а) адрес полностью';

  @override
  String confirmLookalikeText(Object known) {
    return 'Мошенники подбирают адреса с теми же первыми и последними символами. Сравните адрес полностью. Прошлый получатель: $known';
  }

  @override
  String get confirmLookalikeTitle =>
      'Адрес похож на ваш прошлый получатель, но не совпадает';

  @override
  String get confirmNetwork => 'Сеть';

  @override
  String get confirmSelfSend =>
      'Вы отправляете на свой собственный адрес. Будет списана только комиссия.';

  @override
  String get confirmTitle => 'Подтверждение';

  @override
  String get confirmTo => 'Получатель';

  @override
  String get confirmTotal => 'Итого';

  @override
  String confirmUnresolved(Object amount, Object to) {
    return 'На прошлый перевод $amount на адрес $to сеть не ответила. Он ещё может пройти. Повторная отправка может списать деньги дважды.';
  }

  @override
  String get confirmUnresolvedCheck =>
      'Понимаю и хочу отправить ещё один перевод';

  @override
  String get contactsAdd => 'Добавить контакт';

  @override
  String get contactsAddress => 'Адрес';

  @override
  String get contactsDelete => 'Удалить контакт';

  @override
  String get contactsDeleted => 'Контакт удалён';

  @override
  String get contactsEditTitle => 'Контакт';

  @override
  String get contactsEmpty =>
      'Сохраняйте адреса, на которые часто отправляете — потом их не придётся вводить';

  @override
  String get contactsName => 'Имя';

  @override
  String get contactsNamePlaceholder => 'Например, Алия';

  @override
  String get contactsNetwork => 'Сеть';

  @override
  String get contactsNewTitle => 'Новый контакт';

  @override
  String get contactsSaveRecipient => 'Сохранить в адресную книгу';

  @override
  String get contactsSaved => 'Контакт сохранён';

  @override
  String get contactsTitle => 'Адресная книга';

  @override
  String get copied => 'Скопировано';

  @override
  String get createWarningC1 =>
      'Если я потеряю фразу, никто не сможет восстановить мои средства';

  @override
  String get createWarningC2 =>
      'Тот, кто узнает фразу, сможет забрать все мои деньги';

  @override
  String get createWarningC3 =>
      'Поддержка никогда не попросит у меня эту фразу';

  @override
  String get createWarningShow => 'Показать фразу';

  @override
  String get createWarningTitle => 'Сейчас вы увидите секретную фразу';

  @override
  String get currencyAED => 'дирхам ОАЭ';

  @override
  String get currencyCNY => 'Китайский юань';

  @override
  String get currencyEUR => 'евро';

  @override
  String get currencyKZT => 'казахстанский тенге';

  @override
  String get currencyUSD => 'доллар США';

  @override
  String get demoBanner => 'ДЕМО-БАЛАНС · БЕЗ БЛОКЧЕЙНА';

  @override
  String get demoCreditedNote =>
      'Демо-режим: монеты зачислены на демо-баланс. Реальной оплаты и транзакций в блокчейне нет.';

  @override
  String get demoDebitedNote =>
      'Демо-режим: монеты списаны с демо-баланса. Реальной выплаты и транзакций в блокчейне нет.';

  @override
  String get demoEmptyText =>
      'Купите монеты кнопкой «Купить» — они сразу появятся на демо-балансе. Потом их можно перевести на второй телефон.';

  @override
  String get demoEmptyTitle => 'Кошелёк пуст';

  @override
  String get demoLabel => 'Демо';

  @override
  String get demoPaymentNotProcessed => 'Демо: оплата не проводится';

  @override
  String demoReceived(Object amount, Object symbol) {
    return 'Получено $amount $symbol';
  }

  @override
  String get demoReference => 'Номер демо-операции';

  @override
  String get demoShort => 'ДЕМО';

  @override
  String get demoSuccessNote =>
      'Демо: оплата не проводилась, монеты не зачислены. В рабочей версии покупку проводит лицензированный партнёр.';

  @override
  String get demoSwapBadge => 'Демо: обмен проходит на демо-балансе';

  @override
  String get demoSwapNote =>
      'Демо-режим: обмен прошёл на демо-балансе. Реальных сделок и транзакций в блокчейне нет.';

  @override
  String get errorsGeneric => 'Что-то пошло не так. Попробуйте ещё раз.';

  @override
  String get errorsNetwork =>
      'Нет соединения. Проверьте сеть и попробуйте снова.';

  @override
  String get errorsNoSecureRandom =>
      'На устройстве нет безопасного генератора случайных чисел. Создать кошелёк нельзя.';

  @override
  String get errorsNotConfigured => 'Не настроено';

  @override
  String get errorsRateLimited => 'Слишком много запросов. Подождите немного.';

  @override
  String errorsRequestId(Object id) {
    return 'ID запроса: $id';
  }

  @override
  String get faucetsTitle => 'Краны тестовых монет';

  @override
  String get historyAll => 'Все';

  @override
  String get historyAllAssets => 'Все валюты';

  @override
  String get historyBuy => 'Покупка';

  @override
  String get historyEmpty => 'Транзакций пока нет';

  @override
  String get historyFilterIn => 'Входящие';

  @override
  String get historyFilterOut => 'Исходящие';

  @override
  String get historyFilterRamp => 'Покупки и продажи';

  @override
  String get historyFilterSwap => 'Обмены';

  @override
  String get historyLoadError =>
      'Не удалось загрузить историю. Потяните вниз, чтобы повторить.';

  @override
  String get historyLoadFailed =>
      'История не загрузилась. Проверьте соединение и повторите.';

  @override
  String get historyLocalPending => 'Отправлено с этого телефона, ждём сеть';

  @override
  String historyPartialError(Object assets) {
    return 'Не удалось загрузить историю: $assets';
  }

  @override
  String get historyReceived => 'Получено';

  @override
  String get historySelf => 'Перевод себе';

  @override
  String get historySell => 'Продажа';

  @override
  String get historySent => 'Отправлено';

  @override
  String get historyShowHidden => 'Показать скрытые';

  @override
  String get historyStatusConfirmed => 'Выполнено';

  @override
  String get historyStatusFailed => 'Ошибка';

  @override
  String get historyStatusPending => 'В обработке';

  @override
  String get historySwap => 'Обмен';

  @override
  String get historyTitle => 'История';

  @override
  String get historyToday => 'Сегодня';

  @override
  String get historyYesterday => 'Вчера';

  @override
  String get home24h => '24 ч';

  @override
  String get homeAll => 'Все';

  @override
  String get homeAssets => 'Активы';

  @override
  String homeBalanceOf(Object symbol) {
    return 'Баланс $symbol';
  }

  @override
  String get homeBuy => 'Купить';

  @override
  String homeChange24h(Object change) {
    return '$change за 24 ч';
  }

  @override
  String get homeChartDemo =>
      'Демо-курс: CoinGecko недоступен, график построен по модели';

  @override
  String get homeChartEmpty => 'Купите активы, чтобы увидеть график';

  @override
  String get homeChartError =>
      'Не удалось загрузить график. Нажмите, чтобы повторить.';

  @override
  String get homeDemoWallet => 'демо-баланс';

  @override
  String get homeEmptyText =>
      'Кошелёк пуст. Возьмите бесплатные тестовые монеты в кранах ниже — они не имеют реальной стоимости.';

  @override
  String get homeEmptyTitle => 'Получите тестовые монеты';

  @override
  String get homeEstimate => 'Оценка по курсу основной сети';

  @override
  String get homeHideBalance => 'Скрыть баланс';

  @override
  String get homeLastKnown => 'Последнее известное значение, не обновлено';

  @override
  String get homeNoActivity => 'Операций пока нет';

  @override
  String get homeNoPrices => 'Курсы недоступны, суммы в валюте не показаны';

  @override
  String get homeOffline => 'Нет связи с сетью, показаны последние данные';

  @override
  String get homeOfflineNoData =>
      'Нет связи с сетью. Потяните вниз, чтобы повторить.';

  @override
  String get homeOfflineShort => 'Нет связи';

  @override
  String get homePeriod1D => 'за 24 ч';

  @override
  String get homePeriod1M => 'за месяц';

  @override
  String get homePeriod1W => 'за неделю';

  @override
  String get homePeriod1Y => 'за год';

  @override
  String get homePortfolio => 'Стоимость портфеля';

  @override
  String homePriceAt(Object time) {
    return 'курс на $time';
  }

  @override
  String homePriceOf(Object symbol) {
    return 'Цена $symbol';
  }

  @override
  String get homeRange1D => '24ч';

  @override
  String get homeRange1M => 'Месяц';

  @override
  String get homeRange1W => 'Неделя';

  @override
  String get homeRange1Y => 'Год';

  @override
  String get homeReceive => 'Получить';

  @override
  String get homeRecent => 'Последние операции';

  @override
  String get homeSeeAll => 'Все';

  @override
  String get homeSell => 'Продать';

  @override
  String get homeSend => 'Отправить';

  @override
  String get homeShowBalance => 'Показать баланс';

  @override
  String get homeSwap => 'Обмен';

  @override
  String get homeTestnetWallet => 'тестовые сети';

  @override
  String get homeToggleHidden => 'Скрыть или показать суммы';

  @override
  String get homeTotalBalance => 'Общий баланс';

  @override
  String get homeWalletName => 'Основной';

  @override
  String get importErrorChecksum =>
      'Фраза не прошла проверку. Проверьте порядок слов.';

  @override
  String importErrorCount(Object n) {
    return 'Нужно 12 или 24 слова, сейчас: $n';
  }

  @override
  String importErrorWord(Object n) {
    return 'Слово №$n не найдено в словаре';
  }

  @override
  String get importModeCells => 'По словам';

  @override
  String get importModeText => 'Одним текстом';

  @override
  String get importPlaceholder => 'слово1 слово2 слово3 …';

  @override
  String get importSubtitle => 'Введите секретную фразу из 12 или 24 слов.';

  @override
  String get importTitle => 'Восстановление';

  @override
  String importWordN(Object n) {
    return 'Слово $n';
  }

  @override
  String get importWords12 => '12 слов';

  @override
  String get importWords24 => '24 слова';

  @override
  String get integrationsNameBankPayments => 'Банковские платежи';

  @override
  String get integrationsNameFxRates => 'Курсы валют';

  @override
  String get integrationsNameMerchantQr => 'Оплата по QR у продавцов';

  @override
  String get integrationsNameOffRamp =>
      'Продажа криптовалюты с выводом на карту или счёт';

  @override
  String get integrationsNameOnRamp => 'Покупка криптовалюты за фиат';

  @override
  String get integrationsNamePush => 'Push-уведомления';

  @override
  String get integrationsNameSwap => 'Обмен криптовалют';

  @override
  String get integrationsNameWalletPay =>
      'Apple Pay и Google Pay через платёжного провайдера';

  @override
  String get integrationsNeedsPartner =>
      'Для этой функции нужен лицензированный партнёр. Пока он не подключён, операция недоступна, а деньги не списываются.';

  @override
  String get integrationsNeedsSetup =>
      'Эта функция ещё не настроена. Её можно попробовать в режиме DEMO.';

  @override
  String get integrationsNotConfiguredTitle => 'Не подключено';

  @override
  String get integrationsOpenModes => 'Режим работы';

  @override
  String get languageSystem => 'Язык системы';

  @override
  String get legalPrivacyTitle => 'Политика конфиденциальности';

  @override
  String get legalStub =>
      'Это демо-версия. Юридические документы появятся в рабочей версии приложения.';

  @override
  String get legalTermsTitle => 'Условия использования';

  @override
  String get lockWalletNow => 'Заблокировать кошелёк';

  @override
  String get modeBlocked => 'Заблокирован';

  @override
  String get modeBlockerBackend => 'Backend API (MONVEX_API_URL)';

  @override
  String get modeBlockerBundleId => 'Официальный Bundle ID / package компании';

  @override
  String get modeBlockerKeyProtection =>
      'Шифрование фразы ключом, привязанным к биометрии устройства';

  @override
  String get modeBlockerLegal => 'Юридическое заключение и лицензии';

  @override
  String get modeBlockerLicensedPartners =>
      'Договоры с лицензированными партнёрами для фиатных операций';

  @override
  String get modeBlockerMainnetConfig =>
      'Конфигурация основных сетей и надёжные RPC-провайдеры';

  @override
  String get modeBlockerSecurityAudit => 'Внешний аудит безопасности';

  @override
  String get modeBlockersTitle => 'Что нужно для PRODUCTION';

  @override
  String get modeConfirmText => 'Экран обновится. Кошелёк и фраза останутся.';

  @override
  String modeConfirmTitle(Object mode) {
    return 'Переключить на $mode?';
  }

  @override
  String get modeCurrent => 'Текущий';

  @override
  String get modeDescDEMO =>
      'Демо-баланс на этом устройстве. Покупка, продажа и обмен имитируются, блокчейн не используется.';

  @override
  String get modeDescPRODUCTION =>
      'Основные сети и реальные деньги. Заблокировано, пока не выполнены условия ниже.';

  @override
  String get modeDescTESTNET =>
      'Настоящие транзакции в тестовых сетях Sepolia, Nile и Testnet4. Монеты не имеют ценности. Покупка и обмен не подключены.';

  @override
  String get modeNameDEMO => 'DEMO';

  @override
  String get modeNamePRODUCTION => 'PRODUCTION';

  @override
  String get modeNameTESTNET => 'TESTNET';

  @override
  String get modeProductionUnavailable =>
      'Режим PRODUCTION в этой сборке отключён.';

  @override
  String get modeSimulatorNote =>
      'На демо-странице у каждого телефона своё хранилище. Режим выбирается здесь, а не адресом страницы.';

  @override
  String get modeSubtitle =>
      'Режим определяет, с какими деньгами работает приложение. Фраза и адреса одни и те же во всех режимах.';

  @override
  String get modeSwitch => 'Переключить';

  @override
  String modeSwitched(Object mode) {
    return 'Режим: $mode';
  }

  @override
  String get modeTitle => 'Режим работы';

  @override
  String get notificationsAccount => 'Аккаунт MONVEX';

  @override
  String notificationsBuy(Object amount) {
    return 'Куплено $amount';
  }

  @override
  String get notificationsClear => 'Очистить';

  @override
  String get notificationsDevice => 'На этом устройстве';

  @override
  String get notificationsEmpty =>
      'Здесь появятся поступления, переводы и обмены';

  @override
  String notificationsFailed(Object amount) {
    return 'Перевод $amount не выполнен';
  }

  @override
  String notificationsIn(Object amount) {
    return 'Получено $amount';
  }

  @override
  String get notificationsMarkAll => 'Прочитать все';

  @override
  String notificationsOut(Object amount) {
    return 'Отправлено $amount';
  }

  @override
  String notificationsReceived(Object amount, Object symbol) {
    return 'Получено $amount $symbol';
  }

  @override
  String notificationsSell(Object amount) {
    return 'Продано $amount';
  }

  @override
  String get notificationsSignIn =>
      'Войдите в аккаунт MONVEX, чтобы получать уведомления и с сервера.';

  @override
  String notificationsSwap(Object from, Object to) {
    return 'Обмен $from → $to';
  }

  @override
  String get notificationsTitle => 'Уведомления';

  @override
  String get onboardingNext => 'Далее';

  @override
  String get onboardingSkip => 'Пропустить';

  @override
  String get onboardingText1 =>
      'Секретная фраза создаётся и шифруется на устройстве. Серверы MONVEX её никогда не видят.';

  @override
  String get onboardingText2 =>
      'Тестовые сети Ethereum, TRON и Bitcoin. Адрес проверяется перед каждым переводом.';

  @override
  String get onboardingText3 =>
      'Начните в тестовых сетях, где монеты ничего не стоят, или включите демо-баланс в настройках.';

  @override
  String get onboardingTitle1 => 'Ключи остаются на телефоне';

  @override
  String get onboardingTitle2 => 'Отправка, получение, оплата по QR';

  @override
  String get onboardingTitle3 => 'Попробуйте без риска';

  @override
  String payAmountLabel(Object symbol) {
    return 'Сумма, $symbol';
  }

  @override
  String get payChangeAmount => 'Изменить сумму';

  @override
  String get payClear => 'Сбросить';

  @override
  String get payCopyLink => 'Копировать ссылку';

  @override
  String get payCreateRequest => 'Создать QR-код';

  @override
  String get payFromQr =>
      'Данные из запроса на оплату. Проверьте адрес и сумму перед отправкой.';

  @override
  String get payInvalid => 'Не удалось распознать адрес или ссылку на оплату';

  @override
  String get payLinkCopied => 'Ссылка на оплату скопирована';

  @override
  String get payManualLabel => 'Ссылка на оплату или адрес';

  @override
  String get payRequestAmount => 'Запросить сумму';

  @override
  String get payRequestExpired => 'Этот запрос на оплату уже закрыт.';

  @override
  String payRequestFrom(Object name) {
    return 'Запрос на оплату: $name';
  }

  @override
  String get payRequestLabel => 'Запрос на оплату';

  @override
  String payRequestModeMismatch(Object mode) {
    return 'Запрос создан в режиме $mode. Переключитесь в этот режим, чтобы оплатить.';
  }

  @override
  String get payScanHint =>
      'Наведите камеру на QR-код с адресом или запросом на оплату';

  @override
  String get payScanTitle => 'Сканировать и оплатить';

  @override
  String get payWebHint =>
      'На ноутбуке удобнее вставить ссылку: на втором телефоне откройте «Получить» → «Запросить сумму» → «Копировать ссылку».';

  @override
  String get payWrongNetwork =>
      'Адрес или ссылка из другой сети (например, основной). Поддерживаются только Sepolia, Nile и Testnet4.';

  @override
  String get pickerChooseNetwork => 'Выберите сеть';

  @override
  String pickerNetworks(Object count) {
    return 'Сетей: $count';
  }

  @override
  String get pinConfirmSubtitle => 'Введите тот же PIN ещё раз';

  @override
  String get pinConfirmTitle => 'Повторите PIN-код';

  @override
  String get pinCreateFailed => 'Не удалось сохранить кошелёк. Начните заново.';

  @override
  String get pinCreating => 'Создаём кошелёк…';

  @override
  String get pinDelete => 'Стереть';

  @override
  String get pinEnterTitle => 'Введите PIN-код';

  @override
  String pinLocked(Object time) {
    return 'Слишком много попыток. Повторите через $time';
  }

  @override
  String get pinMismatch => 'PIN-коды не совпали. Попробуйте ещё раз.';

  @override
  String get pinSetSubtitle => '6 цифр для входа и подтверждений';

  @override
  String get pinSetTitle => 'Придумайте PIN-код';

  @override
  String get pinUseBiometrics => 'Войти по биометрии';

  @override
  String get pinWeak =>
      'Слишком простой PIN. Не используйте одинаковые или подряд идущие цифры.';

  @override
  String pinWrong(Object n) {
    return 'Неверный PIN. До блокировки попыток: $n';
  }

  @override
  String get portfolioChange => 'Изменение за 24 ч';

  @override
  String get portfolioEmpty => 'Пока нет активов';

  @override
  String get pricesDemoNote => 'Демо-цены, не рыночные данные';

  @override
  String get receiveCopied => 'Адрес скопирован';

  @override
  String receiveNetworkOnly(Object network) {
    return 'Сеть: $network';
  }

  @override
  String get receivePickTitle => 'Что получить?';

  @override
  String get receiveQrLabel => 'QR-код адреса';

  @override
  String receiveTitle(Object symbol) {
    return 'Получить $symbol';
  }

  @override
  String get receiveUsdtWarning =>
      'Это адрес сети TRON. Не отправляйте сюда USDT из Ethereum.';

  @override
  String receiveWarning(Object asset, Object network) {
    return 'Отправляйте на этот адрес только $asset в сети $network. Монеты из другой сети могут потеряться.';
  }

  @override
  String get receiveYourAddress => 'Ваш адрес';

  @override
  String get resetConfirm => 'Удалить кошелёк';

  @override
  String get resetForgotText =>
      'PIN нельзя восстановить. Удалите кошелёк с этого телефона и восстановите его по секретной фразе — средства останутся на месте.';

  @override
  String get resetForgotTitle => 'Забыли PIN?';

  @override
  String get resetPinReason => 'Подтвердите удаление кошелька';

  @override
  String get resetText =>
      'Кошелёк будет удалён с этого телефона. Вернуть его можно только по секретной фразе.';

  @override
  String get resetTitle => 'Удалить кошелёк';

  @override
  String resetTypeWord(Object word) {
    return 'Введите слово $word для подтверждения';
  }

  @override
  String get resetWarning =>
      'Без секретной фразы доступ к средствам будет потерян навсегда.';

  @override
  String get resultDone => 'Готово';

  @override
  String get resultError => 'Ошибка';

  @override
  String get resultErrorsKey => 'Не удалось получить ключ кошелька.';

  @override
  String get resultErrorsNetwork =>
      'Нет связи с сетью. Транзакция не отправлена.';

  @override
  String get resultErrorsRejected => 'Сеть отклонила транзакцию.';

  @override
  String resultErrorsRejectedWith(Object message) {
    return 'Сеть отклонила транзакцию: $message';
  }

  @override
  String get resultErrorsTampered =>
      'Узел вернул транзакцию, которая не совпадает с вашей. Подпись отменена.';

  @override
  String get resultOpenExplorer => 'Открыть в обозревателе';

  @override
  String get resultPendingNote =>
      'Транзакция появится в истории со статусом «В обработке».';

  @override
  String get resultRetry => 'Попробовать снова';

  @override
  String get resultSending => 'Отправляется…';

  @override
  String get resultSent => 'Отправлено';

  @override
  String get resultUnknown => 'Сеть не ответила';

  @override
  String get resultUnknownHistory => 'Открыть историю';

  @override
  String get resultUnknownText =>
      'Перевод подписан и передан, но ответа от сети нет. Он ещё может пройти. Пока не отправляйте его снова: MONVEX продолжает проверять и покажет результат в истории.';

  @override
  String get scanAllow => 'Разрешить камеру';

  @override
  String get scanHint => 'Наведите камеру на QR-код адреса';

  @override
  String get scanPermission =>
      'Нужен доступ к камере, чтобы сканировать адрес.';

  @override
  String get scanTitle => 'Сканер QR';

  @override
  String get scanUnsupported =>
      'Этот QR-код в формате, который MONVEX не поддерживает, например вызов токен-контракта.';

  @override
  String get securityActiveNow => 'активно сейчас';

  @override
  String get securityActivity => 'События безопасности на этом устройстве';

  @override
  String get securityBiometricNote =>
      'Операционная система отдаёт ключ кошелька только после совпадения отпечатка или лица. Если добавить новый отпечаток или лицо, вход по биометрии отключится до ввода PIN.';

  @override
  String get securityBrowser => 'Браузер';

  @override
  String get securityCheckAutoLock => 'Автоблокировка не дольше 1 минуты';

  @override
  String get securityCheckBio => 'Вход по биометрии';

  @override
  String get securityCheckBioNA => 'Биометрия недоступна на этом устройстве';

  @override
  String get securityCheckHide => 'Баланс скрыт при запуске';

  @override
  String get securityCheckPin => 'PIN-код установлен';

  @override
  String securityDemoPhone(Object id) {
    return 'Телефон $id';
  }

  @override
  String get securityDevices => 'Устройства';

  @override
  String get securityEventBioOff => 'Биометрия выключена';

  @override
  String get securityEventBioOn => 'Биометрия включена';

  @override
  String get securityEventCreated => 'Кошелёк создан';

  @override
  String get securityEventPinChanged => 'PIN-код изменён';

  @override
  String get securityEventPinFailed => 'Неверный PIN-код';

  @override
  String get securityEventSeedViewed => 'Просмотр секретной фразы';

  @override
  String get securityEventUnlockBio => 'Вход по биометрии';

  @override
  String get securityEventUnlockPin => 'Вход по PIN-коду';

  @override
  String get securityHideOnStart => 'Скрывать баланс при запуске';

  @override
  String get securityLevel => 'Уровень защиты';

  @override
  String get securityLevelHigh => 'Высокий';

  @override
  String get securityLevelLow => 'Низкий';

  @override
  String get securityLevelMedium => 'Средний';

  @override
  String get securityLogin => 'Вход';

  @override
  String get securityNoActivity => 'Событий пока нет';

  @override
  String get securityPrivacy => 'Конфиденциальность';

  @override
  String get securityRecovery => 'Восстановление';

  @override
  String get securityRowHint => 'PIN, биометрия, устройства';

  @override
  String get securityScreenshotText =>
      'Удалите снимок. Любой, кто его увидит, сможет забрать ваши средства. Храните фразу только на бумаге.';

  @override
  String get securityScreenshotTitle => 'Скриншот секретной фразы';

  @override
  String get securityScreenshots => 'Защита от скриншотов';

  @override
  String get securityScreenshotsValue => 'Экраны фразы';

  @override
  String get securityThisDevice => 'Это устройство';

  @override
  String get securityTitle => 'Безопасность';

  @override
  String get seedDone => 'Я записал(а)';

  @override
  String get seedInstructions =>
      'Запишите слова на бумаге по порядку. Не фотографируйте и не храните в заметках.';

  @override
  String get seedNoPhoto =>
      'Никому не показывайте фразу. Скриншоты на этом экране запрещены.';

  @override
  String get seedRegenerated =>
      'Это новая фраза. Предыдущая больше не действует — запишите эту.';

  @override
  String get seedReveal => 'Показать';

  @override
  String get seedTitle => 'Секретная фраза';

  @override
  String get sellAuthReason => 'Подтвердите демо-продажу';

  @override
  String get sellCard => 'Номер карты для получения';

  @override
  String get sellCardHint =>
      'Номер проверяется на устройстве и нигде не сохраняется';

  @override
  String get sellCardInvalid => 'Проверьте номер карты';

  @override
  String get sellEnterAmount => 'Введите сумму, чтобы увидеть расчёт';

  @override
  String get sellReceiveIn => 'Получить в валюте';

  @override
  String get sellSell => 'Продать';

  @override
  String get sellSuccessTitle => 'Заявка на продажу создана';

  @override
  String get sellTitle => 'Продать';

  @override
  String sellYouGet(Object amount) {
    return 'Вы получите ≈ $amount';
  }

  @override
  String get sellYouSell => 'Вы продаёте';

  @override
  String get sendAmount => 'Сумма';

  @override
  String sendAuthReason(Object amount) {
    return 'Подтвердите отправку $amount';
  }

  @override
  String get sendAvailable => 'Доступно';

  @override
  String get sendBtcReceiveOnly =>
      'Отправка BTC пока недоступна. Получать BTC в Testnet4 можно.';

  @override
  String sendContactMatch(Object name) {
    return 'Контакт: $name';
  }

  @override
  String get sendErrorsAddressChecksum =>
      'В адресе опечатка: контрольная сумма не сходится';

  @override
  String get sendErrorsAddressFormat => 'Это не похоже на адрес этой сети';

  @override
  String sendErrorsAddressNetwork(Object network) {
    return 'Это адрес другой сети. Нужен адрес $network';
  }

  @override
  String get sendErrorsAmountFormat => 'Неверная сумма';

  @override
  String get sendErrorsAmountZero => 'Сумма должна быть больше нуля';

  @override
  String get sendErrorsInsufficientFunds => 'Недостаточно средств';

  @override
  String get sendErrorsInsufficientWithFee =>
      'Недостаточно средств с учётом комиссии сети';

  @override
  String sendErrorsNeedFeeCoin(Object amount, Object symbol) {
    return 'Нужно ещё ~$amount $symbol для комиссии сети';
  }

  @override
  String get sendFeeEstimate => 'Комиссия сети';

  @override
  String get sendFeeUnavailable => 'Не удалось оценить комиссию';

  @override
  String get sendMax => 'Макс';

  @override
  String sendNetwork(Object network) {
    return 'Сеть: $network';
  }

  @override
  String get sendNetworkSelect => 'Сеть';

  @override
  String get sendNotInMode => 'Этот актив нельзя отправить в текущем режиме.';

  @override
  String get sendPaste => 'Вставить';

  @override
  String get sendPickTitle => 'Что отправить?';

  @override
  String get sendRecipient => 'Адрес получателя';

  @override
  String get sendScan => 'Сканировать QR';

  @override
  String sendTitle(Object symbol) {
    return 'Отправить $symbol';
  }

  @override
  String get sendToggleCurrency => 'Ввод в валюте или в монете';

  @override
  String get settingsAbout => 'О приложении';

  @override
  String get settingsAccountHint => 'Уведомления и отслеживание переводов';

  @override
  String get settingsAutoLock => 'Автоблокировка';

  @override
  String get settingsBiometrics => 'Биометрия';

  @override
  String get settingsBiometricsUnavailable => 'Недоступна';

  @override
  String get settingsChangePin => 'Сменить PIN';

  @override
  String get settingsCurrency => 'Валюта';

  @override
  String get settingsDeleteWallet => 'Удалить кошелёк';

  @override
  String get settingsGeneral => 'Основные';

  @override
  String get settingsLanguage => 'Язык';

  @override
  String get settingsLegacyNote =>
      'Кошельки из прежнего приложения MONVEX восстанавливаются по секретной фразе; адреса остаются теми же.';

  @override
  String settingsLockMin(Object n) {
    return '$n мин';
  }

  @override
  String get settingsLockNow => 'Сразу';

  @override
  String get settingsMode => 'Режим работы';

  @override
  String get settingsNetwork => 'Сеть';

  @override
  String get settingsNetworkDemo => 'Демо-реестр';

  @override
  String get settingsNetworkTest => 'Тестовая';

  @override
  String get settingsNotifications => 'Уведомления о переводах';

  @override
  String get settingsPayments => 'Платежи';

  @override
  String get settingsProfile => 'Профиль и аккаунт';

  @override
  String get settingsRestartOk => 'Перезапустить';

  @override
  String get settingsRestartText =>
      'Чтобы сменить направление текста, приложение нужно перезапустить.';

  @override
  String get settingsRestartTitle => 'Приложение перезапустится';

  @override
  String get settingsSecurity => 'Безопасность';

  @override
  String get settingsShowSeed => 'Показать секретную фразу';

  @override
  String get settingsTheme => 'Тема';

  @override
  String get settingsThemeDark => 'Тёмная';

  @override
  String get settingsThemeLight => 'Светлая';

  @override
  String get settingsThemeSystem => 'Как в системе';

  @override
  String get settingsTitle => 'Настройки';

  @override
  String get showSeedAck => 'Я понимаю риск';

  @override
  String get showSeedAuthReason => 'Введите PIN, чтобы увидеть фразу';

  @override
  String get showSeedShow => 'Показать фразу';

  @override
  String get showSeedTitle => 'Секретная фраза';

  @override
  String get showSeedWarningText =>
      'Тот, кто увидит фразу, получит полный доступ к вашим средствам. Поддержка никогда её не попросит.';

  @override
  String get showSeedWarningTitle => 'Убедитесь, что рядом никого нет';

  @override
  String get swapAmount => 'Сумма';

  @override
  String get swapAuthReason => 'Подтвердите обмен';

  @override
  String swapFee(Object pct) {
    return 'Комиссия обмена $pct%';
  }

  @override
  String get swapFlip => 'Поменять местами';

  @override
  String get swapFrom => 'Отдаёте';

  @override
  String get swapRate => 'Курс';

  @override
  String get swapSubmit => 'Обменять';

  @override
  String get swapSuccessTitle => 'Обмен выполнен';

  @override
  String get swapTitle => 'Обмен';

  @override
  String get swapTo => 'Получаете';

  @override
  String get swapTooSmall => 'Слишком маленькая сумма для обмена';

  @override
  String get swapYouGet => 'Вы получите';

  @override
  String get tabsAnalytics => 'Аналитика';

  @override
  String get tabsHistory => 'История';

  @override
  String get tabsPortfolio => 'Портфель';

  @override
  String get tabsSettings => 'Настройки';

  @override
  String get tabsWallet => 'Кошелёк';

  @override
  String get testnetLabel => 'Тестнет';

  @override
  String get txAmount => 'Сумма';

  @override
  String txConfirmations(Object n, Object total) {
    return 'Подтверждений: $n из $total';
  }

  @override
  String get txDate => 'Дата';

  @override
  String get txDemoHash => 'Демо-хэш: этой транзакции нет в блокчейне.';

  @override
  String get txFee => 'Комиссия';

  @override
  String get txFrom => 'Отправитель';

  @override
  String get txHash => 'Хэш транзакции';

  @override
  String get txHashCopied => 'Хэш скопирован';

  @override
  String get txNetwork => 'Сеть';

  @override
  String get txOpenExplorer => 'Открыть в обозревателе';

  @override
  String get txSimulated => 'Симуляция';

  @override
  String get txStatus => 'Статус';

  @override
  String get txStepConfirmed => 'Подтверждено сетью';

  @override
  String get txStepFailed => 'Сеть отклонила транзакцию';

  @override
  String get txStepIncluded => 'Включено в блок';

  @override
  String get txStepSent => 'Отправлено в сеть';

  @override
  String get txTitle => 'Транзакция';

  @override
  String get txTo => 'Получатель';

  @override
  String txTracked(Object status) {
    return 'Отслеживание MONVEX: $status';
  }

  @override
  String get txType => 'Тип';

  @override
  String get txUncertain => 'Проверяем, дошёл ли перевод до сети';

  @override
  String unlockBioPrompt(Object app) {
    return 'Вход в $app';
  }

  @override
  String get unlockBiometricFailed => 'Биометрия не сработала. Введите PIN.';

  @override
  String get unlockForgot => 'Забыли PIN?';

  @override
  String get unlockTitle => 'Введите PIN-код';

  @override
  String get verifyBackToPhrase => 'Посмотреть фразу ещё раз';

  @override
  String get verifySubtitle =>
      'Выберите правильные слова. Если ошибётесь, мы создадим новую фразу и её нужно будет записать заново.';

  @override
  String get verifyTitle => 'Проверка фразы';

  @override
  String verifyWordN(Object n) {
    return 'Слово №$n';
  }

  @override
  String get verifyWrong => 'Неверное слово. Проверьте запись.';

  @override
  String get verifyWrongRestart =>
      'Неверное слово. Для безопасности создаём новую фразу — запишите её заново.';

  @override
  String get walletErrorStorage =>
      'Не удалось прочитать защищённое хранилище устройства.';

  @override
  String get welcomeCreate => 'Создать кошелёк';

  @override
  String get welcomeImport => 'У меня уже есть кошелёк';

  @override
  String get welcomeSubtitle => 'Ваши ключи. Ваши монеты.';

  @override
  String get welcomeTerms => 'Продолжая, вы соглашаетесь с';

  @override
  String get welcomeTermsLink => 'Условиями использования';
}
