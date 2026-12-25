// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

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
  String get analyticsAllocation => '资产分布';

  @override
  String get analyticsByType => '按交易类型';

  @override
  String get analyticsCashflow => '资金流动';

  @override
  String get analyticsCatBuy => '购买';

  @override
  String get analyticsCatFees => '手续费';

  @override
  String get analyticsCatIn => '已收到';

  @override
  String get analyticsCatOut => '已发送';

  @override
  String get analyticsCatSell => '出售';

  @override
  String get analyticsCatSwap => '兑换';

  @override
  String get analyticsCount => '交易数';

  @override
  String get analyticsFees => '手续费';

  @override
  String get analyticsInflow => '收入';

  @override
  String get analyticsMonth => '月';

  @override
  String get analyticsNote => '金额按当前汇率换算';

  @override
  String get analyticsOutflow => '支出';

  @override
  String get analyticsTitle => '分析';

  @override
  String get analyticsTotal => '总计';

  @override
  String get analyticsWeek => '周';

  @override
  String get assetContract => 'Token contract';

  @override
  String get assetEstimateNote => '测试币按主网价格显示——仅为估算。';

  @override
  String get assetExplorer => 'View address in explorer';

  @override
  String get assetPrice => '价格';

  @override
  String get biometricsEnable => '启用';

  @override
  String get biometricsFace => '面容 ID';

  @override
  String get biometricsFailed => '验证失败，您可以稍后在设置中启用。';

  @override
  String get biometricsFinger => '指纹';

  @override
  String get biometricsLater => '稍后';

  @override
  String get biometricsPrompt => '确认启用生物识别';

  @override
  String get biometricsSubtitle => 'PIN 码始终可作为备用方式。';

  @override
  String biometricsTitle(Object name) {
    return '启用 $name 用于解锁和确认？';
  }

  @override
  String get buyAsset => '购买资产';

  @override
  String get buyAuthReason => '确认演示购买';

  @override
  String get buyBuy => '购买';

  @override
  String get buyCard => '银行卡';

  @override
  String get buyConfirmPay => '确认';

  @override
  String get buyDemoMerchant => '演示合作方';

  @override
  String get buyEnterAmount => '输入金额以查看报价';

  @override
  String buyLimits(Object min, Object max) {
    return '$min 至 $max';
  }

  @override
  String buyMax(Object amount) {
    return '最高金额为 $amount';
  }

  @override
  String get buyMethod => '支付方式';

  @override
  String buyMin(Object amount) {
    return '最低金额为 $amount';
  }

  @override
  String get buyNetworkFee => '网络手续费';

  @override
  String get buyPartnerNote => '正式版中，将由持牌合作方处理付款并发放币。';

  @override
  String get buyPayTo => '收款方';

  @override
  String get buyPaymentCard => '卡';

  @override
  String buyProviderFee(Object pct) {
    return '服务商手续费 $pct%';
  }

  @override
  String get buyRate => '汇率';

  @override
  String buyRefreshIn(Object sec) {
    return '$sec 秒后刷新汇率';
  }

  @override
  String get buySuccessTitle => '购买已完成';

  @override
  String get buyTitle => '购买';

  @override
  String get buyTotal => '应付金额';

  @override
  String buyYouGet(Object amount, Object symbol) {
    return '您将获得 ≈ $amount $symbol';
  }

  @override
  String get buyYouPay => '您支付';

  @override
  String get changePinCurrent => '输入当前 PIN 码';

  @override
  String get changePinDone => 'PIN 码已修改';

  @override
  String get changePinNew => '新 PIN 码';

  @override
  String get changePinTitle => '修改 PIN 码';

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
  String get commonBack => '返回';

  @override
  String get commonCancel => '取消';

  @override
  String get commonClose => '关闭';

  @override
  String get commonConnecting => 'Connecting…';

  @override
  String get commonContinue => '继续';

  @override
  String get commonCopy => '复制';

  @override
  String get commonEdit => '编辑';

  @override
  String get commonLoading => '加载中…';

  @override
  String get commonRetry => '重试';

  @override
  String get commonSave => '保存';

  @override
  String get commonShare => '分享';

  @override
  String get commonSoon => '即将推出';

  @override
  String get commonTestnetBanner => '测试网络 · 代币无实际价值';

  @override
  String get commonUsePin => '使用 PIN 码';

  @override
  String get confirmAction => 'You are signing';

  @override
  String get confirmActionCoin => 'A coin transfer';

  @override
  String confirmActionToken(Object contract) {
    return 'A token transfer: transfer() on contract $contract. It gives nobody permission to spend your tokens.';
  }

  @override
  String get confirmActivation => '收款地址尚未激活——网络将收取激活费。';

  @override
  String get confirmAsset => '资产';

  @override
  String get confirmConfirm => '确认';

  @override
  String confirmEnergy(Object energy) {
    return '能量：约 $energy';
  }

  @override
  String get confirmFee => '网络手续费（估算）';

  @override
  String get confirmLookalikeCheck => '我已完整核对地址';

  @override
  String confirmLookalikeText(Object known) {
    return '诈骗者会伪造首尾字符相同的地址。请完整核对地址。之前的收款人：$known';
  }

  @override
  String get confirmLookalikeTitle => '地址与您之前的收款人相似，但并不相同';

  @override
  String get confirmNetwork => '网络';

  @override
  String get confirmSelfSend => '您正在发送到自己的地址，只会扣除手续费。';

  @override
  String get confirmTitle => '确认';

  @override
  String get confirmTo => '收款人';

  @override
  String get confirmTotal => '合计';

  @override
  String confirmUnresolved(Object amount, Object to) {
    return 'An earlier transfer of $amount to $to got no answer from the network. It may still go through. Sending again could pay twice.';
  }

  @override
  String get confirmUnresolvedCheck =>
      'I understand and want to send another transfer';

  @override
  String get contactsAdd => '添加联系人';

  @override
  String get contactsAddress => '地址';

  @override
  String get contactsDelete => '删除联系人';

  @override
  String get contactsDeleted => '联系人已删除';

  @override
  String get contactsEditTitle => '联系人';

  @override
  String get contactsEmpty => '保存常用的收款地址，无需重复输入';

  @override
  String get contactsName => '名称';

  @override
  String get contactsNamePlaceholder => '例如：小王';

  @override
  String get contactsNetwork => '网络';

  @override
  String get contactsNewTitle => '新联系人';

  @override
  String get contactsSaveRecipient => '保存到地址簿';

  @override
  String get contactsSaved => '联系人已保存';

  @override
  String get contactsTitle => '地址簿';

  @override
  String get copied => 'Copied';

  @override
  String get createWarningC1 => '如果我丢失助记词，没有人能恢复我的资产';

  @override
  String get createWarningC2 => '任何知道助记词的人都能拿走我的全部资产';

  @override
  String get createWarningC3 => '客服永远不会向我索要助记词';

  @override
  String get createWarningShow => '显示助记词';

  @override
  String get createWarningTitle => '接下来将显示您的助记词';

  @override
  String get currencyAED => '阿联酋迪拉姆';

  @override
  String get currencyCNY => '人民币';

  @override
  String get currencyEUR => '欧元';

  @override
  String get currencyKZT => '哈萨克斯坦坚戈';

  @override
  String get currencyUSD => '美元';

  @override
  String get demoBanner => '演示余额 · 不上链';

  @override
  String get demoCreditedNote => '演示模式：币已计入演示余额。没有真实付款，也没有链上交易。';

  @override
  String get demoDebitedNote => '演示模式：币已从演示余额中扣除。没有真实付款，也没有链上交易。';

  @override
  String get demoEmptyText => '点击“购买”买入币，会立即显示在演示余额中，然后可以转到第二部手机。';

  @override
  String get demoEmptyTitle => '钱包为空';

  @override
  String get demoLabel => 'Demo';

  @override
  String get demoPaymentNotProcessed => '演示：不会进行实际付款';

  @override
  String demoReceived(Object amount, Object symbol) {
    return '已收到 $amount $symbol';
  }

  @override
  String get demoReference => '演示订单号';

  @override
  String get demoShort => '演示';

  @override
  String get demoSuccessNote => '演示：未进行付款，也未到账任何币。正式版将由持牌合作方处理交易。';

  @override
  String get demoSwapBadge => '演示：兑换在演示余额中进行';

  @override
  String get demoSwapNote => '演示模式：兑换在演示余额中完成，没有真实交易，也没有链上交易。';

  @override
  String get errorsGeneric => '出了点问题，请重试。';

  @override
  String get errorsNetwork => 'No connection. Check the network and try again.';

  @override
  String get errorsNoSecureRandom => '此设备没有安全的随机数生成器，无法创建钱包。';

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
  String get historyAll => '全部';

  @override
  String get historyAllAssets => '全部资产';

  @override
  String get historyBuy => '购买';

  @override
  String get historyEmpty => '暂无交易';

  @override
  String get historyFilterIn => '收入';

  @override
  String get historyFilterOut => '支出';

  @override
  String get historyFilterRamp => '买卖';

  @override
  String get historyFilterSwap => '兑换';

  @override
  String get historyLoadError => '无法加载记录，下拉重试。';

  @override
  String get historyLoadFailed => '记录加载失败。请检查网络后重试。';

  @override
  String get historyLocalPending =>
      'Sent from this phone, waiting for the network';

  @override
  String historyPartialError(Object assets) {
    return '无法加载以下资产的记录：$assets';
  }

  @override
  String get historyReceived => '已接收';

  @override
  String get historySelf => '转给自己';

  @override
  String get historySell => '出售';

  @override
  String get historySent => '已发送';

  @override
  String get historyShowHidden => '显示隐藏项';

  @override
  String get historyStatusConfirmed => '已完成';

  @override
  String get historyStatusFailed => '失败';

  @override
  String get historyStatusPending => '处理中';

  @override
  String get historySwap => '兑换';

  @override
  String get historyTitle => '交易记录';

  @override
  String get historyToday => '今天';

  @override
  String get historyYesterday => '昨天';

  @override
  String get home24h => '24 小时';

  @override
  String get homeAll => '全部';

  @override
  String get homeAssets => '资产';

  @override
  String homeBalanceOf(Object symbol) {
    return '$symbol 余额';
  }

  @override
  String get homeBuy => '购买';

  @override
  String homeChange24h(Object change) {
    return '$change in 24h';
  }

  @override
  String get homeChartDemo => '演示价格：CoinGecko 不可用，图表为模拟数据';

  @override
  String get homeChartEmpty => '购买资产后即可查看图表';

  @override
  String get homeChartError => '图表加载失败，点击重试。';

  @override
  String get homeDemoWallet => '演示余额';

  @override
  String get homeEmptyText => '钱包为空。可从下方水龙头领取免费测试币——它们没有实际价值。';

  @override
  String get homeEmptyTitle => '获取测试币';

  @override
  String get homeEstimate => '按主网价格估算';

  @override
  String get homeHideBalance => '隐藏余额';

  @override
  String get homeLastKnown => 'Last known amount, not updated';

  @override
  String get homeNoActivity => '暂无活动';

  @override
  String get homeNoPrices => '汇率不可用，不显示法币金额';

  @override
  String get homeOffline => '网络连接失败，显示最近的数据';

  @override
  String get homeOfflineNoData => '网络连接失败，下拉重试。';

  @override
  String get homeOfflineShort => '离线';

  @override
  String get homePeriod1D => '24小时内';

  @override
  String get homePeriod1M => '本月';

  @override
  String get homePeriod1W => '本周';

  @override
  String get homePeriod1Y => '今年';

  @override
  String get homePortfolio => '投资组合价值';

  @override
  String homePriceAt(Object time) {
    return '汇率时间 $time';
  }

  @override
  String homePriceOf(Object symbol) {
    return '$symbol 价格';
  }

  @override
  String get homeRange1D => '24小时';

  @override
  String get homeRange1M => '月';

  @override
  String get homeRange1W => '周';

  @override
  String get homeRange1Y => '年';

  @override
  String get homeReceive => '接收';

  @override
  String get homeRecent => '最近活动';

  @override
  String get homeSeeAll => '全部';

  @override
  String get homeSell => '出售';

  @override
  String get homeSend => '发送';

  @override
  String get homeShowBalance => '显示余额';

  @override
  String get homeSwap => '兑换';

  @override
  String get homeTestnetWallet => '测试网';

  @override
  String get homeToggleHidden => '隐藏或显示金额';

  @override
  String get homeTotalBalance => '总余额';

  @override
  String get homeWalletName => '主钱包';

  @override
  String get importErrorChecksum => '助记词校验失败，请检查单词顺序。';

  @override
  String importErrorCount(Object n) {
    return '需要 12 或 24 个单词，当前：$n';
  }

  @override
  String importErrorWord(Object n) {
    return '第 $n 个单词不在词表中';
  }

  @override
  String get importModeCells => '逐词输入';

  @override
  String get importModeText => '整段输入';

  @override
  String get importPlaceholder => '单词1 单词2 单词3 …';

  @override
  String get importSubtitle => '请输入 12 或 24 个单词的助记词。';

  @override
  String get importTitle => '恢复钱包';

  @override
  String importWordN(Object n) {
    return '第 $n 个单词';
  }

  @override
  String get importWords12 => '12 个单词';

  @override
  String get importWords24 => '24 个单词';

  @override
  String get integrationsNameBankPayments => '银行支付';

  @override
  String get integrationsNameFxRates => '汇率';

  @override
  String get integrationsNameMerchantQr => '商户扫码支付';

  @override
  String get integrationsNameOffRamp => '出售加密货币并提现到卡或账户';

  @override
  String get integrationsNameOnRamp => '法币购买加密货币';

  @override
  String get integrationsNamePush => '推送通知';

  @override
  String get integrationsNameSwap => '加密货币兑换';

  @override
  String get integrationsNameWalletPay => '通过支付服务商使用 Apple Pay 和 Google Pay';

  @override
  String get integrationsNeedsPartner => '此功能需要持牌合作方。接入之前该操作不可用，也不会扣款。';

  @override
  String get integrationsNeedsSetup => '此功能尚未配置，可在 DEMO 模式下体验。';

  @override
  String get integrationsNotConfiguredTitle => '尚未接入';

  @override
  String get integrationsOpenModes => '运行模式';

  @override
  String get languageSystem => 'System language';

  @override
  String get legalPrivacyTitle => '隐私政策';

  @override
  String get legalStub => '这是演示版本。法律文件将在正式版中提供。';

  @override
  String get legalTermsTitle => '使用条款';

  @override
  String get lockWalletNow => 'Lock wallet now';

  @override
  String get modeBlocked => '已锁定';

  @override
  String get modeBlockerBackend => '后端 API（MONVEX_API_URL）';

  @override
  String get modeBlockerBundleId => '公司正式的 Bundle ID / 包名';

  @override
  String get modeBlockerKeyProtection => '使用绑定设备生物识别的密钥加密助记词';

  @override
  String get modeBlockerLegal => '法律意见书和牌照';

  @override
  String get modeBlockerLicensedPartners => '与持牌合作方签订法币业务合同';

  @override
  String get modeBlockerMainnetConfig => '主网配置和可靠的 RPC 服务商';

  @override
  String get modeBlockerSecurityAudit => '外部安全审计';

  @override
  String get modeBlockersTitle => 'PRODUCTION 所需条件';

  @override
  String get modeConfirmText => '界面将刷新。钱包和助记词会保留。';

  @override
  String modeConfirmTitle(Object mode) {
    return '切换到 $mode？';
  }

  @override
  String get modeCurrent => '当前';

  @override
  String get modeDescDEMO => '本设备上的演示余额。买入、卖出和兑换均为模拟，不使用区块链。';

  @override
  String get modeDescPRODUCTION => '主网和真实资金。在满足以下条件之前处于锁定状态。';

  @override
  String get modeDescTESTNET =>
      '在 Sepolia、Nile 和 Testnet4 测试网络上的真实交易。代币没有价值。买入和兑换尚未接入。';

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
  String get modeSimulatorNote => '在演示页面中每部手机有独立存储。模式在此处选择，而不是由页面地址决定。';

  @override
  String get modeSubtitle => '模式决定应用处理哪种资金。所有模式下助记词和地址都相同。';

  @override
  String get modeSwitch => '切换';

  @override
  String modeSwitched(Object mode) {
    return '模式：$mode';
  }

  @override
  String get modeTitle => '运行模式';

  @override
  String get notificationsAccount => 'MONVEX account';

  @override
  String notificationsBuy(Object amount) {
    return '已购买 $amount';
  }

  @override
  String get notificationsClear => '清空';

  @override
  String get notificationsDevice => 'On this device';

  @override
  String get notificationsEmpty => '收款、转账和兑换将显示在这里';

  @override
  String notificationsFailed(Object amount) {
    return '$amount 转账失败';
  }

  @override
  String notificationsIn(Object amount) {
    return '已收到 $amount';
  }

  @override
  String get notificationsMarkAll => 'Mark all as read';

  @override
  String notificationsOut(Object amount) {
    return '已发送 $amount';
  }

  @override
  String notificationsReceived(Object amount, Object symbol) {
    return '已收到 $amount $symbol';
  }

  @override
  String notificationsSell(Object amount) {
    return '已出售 $amount';
  }

  @override
  String get notificationsSignIn =>
      'Sign in to a MONVEX account to also get notifications from the server.';

  @override
  String notificationsSwap(Object from, Object to) {
    return '兑换 $from → $to';
  }

  @override
  String get notificationsTitle => '通知';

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
    return '金额，$symbol';
  }

  @override
  String get payChangeAmount => '修改金额';

  @override
  String get payClear => '清除';

  @override
  String get payCopyLink => '复制链接';

  @override
  String get payCreateRequest => '生成二维码';

  @override
  String get payFromQr => '信息来自付款请求。发送前请核对地址和金额。';

  @override
  String get payInvalid => '无法识别地址或付款链接';

  @override
  String get payLinkCopied => '付款链接已复制';

  @override
  String get payManualLabel => '付款链接或地址';

  @override
  String get payRequestAmount => '请求金额';

  @override
  String get payRequestExpired => 'This payment request is no longer open.';

  @override
  String payRequestFrom(Object name) {
    return 'Payment request: $name';
  }

  @override
  String get payRequestLabel => '付款请求';

  @override
  String payRequestModeMismatch(Object mode) {
    return 'This payment request was created in $mode mode. Switch to that mode to pay it.';
  }

  @override
  String get payScanHint => '将相机对准地址或收款二维码';

  @override
  String get payScanTitle => '扫码支付';

  @override
  String get payWebHint => '在电脑上更方便粘贴链接：在另一部手机上打开“收款”→“请求金额”→“复制链接”。';

  @override
  String get payWrongNetwork =>
      'This address or link is for another network (for example a main network). Only Sepolia, Nile and Testnet4 are supported.';

  @override
  String get pickerChooseNetwork => '选择网络';

  @override
  String pickerNetworks(Object count) {
    return '$count 个网络';
  }

  @override
  String get pinConfirmSubtitle => '请再次输入相同的 PIN 码';

  @override
  String get pinConfirmTitle => '再次输入 PIN 码';

  @override
  String get pinCreateFailed => '无法保存钱包，请重新开始。';

  @override
  String get pinCreating => '正在创建钱包…';

  @override
  String get pinDelete => '删除';

  @override
  String get pinEnterTitle => '请输入 PIN 码';

  @override
  String pinLocked(Object time) {
    return '尝试次数过多，请在 $time 后重试';
  }

  @override
  String get pinMismatch => '两次输入的 PIN 码不一致，请重试。';

  @override
  String get pinSetSubtitle => '6 位数字，用于解锁和确认';

  @override
  String get pinSetTitle => '设置 PIN 码';

  @override
  String get pinUseBiometrics => '使用生物识别';

  @override
  String get pinWeak => 'PIN 码过于简单，请勿使用重复或连续的数字。';

  @override
  String pinWrong(Object n) {
    return 'PIN 码错误。锁定前剩余次数：$n';
  }

  @override
  String get portfolioChange => '24h change';

  @override
  String get portfolioEmpty => 'No assets yet';

  @override
  String get pricesDemoNote => 'Demo prices, not market data';

  @override
  String get receiveCopied => '地址已复制';

  @override
  String receiveNetworkOnly(Object network) {
    return 'Network: $network';
  }

  @override
  String get receivePickTitle => '接收哪种资产？';

  @override
  String get receiveQrLabel => '地址二维码';

  @override
  String receiveTitle(Object symbol) {
    return '接收 $symbol';
  }

  @override
  String get receiveUsdtWarning => '这是 TRON 网络地址。请勿从以太坊发送 USDT 到这里。';

  @override
  String receiveWarning(Object asset, Object network) {
    return '此地址仅接收 $network 上的 $asset。其他网络的币可能会丢失。';
  }

  @override
  String get receiveYourAddress => '您的地址';

  @override
  String get resetConfirm => '删除钱包';

  @override
  String get resetForgotText => 'PIN 码无法找回。请从此手机删除钱包，再用助记词恢复——您的资产不会受影响。';

  @override
  String get resetForgotTitle => '忘记 PIN 码？';

  @override
  String get resetPinReason => '确认删除钱包';

  @override
  String get resetText => '钱包将从此手机中删除，只能通过助记词恢复。';

  @override
  String get resetTitle => '删除钱包';

  @override
  String resetTypeWord(Object word) {
    return '输入 $word 以确认';
  }

  @override
  String get resetWarning => '没有助记词，您将永久失去资产访问权。';

  @override
  String get resultDone => '完成';

  @override
  String get resultError => '发送失败';

  @override
  String get resultErrorsKey => '无法读取钱包密钥。';

  @override
  String get resultErrorsNetwork => '网络连接失败，交易未发送。';

  @override
  String get resultErrorsRejected => '网络拒绝了该交易。';

  @override
  String resultErrorsRejectedWith(Object message) {
    return '网络拒绝了该交易：$message';
  }

  @override
  String get resultErrorsTampered => '节点返回的交易与您的不符，已取消签名。';

  @override
  String get resultOpenExplorer => '在浏览器中查看';

  @override
  String get resultPendingNote => '该交易将以“处理中”状态显示在记录中。';

  @override
  String get resultRetry => '重试';

  @override
  String get resultSending => '发送中…';

  @override
  String get resultSent => '已发送';

  @override
  String get resultUnknown => 'No answer from the network';

  @override
  String get resultUnknownHistory => 'Open history';

  @override
  String get resultUnknownText =>
      'The transfer was signed and handed over, but the network did not reply. It may still go through. Do not send it again yet: MONVEX keeps checking and shows the result in History.';

  @override
  String get scanAllow => '允许使用相机';

  @override
  String get scanHint => '将相机对准地址二维码';

  @override
  String get scanPermission => '需要相机权限才能扫描地址。';

  @override
  String get scanTitle => '扫描二维码';

  @override
  String get scanUnsupported =>
      'This QR code uses a format MONVEX does not support, such as a token contract call.';

  @override
  String get securityActiveNow => '当前活跃';

  @override
  String get securityActivity => '活动';

  @override
  String get securityBiometricNote =>
      'The operating system releases the wallet key only after your fingerprint or face matches. Adding a new fingerprint or face turns this off until you enter the PIN again.';

  @override
  String get securityBrowser => '浏览器';

  @override
  String get securityCheckAutoLock => '1 分钟内自动锁定';

  @override
  String get securityCheckBio => '生物识别登录';

  @override
  String get securityCheckBioNA => '此设备不支持生物识别';

  @override
  String get securityCheckHide => '启动时隐藏余额';

  @override
  String get securityCheckPin => '已设置 PIN 码';

  @override
  String securityDemoPhone(Object id) {
    return '手机 $id';
  }

  @override
  String get securityDevices => '设备';

  @override
  String get securityEventBioOff => '已关闭生物识别';

  @override
  String get securityEventBioOn => '已开启生物识别';

  @override
  String get securityEventCreated => '钱包已创建';

  @override
  String get securityEventPinChanged => 'PIN 已更改';

  @override
  String get securityEventPinFailed => 'PIN 错误';

  @override
  String get securityEventSeedViewed => '查看了助记词';

  @override
  String get securityEventUnlockBio => '使用生物识别解锁';

  @override
  String get securityEventUnlockPin => '使用 PIN 解锁';

  @override
  String get securityHideOnStart => '启动时隐藏余额';

  @override
  String get securityLevel => '保护级别';

  @override
  String get securityLevelHigh => '高';

  @override
  String get securityLevelLow => '低';

  @override
  String get securityLevelMedium => '中';

  @override
  String get securityLogin => '登录';

  @override
  String get securityNoActivity => '暂无事件';

  @override
  String get securityPrivacy => '隐私';

  @override
  String get securityRecovery => '恢复';

  @override
  String get securityRowHint => 'PIN、生物识别、设备';

  @override
  String get securityScreenshotText => '请删除截图。任何看到它的人都能拿走您的资产。请只把助记词写在纸上。';

  @override
  String get securityScreenshotTitle => '检测到截屏';

  @override
  String get securityScreenshots => '截屏保护';

  @override
  String get securityScreenshotsValue => '助记词页面';

  @override
  String get securityThisDevice => '本设备';

  @override
  String get securityTitle => '安全';

  @override
  String get seedDone => '我已抄写';

  @override
  String get seedInstructions => '请按顺序将单词抄写在纸上。不要拍照，也不要存在备忘录里。';

  @override
  String get seedNoPhoto => '切勿向任何人展示助记词。此页面禁止截屏。';

  @override
  String get seedRegenerated => '这是新的助记词，之前的已失效，请抄写这一组。';

  @override
  String get seedReveal => '显示';

  @override
  String get seedTitle => '助记词';

  @override
  String get sellAuthReason => '确认演示出售';

  @override
  String get sellCard => '收款卡号';

  @override
  String get sellCardHint => '卡号仅在设备上校验，不会被保存';

  @override
  String get sellCardInvalid => '请检查卡号';

  @override
  String get sellEnterAmount => '输入金额以查看报价';

  @override
  String get sellReceiveIn => '收款币种';

  @override
  String get sellSell => '出售';

  @override
  String get sellSuccessTitle => '出售订单已创建';

  @override
  String get sellTitle => '出售';

  @override
  String sellYouGet(Object amount) {
    return '您将收到 ≈ $amount';
  }

  @override
  String get sellYouSell => '您出售';

  @override
  String get sendAmount => '金额';

  @override
  String sendAuthReason(Object amount) {
    return '确认发送 $amount';
  }

  @override
  String get sendAvailable => '可用';

  @override
  String get sendBtcReceiveOnly =>
      'Sending BTC is not available yet. You can receive Testnet4 BTC.';

  @override
  String sendContactMatch(Object name) {
    return '联系人：$name';
  }

  @override
  String get sendErrorsAddressChecksum => '地址有误：校验和不匹配';

  @override
  String get sendErrorsAddressFormat => '这不像是该网络的地址';

  @override
  String sendErrorsAddressNetwork(Object network) {
    return '这是其他网络的地址，需要 $network 地址';
  }

  @override
  String get sendErrorsAmountFormat => '金额无效';

  @override
  String get sendErrorsAmountZero => '金额必须大于零';

  @override
  String get sendErrorsInsufficientFunds => '余额不足';

  @override
  String get sendErrorsInsufficientWithFee => '余额不足以支付网络手续费';

  @override
  String sendErrorsNeedFeeCoin(Object amount, Object symbol) {
    return '还需约 $amount $symbol 支付网络手续费';
  }

  @override
  String get sendFeeEstimate => '网络手续费';

  @override
  String get sendFeeUnavailable => '无法估算手续费';

  @override
  String get sendMax => '最大';

  @override
  String sendNetwork(Object network) {
    return '网络：$network';
  }

  @override
  String get sendNetworkSelect => '网络';

  @override
  String get sendNotInMode => 'This asset can\'t be sent in the current mode.';

  @override
  String get sendPaste => '粘贴';

  @override
  String get sendPickTitle => '发送哪种资产？';

  @override
  String get sendRecipient => '收款地址';

  @override
  String get sendScan => '扫描二维码';

  @override
  String sendTitle(Object symbol) {
    return '发送 $symbol';
  }

  @override
  String get sendToggleCurrency => '切换法币或币种输入';

  @override
  String get settingsAbout => '关于';

  @override
  String get settingsAccountHint => 'Notifications and transfer tracking';

  @override
  String get settingsAutoLock => '自动锁定';

  @override
  String get settingsBiometrics => '生物识别';

  @override
  String get settingsBiometricsUnavailable => '不可用';

  @override
  String get settingsChangePin => '修改 PIN 码';

  @override
  String get settingsCurrency => '货币';

  @override
  String get settingsDeleteWallet => '删除钱包';

  @override
  String get settingsGeneral => '通用';

  @override
  String get settingsLanguage => '语言';

  @override
  String get settingsLegacyNote =>
      'Wallets from the previous MONVEX app are restored with the recovery phrase; addresses stay the same.';

  @override
  String settingsLockMin(Object n) {
    return '$n 分钟';
  }

  @override
  String get settingsLockNow => '立即';

  @override
  String get settingsMode => '运行模式';

  @override
  String get settingsNetwork => '网络';

  @override
  String get settingsNetworkDemo => '演示账本';

  @override
  String get settingsNetworkTest => '测试网';

  @override
  String get settingsNotifications => '转账通知';

  @override
  String get settingsPayments => '支付';

  @override
  String get settingsProfile => 'Profile and account';

  @override
  String get settingsRestartOk => '重新启动';

  @override
  String get settingsRestartText => '需要重启应用以更改文字方向。';

  @override
  String get settingsRestartTitle => '应用将重新启动';

  @override
  String get settingsSecurity => '安全';

  @override
  String get settingsShowSeed => '显示助记词';

  @override
  String get settingsTheme => '主题';

  @override
  String get settingsThemeDark => '深色';

  @override
  String get settingsThemeLight => '浅色';

  @override
  String get settingsThemeSystem => '跟随系统';

  @override
  String get settingsTitle => '设置';

  @override
  String get showSeedAck => '我了解风险';

  @override
  String get showSeedAuthReason => '输入 PIN 码以查看助记词';

  @override
  String get showSeedShow => '显示助记词';

  @override
  String get showSeedTitle => '助记词';

  @override
  String get showSeedWarningText => '任何看到助记词的人都能完全控制您的资产。客服永远不会索要它。';

  @override
  String get showSeedWarningTitle => '请确保周围没有人';

  @override
  String get swapAmount => '数量';

  @override
  String get swapAuthReason => '确认兑换';

  @override
  String swapFee(Object pct) {
    return '兑换手续费 $pct%';
  }

  @override
  String get swapFlip => '交换方向';

  @override
  String get swapFrom => '支付';

  @override
  String get swapRate => '汇率';

  @override
  String get swapSubmit => '兑换';

  @override
  String get swapSuccessTitle => '兑换完成';

  @override
  String get swapTitle => '兑换';

  @override
  String get swapTo => '获得';

  @override
  String get swapTooSmall => '金额太小，无法兑换';

  @override
  String get swapYouGet => '您将获得';

  @override
  String get tabsAnalytics => '分析';

  @override
  String get tabsHistory => '记录';

  @override
  String get tabsPortfolio => 'Portfolio';

  @override
  String get tabsSettings => '设置';

  @override
  String get tabsWallet => '钱包';

  @override
  String get testnetLabel => 'Testnet';

  @override
  String get txAmount => '金额';

  @override
  String txConfirmations(Object n, Object total) {
    return 'Confirmations: $n of $total';
  }

  @override
  String get txDate => '日期';

  @override
  String get txDemoHash => '演示哈希：该交易不存在于区块链上。';

  @override
  String get txFee => '手续费';

  @override
  String get txFrom => '发送方';

  @override
  String get txHash => '交易哈希';

  @override
  String get txHashCopied => '哈希已复制';

  @override
  String get txNetwork => '网络';

  @override
  String get txOpenExplorer => '在浏览器中查看';

  @override
  String get txSimulated => 'Simulated';

  @override
  String get txStatus => '状态';

  @override
  String get txStepConfirmed => 'Confirmed by the network';

  @override
  String get txStepFailed => 'The network rejected the transaction';

  @override
  String get txStepIncluded => 'Included in a block';

  @override
  String get txStepSent => 'Sent to the network';

  @override
  String get txTitle => '交易详情';

  @override
  String get txTo => '接收方';

  @override
  String txTracked(Object status) {
    return 'MONVEX tracking: $status';
  }

  @override
  String get txType => '类型';

  @override
  String get txUncertain => 'Checking whether the network received it';

  @override
  String unlockBioPrompt(Object app) {
    return '解锁 $app';
  }

  @override
  String get unlockBiometricFailed =>
      'Biometrics didn\'t work. Enter your PIN.';

  @override
  String get unlockForgot => '忘记 PIN 码？';

  @override
  String get unlockTitle => '请输入 PIN 码';

  @override
  String get verifyBackToPhrase => '再次查看助记词';

  @override
  String get verifySubtitle => '请选择正确的单词。如果选错，我们会生成新的助记词，您需要重新抄写。';

  @override
  String get verifyTitle => '验证助记词';

  @override
  String verifyWordN(Object n) {
    return '第 $n 个单词';
  }

  @override
  String get verifyWrong => '单词错误，请检查您的记录。';

  @override
  String get verifyWrongRestart => '单词错误。为了安全，我们将生成新的助记词，请重新抄写。';

  @override
  String get walletErrorStorage =>
      'Couldn\'t read the secure storage of this device.';

  @override
  String get welcomeCreate => '创建钱包';

  @override
  String get welcomeImport => '我已有钱包';

  @override
  String get welcomeSubtitle => '您的私钥，您的资产。';

  @override
  String get welcomeTerms => '继续即表示您同意';

  @override
  String get welcomeTermsLink => '使用条款';
}
