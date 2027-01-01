// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Rete';

  @override
  String appVersionLabel(String appName, String version) {
    return '$appName v$version';
  }

  @override
  String get login => '登录';

  @override
  String get register => '注册';

  @override
  String get forgotPassword => '忘记密码？';

  @override
  String get password => '密码';

  @override
  String get loginPageTitle => '登录';

  @override
  String get loginTagline => '日积跬步，以至千里。';

  @override
  String get loginOr => '或';

  @override
  String get loginBrowseDiscovery => '浏览公开卡组';

  @override
  String get registerPageTitle => '创建账号';

  @override
  String get registerPageSubtitle => '从一组卡片开始，让知识记得更久';

  @override
  String get email => '邮箱';

  @override
  String get confirmPassword => '确认密码';

  @override
  String get pleaseFillAllFields => '请填写完整信息';

  @override
  String get passwordNotMatch => '两次密码输入不一致';

  @override
  String get usernameContainsSpaces => '用户名不能包含空白字符';

  @override
  String get usernameContainsAt => '用户名不能包含 @';

  @override
  String get usernameOrEmail => '用户名或邮箱';

  @override
  String get verifyEmailUsernameTaken => '在你打开链接前，该用户名已被他人使用。请重新注册。';

  @override
  String get verifyEmailAccountExists => '该邮箱已有账号。请直接登录，或在登录页使用“忘记密码？”。';

  @override
  String get usernameLengthInvalid => '用户名须为 2 到 32 个字符';

  @override
  String get passwordTooShort => '密码至少需要 8 个字符';

  @override
  String get passwordContainsSpaces => '密码不能包含空白字符';

  @override
  String get passwordTooLong => '密码最多 64 个字符';

  @override
  String get passwordTooManyBytes => '密码占用的字节数过多，请缩短密码';

  @override
  String get registerSuccess => '注册成功';

  @override
  String get loginSuccess => '登录成功';

  @override
  String get loginFailed => '登录失败';

  @override
  String get backToLogin => '返回登录';

  @override
  String get resetPassword => '重置密码';

  @override
  String get resetPasswordSent => '如果该邮箱已注册，密码重置邮件已发送。';

  @override
  String get home => '首页';

  @override
  String get decks => '卡组';

  @override
  String get deckListSubtitle => '你的学习卡组';

  @override
  String get profile => '我的';

  @override
  String get noDecksAvailable => '暂无卡组';

  @override
  String get retry => '重试';

  @override
  String get words => '单词';

  @override
  String get progress => '进度';

  @override
  String get cards => '卡片';

  @override
  String get newCards => '新卡片';

  @override
  String get reviewedToday => '今日复习';

  @override
  String get review => '复习';

  @override
  String get facts => '卡片';

  @override
  String openDeck(String deckName) {
    return '打开卡组：$deckName';
  }

  @override
  String get logout => '退出登录';

  @override
  String get logoutConfirmTitle => '退出登录';

  @override
  String get logoutConfirmMessage => '确定要退出登录吗？';

  @override
  String get cancel => '取消';

  @override
  String get changeLanguage => '更改语言';

  @override
  String get languageJapanese => '日本語';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageChinese => '简体中文';

  @override
  String get languageJapaneseShort => '日';

  @override
  String get languageEnglishShort => 'EN';

  @override
  String get languageChineseShort => '中';

  @override
  String get changeTheme => '更改主题';

  @override
  String get themeDark => '深色';

  @override
  String get themeSepia => '浅色';

  @override
  String get totalCards => '总计';

  @override
  String get dueCards => '待复习';

  @override
  String get todaysDue => '待复习';

  @override
  String get noCardsInDeck => '卡组中没有卡片';

  @override
  String get startLearning => '开始学习';

  @override
  String get allCaughtUp => '全部完成！';

  @override
  String get noCardsForTagFilter => '该标签下暂无卡片';

  @override
  String noCardsForTagFilterNamed(String tagName) {
    return '标签「$tagName」下暂无卡片';
  }

  @override
  String get clearTagFilter => '清除筛选';

  @override
  String startLearningDeck(String deckName) {
    return '开始学习：$deckName';
  }

  @override
  String get showAnswer => '显示答案';

  @override
  String get hard => '困难';

  @override
  String get good => '一般';

  @override
  String get easy => '简单';

  @override
  String get backToDeck => '返回卡组';

  @override
  String get viewCards => '查看';

  @override
  String get learnButton => '学习';

  @override
  String get manage => '管理';

  @override
  String get createDeck => '创建卡组';

  @override
  String get createInputDeckName => '卡组名称';

  @override
  String get createInputDeckDescription => '简介';

  @override
  String get createInputDeckDescriptionHint => '简单介绍一下这个卡组';

  @override
  String get deckEditorDescriptionRequired => '请输入卡组简介';

  @override
  String get deckEditorFieldHint => '例如：英语';

  @override
  String get deckEditorFieldHintSecond => '例如：日语';

  @override
  String get deckEditorAddFieldTooltip => '添加列标题';

  @override
  String get deckEditorPreview => '预览';

  @override
  String get deckCreateAddField => '添加一列';

  @override
  String get deckEditorRemoveFieldTooltip => '移除此列标题';

  @override
  String get deckEditorNameRequired => '请输入卡组名称';

  @override
  String get deckEditorMinTwoFields => '请再添加一个列标题（至少需要两列）';

  @override
  String get deckEditorFieldNamesRequired => '请填写每个列标题';

  @override
  String get language => '语言';

  @override
  String get rate => '速率';

  @override
  String get cardsPerDay => '每日新卡数';

  @override
  String get discardChangesTitle => '放弃更改？';

  @override
  String get discardChangesConfirm => '放弃';

  @override
  String get keepEditing => '继续编辑';

  @override
  String get increase => '增加';

  @override
  String get decrease => '减少';

  @override
  String get slow => '慢';

  @override
  String get fast => '快';

  @override
  String get unidirectional => '单向';

  @override
  String get bidirectional => '双向';

  @override
  String get template => '模版';

  @override
  String get scaleHint => '点击刻度任意位置';

  @override
  String get noNetworkConnection => '网络连接不可用，请检查网络设置';

  @override
  String get reviewAgain => '再次复习';

  @override
  String get editDeck => '编辑卡组';

  @override
  String get editFact => '编辑卡片';

  @override
  String get hideCard => '隐藏卡片';

  @override
  String get dontShowAgain => '不再显示此提示';

  @override
  String get deleteCard => '删除卡片';

  @override
  String get deleteCardConfirm => '这张卡片将被删除。';

  @override
  String get deleteCardFailed => '无法删除卡片';

  @override
  String get deleteDeck => '删除卡组';

  @override
  String deleteDeckConfirm(String deckName) {
    return '「$deckName」及其所有卡片将被永久删除。';
  }

  @override
  String get noCardsInThisDeck => '这个卡组中没有卡片';

  @override
  String get save => '保存';

  @override
  String newCardEveryMinutes(int interval) {
    return '每 $interval 分钟安排一张新卡片';
  }

  @override
  String get addFact => '添加卡片';

  @override
  String get addFactAddRow => '添加一行';

  @override
  String get addFactRemoveRow => '删除该行';

  @override
  String get addFactFieldNameHint => '列名（可选）';

  @override
  String get addFactContentHint => '文本（若已添加媒体可留空）';

  @override
  String get factRubyReadingHint => '读音';

  @override
  String get factRubyMenuLabel => '注音';

  @override
  String factRubyReadingDialogTitle(String base) {
    return '$base的读音';
  }

  @override
  String get factRubyApply => '完成';

  @override
  String get addFactAttachImage => '图片';

  @override
  String get addFactAttachVideo => '视频';

  @override
  String get addFactAttachAudio => '音频';

  @override
  String get addFactClearAttachment => '清除';

  @override
  String get addFactAttachMediaTooltip => '添加图片、视频或音频；长按可移除。';

  @override
  String get addFactGalleryMediaTooltip => '从相册选择照片或视频；长按可移除。';

  @override
  String get addFactRecordAudioTooltip => '点击录音，再点一次保存；录音时长按可取消。';

  @override
  String get addFactStopRecordingTooltip => '结束录音并添加到此列';

  @override
  String get addFactRecordingTargetHint => '正在录音…';

  @override
  String get addFactMicPermissionDenied => '录音需要麦克风权限。';

  @override
  String get addFactRecordingFailed => '录音失败，请重试。';

  @override
  String get addFactSubmit => '保存卡片';

  @override
  String get addFactMarkVerified => '我已核对这张卡片的内容';

  @override
  String get addFactUploadFailed => '上传失败，请重试。';

  @override
  String addFactFileTooLarge(int maxMb) {
    return '文件过大（最大 $maxMb MB）。';
  }

  @override
  String get addFactEntryNeedsContent => '每行至少填写文字或添加一个媒体文件。';

  @override
  String get addFactFileTypeNotSupported => '不支持此文件类型。';

  @override
  String get addFactFileWrongSlot => '请选择与附件类型匹配的文件。';

  @override
  String get addFactFailed => '无法添加卡片';

  @override
  String get addFactSuccess => '已添加卡片';

  @override
  String get addFactSentToAuthor => '卡片已添加并发送给作者';

  @override
  String get addFactSavedUnsent => '卡片已添加，但暂未发送给作者，可在“贡献”中重试。';

  @override
  String get deckTagsSentToAuthor => '卡组标签已发送给作者';

  @override
  String get deckTagsSavedUnsent => '卡组标签已保存，但暂未发送给作者，可在“贡献”中重试。';

  @override
  String get factEditSavedUnsent => '修改已保存，但暂未发送给作者，可在“贡献”中重试。';

  @override
  String get deckDescriptionSentToAuthor => '描述建议已发送给作者';

  @override
  String get deckDescriptionSavedUnsent => '描述建议暂未发送给作者，可在“贡献”中重试。';

  @override
  String get deckDescriptionProposeHint => '建议更好的描述，将发送给作者审核';

  @override
  String get deckFieldNamesSentToAuthor => '列修改建议已发送给作者';

  @override
  String get deckFieldNamesSavedUnsent => '列修改建议暂未发送给作者，可在“贡献”中重试。';

  @override
  String addFactFieldFallback(int number) {
    return '第 $number 列';
  }

  @override
  String get addFactFieldShortLabel => '列';

  @override
  String get addFactPasteFromClipboard => '从剪贴板粘贴';

  @override
  String get cardAudioUnavailable => '音频不可用（文件无效或缺失）';

  @override
  String get font => '字体';

  @override
  String get audioAutoplay => '自动播放音频';

  @override
  String get audioAutoplayHint => '打开需要自动播放的列。出现新卡片或翻面时，其音频会自动播放。';

  @override
  String get audioAutoplayOrderHint => '如果屏幕上有多个，会依次播放。';

  @override
  String get deckFontSheetTitle => '字体与注音';

  @override
  String get deckFontMainSizeLabel => '正文字号';

  @override
  String get deckFontRubySizeLabel => '注音字号';

  @override
  String get deckFontPreviewCaption => '预览';

  @override
  String get deckFontTabFront => '正面';

  @override
  String get deckFontTabBack => '背面';

  @override
  String get tags => '标签';

  @override
  String get statistics => '统计';

  @override
  String get statisticsAllDecks => '全部卡组';

  @override
  String get statisticsDeckFilter => '卡组';

  @override
  String statisticsDeckCards(String deck) {
    return '“$deck”的卡片';
  }

  @override
  String statisticsRangeDays(int count) {
    return '$count 天';
  }

  @override
  String get statisticsPeriodReviews => '复习次数';

  @override
  String get statisticsTodayReviews => '今日';

  @override
  String get statisticsActiveDays => '活跃天数';

  @override
  String get statisticsDailyAverage => '日均';

  @override
  String get statisticsDailyActivity => '按日期';

  @override
  String get statisticsWeekdayDistribution => '按星期';

  @override
  String statisticsTimezoneNote(String timezone) {
    return '时区：$timezone';
  }

  @override
  String get statisticsLearning => '学习中';

  @override
  String get statisticsRemembered => '已记住';

  @override
  String get statisticsNoDecks => '创建卡组后即可查看统计。';

  @override
  String get statisticsNoActivity => '该时间段内暂无复习记录。';

  @override
  String get statisticsLoadFailed => '无法加载统计。';

  @override
  String get statisticsRefreshFailed => '更新失败，当前显示上次加载的数据。';

  @override
  String statisticsReviewsCount(int count) {
    return '$count 次复习';
  }

  @override
  String statisticsDailyChartSemantics(String details) {
    return '按日期统计的复习次数：$details';
  }

  @override
  String statisticsWeekdayChartSemantics(String details) {
    return '按星期统计的复习次数：$details';
  }

  @override
  String get tagLabel => '标签';

  @override
  String get createTag => '创建标签';

  @override
  String get editTag => '编辑标签';

  @override
  String get deleteTag => '删除标签';

  @override
  String get tagName => '标签名称';

  @override
  String get tagDescription => '描述（可选）';

  @override
  String get tagNameHint => '例如：语法、动词…';

  @override
  String get tagNameRequired => '请输入标签名称';

  @override
  String get tagCreated => '标签已创建';

  @override
  String get tagUpdated => '标签已更新';

  @override
  String get tagDeleted => '标签已删除';

  @override
  String get tagCreateFailed => '无法创建标签';

  @override
  String get tagUpdateFailed => '无法更新标签';

  @override
  String get tagDeleteFailed => '无法删除标签';

  @override
  String get tagAlreadyExists => '已存在同名标签';

  @override
  String get tagLimitReached => '最多只能创建 1000 个标签';

  @override
  String get noTags => '暂无标签';

  @override
  String get manageTags => '管理标签';

  @override
  String get tagPickerTitle => '选择标签';

  @override
  String get tagPickerSearchHint => '搜索标签…';

  @override
  String get tagPickerDone => '完成';

  @override
  String tagPickerNoMatch(String query) {
    return '没有匹配\"$query\"的标签';
  }

  @override
  String get tagPickerEmptyHint => '暂无标签，点击下方创建第一个';

  @override
  String get filterAll => '全部';

  @override
  String get studyTagFilterTitle => '按标签复习';

  @override
  String get tagFacts => '卡片';

  @override
  String get noFactsInTag => '该标签下还没有卡片';

  @override
  String get discoveryTab => '发现';

  @override
  String get discoverySearchHint => '搜索卡组、作者、标签';

  @override
  String get discoveryFilterLatest => '最新';

  @override
  String get discoveryFilterFavorites => '收藏';

  @override
  String get discoveryEmpty => '暂无公开卡组';

  @override
  String get discoveryOffline => '网络未连接，已下载的卡组仍可离线学习';

  @override
  String get discoveryFavoritesEmpty => '暂无收藏卡组';

  @override
  String get discoveryImport => '导入';

  @override
  String get discoveryImporting => '导入中…';

  @override
  String get offlineDownloading => '正在下载以便离线学习…';

  @override
  String get offlineDownloadFailed => '下载失败，点按重试';

  @override
  String get discoveryImported => '已导入';

  @override
  String get discoveryGoStudy => '去学习';

  @override
  String get discoveryImportSuccess => '已添加到你的卡组';

  @override
  String get discoveryFavorite => '收藏';

  @override
  String get shareDeckLink => '分享链接';

  @override
  String get deckLinkCopied => '链接已复制';

  @override
  String get discoveryUnfavorite => '取消收藏';

  @override
  String discoveryYearsAgo(int count) {
    return '$count年前更新';
  }

  @override
  String discoveryMonthsAgo(int count) {
    return '$count个月前更新';
  }

  @override
  String discoveryDaysAgo(int count) {
    return '$count天前更新';
  }

  @override
  String discoveryHoursAgo(int count) {
    return '$count小时前更新';
  }

  @override
  String get discoveryJustNow => '刚刚更新';

  @override
  String get discoveryDeckUnavailable => '已下架';

  @override
  String discoveryCardSemantics(String name, String factCount, String owner) {
    return '$name，$factCount，作者 $owner';
  }

  @override
  String get discoveryImportedBadgeSemantics => '已导入到我的卡组';

  @override
  String get discoveryUnavailableBadgeSemantics => '该卡组已下架';

  @override
  String discoveryLoginToAccessTab(String tabLabel) {
    return '登录后即可使用$tabLabel。';
  }

  @override
  String get deckOptionsTooltip => '卡组选项';

  @override
  String get discoveryNotFound => '卡组不存在或已下架';

  @override
  String get discoveryImportSelf => '不能导入自己的卡组';

  @override
  String get discoveryImportDuplicate => '该卡组已经导入过了';

  @override
  String get discoveryImportFailed => '导入失败，请重试';

  @override
  String get discoveryLoginToImport => '请登录后导入';

  @override
  String get discoveryLoginRequiredTitle => '你尚未登录';

  @override
  String get discoveryRetry => '重试';

  @override
  String get publishDeck => '发布卡组';

  @override
  String get publishDeckHint => '发布后，其他用户可在「发现」页浏览并导入你的卡组。';

  @override
  String get publishDeckAction => '发布';

  @override
  String get publishingDeck => '发布中…';

  @override
  String get publishDeckSuccess => '已发布！';

  @override
  String get publishDeckFailed => '发布失败，请重试';

  @override
  String get publishDeckAlreadyPublished => '已发布';

  @override
  String get publishDeckUpdate => '发布更新';

  @override
  String get errorUnknown => '发生意外错误';

  @override
  String get authInvalidCredentials => '用户名、邮箱或密码有误';

  @override
  String get authUsernameAlreadyExists => '用户名已被使用';

  @override
  String get authEmailAlreadyInUse => '邮箱已被注册';

  @override
  String get authSessionExpired => '登录已过期，请重新登录';

  @override
  String get authTokenRequired => '请登录后继续';

  @override
  String get authResetTokenInvalid => '重置链接无效或已过期';

  @override
  String get errorLoginFailed => '登录失败，请重试';

  @override
  String get errorRegisterFailed => '注册失败，请重试';

  @override
  String get errorPublishedDeckCannotDelete => '已发布的卡组不能删除';

  @override
  String get errorNoChangesToPublish => '没有需要发布的更改';

  @override
  String get errorSourceDeckNotImportable => '该卡组不支持导入';

  @override
  String get errorCannotImportImportedDeck => '不能重复导入同一卡组';

  @override
  String get errorSourceDeckNotPublished => '该卡组尚未发布';

  @override
  String get errorCannotModifyImportedDeck => '导入的卡组不能修改';

  @override
  String get discoveryDetailFields => '列名';

  @override
  String get discoveryDetailDescription => '简介';

  @override
  String discoveryDetailFactCount(int count) {
    return '$count张卡片';
  }

  @override
  String discoveryDetailImportCount(int count) {
    return '$count次导入';
  }

  @override
  String get imageLoadFailed => '加载失败';

  @override
  String get homeDailyGoal => '每日目标';

  @override
  String get homeLearningPath => '学习路径';

  @override
  String get homeToday => '今日';

  @override
  String get homeTodayFocus => '今日重点';

  @override
  String get homeTodayFocusText => '先完成一轮复习，再从学习笔记中添加新卡片。';

  @override
  String get apiUserNotFound => '用户不存在';

  @override
  String get apiInvalidRequestPayload => '请求无效，请重试';

  @override
  String get apiDeckNotFound => '卡组不存在';

  @override
  String get apiNotAuthorizedAccessDeck => '无权访问此卡组';

  @override
  String get apiNotAuthorizedModifyDeck => '无权修改此卡组';

  @override
  String get apiNotAuthorizedDeleteDeck => '无权删除此卡组';

  @override
  String get apiNotAuthorized => '无权执行此操作';

  @override
  String get apiServerRetrieveDeck => '无法加载卡组，请重试';

  @override
  String get apiServerParseDeck => '卡组数据异常，请重试';

  @override
  String get apiRegisterFieldsRequired => '请填写用户名、密码和邮箱';

  @override
  String get apiLoginFieldsRequired => '请输入用户名或邮箱，以及密码';

  @override
  String get apiServerCheckUsername => '无法验证用户名，请重试';

  @override
  String get apiServerCheckEmail => '无法验证邮箱，请重试';

  @override
  String get apiServerHashPassword => '无法处理密码，请重试';

  @override
  String get apiServerSerializeUser => '无法保存用户数据，请重试';

  @override
  String get apiServerCreateUser => '无法创建账户，请重试';

  @override
  String get apiServerRetrieveUser => '无法加载用户数据，请重试';

  @override
  String get apiServerParseUser => '用户数据异常，请重试';

  @override
  String get apiServerGenerateToken => '无法登录，请重试';

  @override
  String get apiServerLogout => '无法退出登录，请重试';

  @override
  String get apiEmailRequired => '请填写邮箱';

  @override
  String get apiEmailPasswordRequired => '请填写邮箱和密码';

  @override
  String get apiServerGenerateResetToken => '无法发送重置邮件，请重试';

  @override
  String get apiServerStoreResetToken => '无法处理重置请求，请重试';

  @override
  String get apiResetFieldsRequired => '请提供重置令牌和新密码';

  @override
  String get apiServerValidateResetToken => '无法验证重置链接，请重试';

  @override
  String get apiServerResetPassword => '无法重置密码，请重试';

  @override
  String get apiServerRetrieveProfile => '无法加载个人资料，请重试';

  @override
  String get apiDeckNameRequired => '请填写卡组名称';

  @override
  String get apiDeckFieldsRequired => '至少需要一个列名';

  @override
  String get apiDeckFieldNameEmpty => '列名不能为空';

  @override
  String get apiDeckRateRequired => '每日新卡数量须在 1 到 1000 之间';

  @override
  String get apiTagsOrTagIds => '请只填写标签名或标签 ID，不能同时填写';

  @override
  String get apiDeckDescriptionInvalidChars => '卡组描述包含无效字符';

  @override
  String get apiDeckDescriptionTooLong => '卡组描述最多 500 个字符';

  @override
  String get apiTagIdRequired => '请提供标签 ID';

  @override
  String get apiMaxTagsPerDeck => '卡组标签数量已达上限';

  @override
  String get apiTagNameRequired => '请填写标签名称';

  @override
  String get apiTagNameInvalidChars => '标签名称包含无效字符';

  @override
  String get apiTagNameTooLong => '标签名称过长（最多 50 个字符）';

  @override
  String get apiTagNotFound => '标签不存在';

  @override
  String get apiServerResolveDeckTags => '无法解析卡组标签，请重试';

  @override
  String get apiServerGenerateDeckId => '无法创建卡组，请重试';

  @override
  String get apiServerMarshalDeck => '无法保存卡组，请重试';

  @override
  String get apiServerCreateDeck => '无法创建卡组，请重试';

  @override
  String get apiServerPrepareDeckMedia => '无法准备媒体存储，请重试';

  @override
  String get apiDeckRateRange => '每日新卡数量须在 1 到 1000 之间';

  @override
  String get apiInvalidVisibility => '可见性设置无效';

  @override
  String get apiCannotChangeVisibilityAfterPublish => '发布后不能更改可见性';

  @override
  String get apiCannotChangeVisibilityImported => '导入的卡组不能更改可见性';

  @override
  String get apiCannotChangeFieldsImported => '导入的卡组不能更改列';

  @override
  String get apiCannotChangeNameImported => '导入的卡组不能更改名称';

  @override
  String get apiCannotChangeDescriptionImported => '导入的卡组不能更改描述';

  @override
  String get apiImportedDeckRateRequired => '更新导入卡组需要设置每日新卡数量';

  @override
  String get apiServerSerializeDeck => '无法保存卡组，请重试';

  @override
  String get apiServerLoadCards => '无法加载卡片，请重试';

  @override
  String get apiServerRescheduleCards => '无法重新安排卡片，请重试';

  @override
  String get apiServerUpdateDeckCards => '无法更新卡组，请重试';

  @override
  String get apiServerUpdateDeck => '无法更新卡组，请重试';

  @override
  String get apiServerLoadFactsDelete => '无法删除卡组，请重试';

  @override
  String get apiServerCleanupTags => '无法删除卡组，请重试';

  @override
  String get apiServerDeleteDeck => '无法删除卡组，请重试';

  @override
  String get apiServerRevokeMediaGrants => '无法删除卡组，请重试';

  @override
  String get apiServerRetrieveDecks => '无法加载卡组列表，请重试';

  @override
  String get apiServerRetrieveDeckData => '无法加载卡组，请重试';

  @override
  String get apiServerListCatalog => '无法加载目录，请重试';

  @override
  String get apiServerLoadCatalogDeck => '无法加载卡组详情，请重试';

  @override
  String get apiFirstPublishPublic => '首次发布需要设为公开';

  @override
  String get apiCannotPublishImported => '导入的卡组不能发布';

  @override
  String get apiSourceDeckIdRequired => '请提供源卡组 ID';

  @override
  String get apiMaxFactTagsPerDeck => '卡片标签数量已达上限';

  @override
  String get apiUpdatesImportedOnly => '仅导入的卡组可查看更新';

  @override
  String get apiNotImportedDeck => '此卡组不是导入的卡组';

  @override
  String get apiSourceDeckMissing => '源卡组不存在';

  @override
  String get apiFactsArrayRequired => '请提供卡片数据';

  @override
  String get apiInvalidFactOperation => '无效操作，支持：append、prepend、shuffle、spread';

  @override
  String get apiDeckRateMinForFacts => '添加卡片前请将每日新卡数量设为至少 1';

  @override
  String get apiAtLeastOneFact => '至少需要一张卡片';

  @override
  String get apiTemplateInvalid => '卡片模板无效';

  @override
  String get apiEntryContentRequired => '每个条目需要文字、音频、图片、视频或 JSON';

  @override
  String get apiFactNotFound => '卡片不存在';

  @override
  String get apiServerAddFacts => '无法添加卡片，请重试';

  @override
  String get apiServerMergeFacts => '无法添加卡片，请重试';

  @override
  String get apiServerSerializeFact => '无法保存卡片，请重试';

  @override
  String get apiServerRebuildTemplate => '无法更新卡片，请重试';

  @override
  String get apiServerRetrieveCards => '无法加载卡片，请重试';

  @override
  String get apiServerSerializeCard => '无法保存卡片，请重试';

  @override
  String get apiServerUpdateFact => '无法更新卡片，请重试';

  @override
  String get apiServerRemoveFactTags => '无法更新卡片，请重试';

  @override
  String get apiServerRemoveFact => '无法移除卡片，请重试';

  @override
  String get apiServerDeleteFact => '无法删除卡片，请重试';

  @override
  String get apiServerRetrieveFacts => '无法加载卡片，请重试';

  @override
  String get apiServerRetrieveFactTags => '无法加载卡片标签，请重试';

  @override
  String get apiServerCheckFact => '无法验证卡片，请重试';

  @override
  String get apiInvalidUsedOnFilter => '筛选条件无效';

  @override
  String get apiUsedOnRequired => '设置卡组 ID 时需要指定筛选类型';

  @override
  String get apiDeckIdRequiredForFact => '按卡片筛选时需要提供卡组 ID';

  @override
  String get apiServerRetrieveTags => '无法加载标签，请重试';

  @override
  String get apiServerCheckTags => '无法验证标签，请重试';

  @override
  String get apiServerCheckTagName => '无法验证标签名称，请重试';

  @override
  String get apiServerGenerateTagId => '无法创建标签，请重试';

  @override
  String get apiServerCreateTag => '无法创建标签，请重试';

  @override
  String get apiServerSerializeTag => '无法保存标签，请重试';

  @override
  String get apiServerSaveTag => '无法保存标签，请重试';

  @override
  String get apiServerAssociateTag => '无法添加标签，请重试';

  @override
  String get apiServerRemoveTag => '无法移除标签，请重试';

  @override
  String get apiServerLoadTags => '无法加载标签，请重试';

  @override
  String get apiFactIdRequired => '请提供卡片 ID';

  @override
  String get apiTemplateRequired => '请提供卡片模板';

  @override
  String get apiTemplateExists => '该卡片已有模板';

  @override
  String get apiCardNotFound => '卡片不存在';

  @override
  String get apiCardIdRequired => '请提供卡片 ID';

  @override
  String get apiCardIdEmpty => '卡片 ID 不能为空';

  @override
  String get apiIntervalOrHiddenRequired => '请提供 interval 或 hidden 字段';

  @override
  String get apiIntervalAndHiddenConflict => '不能在同一请求中同时发送 interval 和 hidden';

  @override
  String get apiLastReviewRequired => '更新间隔时需要提供 last_review';

  @override
  String get apiLastReviewIntervalOnly => 'last_review 仅适用于间隔更新';

  @override
  String get apiLastReviewNumeric => 'last_review 必须是数字 Unix 时间戳';

  @override
  String get apiLastReviewWhole => 'last_review 必须是整数 Unix 时间戳';

  @override
  String get apiLastReviewPositive => 'last_review 必须是正数 Unix 时间戳';

  @override
  String get apiIntervalNumeric => 'interval 必须是数字';

  @override
  String get apiIntervalPositive => 'interval 必须是正数';

  @override
  String get apiHiddenBoolean => 'hidden 必须是布尔值';

  @override
  String get apiUnsupportedCardOperation => '支持的操作：interval、visibility';

  @override
  String get apiCardTemplateInvalidForFact => '此卡片的模板无效';

  @override
  String get apiServerUpdateCardRedis => '无法更新卡片，请重试';

  @override
  String get apiServerCheckCardMembership => '无法验证卡片，请重试';

  @override
  String get apiServerParseCard => '卡片数据异常，请重试';

  @override
  String get apiServerUpdateCard => '无法更新卡片，请重试';

  @override
  String get apiServerCheckCard => '无法验证卡片，请重试';

  @override
  String get apiServerDeleteCard => '无法删除卡片，请重试';

  @override
  String get apiServerGenerateCardId => '无法创建卡片，请重试';

  @override
  String get apiServerMergeCard => '无法添加卡片，请重试';

  @override
  String get apiServerAddCard => '无法添加卡片，请重试';

  @override
  String get apiServerParseFact => '卡片数据异常，请重试';

  @override
  String get apiInvalidMultipart => '文件上传无效';

  @override
  String get apiMissingFileField => '未选择文件或文件字段无效';

  @override
  String get apiMediaDeckIdRequired => '上传媒体需要卡组 ID';

  @override
  String get apiClientIdInUse => '上传 ID 已被使用，请重试';

  @override
  String get apiFileTooLarge => '文件过大';

  @override
  String get apiUnsupportedMediaType => '不支持的文件类型';

  @override
  String get apiInvalidJsonDocument => 'JSON 文件无效';

  @override
  String get apiMediaStorageNotConfigured => '媒体存储不可用';

  @override
  String get apiFailedCheckClientId => '上传失败，请重试';

  @override
  String get apiFailedVerifyDeck => '无法验证卡组，请重试';

  @override
  String get apiFailedReadFile => '无法读取文件，请重试';

  @override
  String get apiFailedGenerateId => '上传失败，请重试';

  @override
  String get apiFailedPrepareMedia => '上传失败，请重试';

  @override
  String get apiFailedStoreFile => '无法保存文件，请重试';

  @override
  String get apiFailedSaveMetadata => '无法保存文件信息，请重试';

  @override
  String get apiMediaVersionRequired => '此媒体需要指定版本参数';

  @override
  String get apiAccessDenied => '访问被拒绝';

  @override
  String get apiMediaNotFound => '媒体不存在';

  @override
  String get apiMediaFileNotFound => '媒体文件不存在';

  @override
  String get apiFailedListMedia => '无法加载媒体，请重试';

  @override
  String get apiFailedLoadMedia => '无法加载媒体，请重试';

  @override
  String get apiFeedbackImportedOnly => '仅导入的卡组可提交贡献';

  @override
  String get apiFeedbackSourceNotPublished => '源卡组尚未发布';

  @override
  String get apiFeedbackMessageLength => '反馈内容须在 1 到 2000 个字符之间';

  @override
  String get apiEntryIndexOutOfRange => '条目索引超出范围';

  @override
  String get apiProposedEntriesContent => '建议条目不能为空';

  @override
  String get apiProposedEntriesLength => '建议条目数量须与卡片一致';

  @override
  String get apiProposedEntriesDiffer => '建议条目须与原文不同';

  @override
  String get apiFactNotInSnapshot => '卡片不在固定快照中';

  @override
  String get apiFeedbackDeckNotFound => '卡组不存在';

  @override
  String get apiFeedbackFactNotFound => '卡片不存在';

  @override
  String get apiFeedbackDailyLimit => '今日贡献次数已达上限，请明天再试';

  @override
  String get apiServerSubmitFeedback => '无法提交反馈，请重试';

  @override
  String get apiFeedbackInboxSourceOnly => '仅源卡组可查看贡献收件箱';

  @override
  String get apiServerListFeedback => '无法加载反馈，请重试';

  @override
  String get apiInvalidFeedbackStatus => '反馈状态无效';

  @override
  String get apiFeedbackNotFound => '贡献不存在';

  @override
  String get apiServerUpdateFeedback => '无法更新反馈，请重试';

  @override
  String get apiProposedEntriesRequiredAccept => '接受反馈需要提供建议条目';

  @override
  String get apiFactNotOnSourceDeck => '源卡组中找不到该卡片';

  @override
  String get apiReportCannotBeAccepted => '问题反馈不能直接采纳';

  @override
  String get apiServerAcceptFeedback => '无法接受反馈，请重试';

  @override
  String get apiBadCertificate => '安全连接失败';

  @override
  String get apiBadResponse => '服务器响应异常';

  @override
  String get apiRequestCancel => '请求已取消';

  @override
  String get apiUnknownError => '发生意外错误';

  @override
  String get errorServerError => '出了点问题，请稍后再试。';

  @override
  String apiFactEntryRequired(int index) {
    return '卡片 $index：至少需要一个条目';
  }

  @override
  String apiFactEntryContent(int index) {
    return '卡片 $index：每个条目需要文字、音频、图片、视频或 JSON';
  }

  @override
  String get apiInvalidTemplate => '此卡片的模板无效';

  @override
  String apiNegativeInterval(String factId) {
    return '此卡片异常，请尝试删除词条 $factId';
  }

  @override
  String apiUnsupportedMediaMime(String mime) {
    return '不支持的文件类型：$mime';
  }

  @override
  String get apiInvalidTargetVersion => '目标版本无效';

  @override
  String get errorSubmitCardFailed => '无法保存卡片进度，请重试';

  @override
  String get deckCheckUpdates => '检查更新';

  @override
  String get deckSyncNow => '更新卡组';

  @override
  String get deckUpToDate => '已是最新版本';

  @override
  String get deckSyncSuccess => '卡组已更新';

  @override
  String deckUpdatesVersion(int source, int latest) {
    return '当前版本 v$source -> 最新版本 v$latest';
  }

  @override
  String deckUpdatesCounts(int added, int edited, int removed, int media) {
    return '新增 $added，修改 $edited，删除 $removed，媒体变更 $media';
  }

  @override
  String get feedbackSubmit => '提交反馈';

  @override
  String get feedbackMessageHint => '描述这张卡片的问题';

  @override
  String get feedbackMessageRequired => '请输入反馈内容';

  @override
  String get feedbackSubmitSuccess => '反馈已提交';

  @override
  String get reportIssue => '报告问题';

  @override
  String get reportIssueCategory => '问题类型';

  @override
  String get reportIssueAudio => '音频';

  @override
  String get reportIssueContent => '内容';

  @override
  String get reportIssueOther => '其他';

  @override
  String get reportIssueDetailsHint => '补充说明（可选）';

  @override
  String get reportIssueOtherHint => '请描述问题';

  @override
  String get reportIssueDetailsRequired => '请描述问题';

  @override
  String get reportIssueSubmit => '提交';

  @override
  String get reportIssueSuccess => '问题反馈已提交';

  @override
  String get factEditNoEntries => '该卡片没有可编辑内容';

  @override
  String deckUpdatesAddedSection(int entries, int cards) {
    return '新增：$entries 个词条（$cards 张卡片）';
  }

  @override
  String deckUpdatesRemovedSection(int entries, int cards) {
    return '删除：$entries 个词条（$cards 张卡片）';
  }

  @override
  String deckUpdatesEditedSection(int entries, int cards) {
    return '修改：$entries 个词条（$cards 张卡片）';
  }

  @override
  String deckUpdatesMediaSection(int count) {
    return '媒体变更（$count）';
  }

  @override
  String deckUpdatesTemplatesSection(int count) {
    return '卡片模板变更（$count）';
  }

  @override
  String get deckUpdatesDescriptionSection => '描述已更改';

  @override
  String get deckUpdatesAccept => '接受';

  @override
  String get deckUpdatesKeepLocal => '保留本地内容';

  @override
  String get deckUpdatesAligned => '已与作者版本一致';

  @override
  String get deckUpdatesLocalOverlay => '有本地修改';

  @override
  String get deckUpdatesKeepHint => '有本地 overlay';

  @override
  String get deckUpdatesAcceptHint => '默认接受';

  @override
  String get deckUpdatesBefore => '更新前';

  @override
  String get deckUpdatesAfter => '更新后';

  @override
  String get deckUpdatesReviewChanges => '查看变更';

  @override
  String get deckUpdatesHideReview => '收起变更';

  @override
  String get contributeFactEdit => '向作者提交修改';

  @override
  String get contributeFactEditSuccess => '修改已提交给作者';

  @override
  String get contributeFactTags => '提交标签变更';

  @override
  String get contributeFactTagsSuccess => '标签变更已提交';

  @override
  String get contributeNoTagChanges => '请先修改标签再提交';

  @override
  String get contributeOptionalMessageHint => '给作者留言（选填）';

  @override
  String get contributionTypeFactEdit => '词条修改';

  @override
  String get contributionTypeFactAdd => '新增词条';

  @override
  String get contributionTypeFactTags => '词条标签修改';

  @override
  String get contributionTypeDeckTags => '卡组标签修改';

  @override
  String get contributionTypeTemplateAdd => '新增模板';

  @override
  String get contributionTypeFieldRename => '列名修改';

  @override
  String get contributionTypeDescriptionEdit => '简介修改';

  @override
  String get contributionTypeReport => '问题反馈';

  @override
  String get contributionTypeOther => '其他贡献';

  @override
  String get videoLoadFailed => '视频加载失败';

  @override
  String get contributionsInbox => '收件箱';

  @override
  String get contributionsEmpty => '暂无待处理贡献';

  @override
  String get contributionsAccept => '接受';

  @override
  String contributionsAcceptAll(int count) {
    return '全部接受（$count）';
  }

  @override
  String get contributionsAcceptAllConfirmTitle => '全部接受？';

  @override
  String contributionsAcceptAllConfirmMessage(int count) {
    return '确定采纳这 $count 条贡献？问题反馈不在本次采纳范围内。采纳的修改会保存到卡组草稿，发布后其他学习者才能看到。';
  }

  @override
  String contributionsAcceptAllSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已接受 $count 条贡献',
      one: '已接受 1 条贡献',
    );
    return '$_temp0';
  }

  @override
  String contributionsAcceptAllPartial(int sent, int failed) {
    return '已接受 $sent 条；$failed 条失败';
  }

  @override
  String contributionsAcceptAllProgress(int done, int total) {
    return '正在接受 $done/$total…';
  }

  @override
  String get contributionsDismiss => '忽略';

  @override
  String get contributionsMarkFixed => '标为已修复';

  @override
  String get contributionsImageChanged => '图片已更改';

  @override
  String get contributionsVideoChanged => '视频已更改';

  @override
  String get contributionsDataChanged => '数据已更改';

  @override
  String get myContributions => '我的贡献';

  @override
  String get myContributionsEmpty => '暂无反馈。卡组作者处理你的建议或报告后，会显示在这里。';

  @override
  String get myContributionsRecent => '最近的反馈';

  @override
  String contributionOutcomeAccepted(String by, String target) {
    return '$by 接受了你对“$target”的贡献，谢谢！';
  }

  @override
  String contributionOutcomeFixed(String by, String target) {
    return '$by 修复了你在“$target”上报告的问题，感谢你的发现！';
  }

  @override
  String contributionOutcomeClosed(String by, String target) {
    return '$by 查看了你对“$target”的建议，决定保持原样。';
  }

  @override
  String contributionOutcomeReportDismissed(String by, String target) {
    return '$by 检查了你在“$target”上报告的问题，认为无需修改。';
  }

  @override
  String get contributionKindTotal => '总计';

  @override
  String get contributionKindNewClips => '新增音频';

  @override
  String get contributionKindReplacedClips => '替换音频';

  @override
  String get contributionKindTextEdits => '文本修改';

  @override
  String get contributionKindNewFacts => '新增词条';

  @override
  String get contributionKindQaReviews => 'QA 审核';

  @override
  String get contributionKindQaFacts => '词条核对次数';

  @override
  String get contributionKindReports => '已修复的报告';

  @override
  String get contributionKindOther => '其他';

  @override
  String get contributionsAccepted => '已接受贡献';

  @override
  String get contributionsUpdated => '贡献状态已更新';

  @override
  String get contributionsLoadMore => '加载更多';

  @override
  String get contributionsBefore => '修改前';

  @override
  String get contributionsAfter => '修改后';

  @override
  String get contributionsProposed => '建议修改';

  @override
  String get contributionsReported => '报告内容';

  @override
  String get contributionsFields => '列名';

  @override
  String get contributionsDescription => '描述';

  @override
  String get contributionsTags => '标签';

  @override
  String get contributionsPlayBefore => '原音频';

  @override
  String get contributionsPlayAfter => '提议';

  @override
  String get contributionsNoChanges => '与当前内容相比没有改动';

  @override
  String tagUsageCounts(int decks, int facts) {
    return '$decks 个卡组 · $facts 个词条';
  }

  @override
  String tagFactRefLabel(String deckId, String factId) {
    return '卡组 $deckId · 词条 $factId';
  }

  @override
  String get pendingOutbox => '贡献';

  @override
  String get pendingOutboxHint => '可发给作者的本地修改，以及本设备已发送记录。';

  @override
  String pendingTabPending(int count) {
    return '待发送（$count）';
  }

  @override
  String pendingTabSent(int count) {
    return '已发送（$count）';
  }

  @override
  String get pendingEmpty => '暂无待发送项。在导入卡组中编辑或添加卡片后会出现在这里。';

  @override
  String get pendingSentEmpty => '本设备尚无已发送记录。';

  @override
  String pendingSelectAll(int count) {
    return '全选（$count）';
  }

  @override
  String get pendingSendSelected => '发送所选';

  @override
  String pendingSendSelectedCount(int count) {
    return '发送所选（$count）';
  }

  @override
  String get pendingDiscardSelected => '丢弃所选';

  @override
  String get pendingClearAll => '清空全部';

  @override
  String get qaMode => '质量检查';

  @override
  String get qaModeEmpty => '该卡组没有可校验的卡片。';

  @override
  String get qaModeFactLoadFailed => '无法加载该卡片。';

  @override
  String get qaModeFactsLoadFailed => '无法加载卡片，请检查网络后重试。';

  @override
  String qaModeProgress(int verified, int total) {
    return '已校验 $verified / $total';
  }

  @override
  String get qaVerifiedBadge => '已完成人工校验';

  @override
  String get discoveryContributorsTitle => '贡献者';

  @override
  String get discoveryContributorsShowAll => '显示全部';

  @override
  String discoveryContributorsOthers(int count) {
    return '另外 $count 人';
  }

  @override
  String discoveryDetailContributorCount(int count) {
    return '$count 位贡献者';
  }

  @override
  String qaModeVerifiedAspects(int verified, int total) {
    return '已核验 $verified/$total';
  }

  @override
  String qaModeEdited(int count) {
    return '已编辑 $count';
  }

  @override
  String get qaModeColumnEmpty => '该列没有可核验的内容';

  @override
  String get qaModeChooseColumns => '选择列';

  @override
  String get qaModeChooseColumnsHint => '本次只检查所选列，下次检查此卡组时会保留你的选择。';

  @override
  String get qaModeStartWalk => '开始检查';

  @override
  String qaModeColumnComplete(String label, int percent) {
    return '$label $percent%';
  }

  @override
  String qaModeColumnPercent(int percent) {
    return '$percent%';
  }

  @override
  String get qaModePrevious => '上一条';

  @override
  String get qaModeSkip => '跳过';

  @override
  String get qaModeVerify => '确认并继续';

  @override
  String get qaModeWalkComplete => '所选列已全部核对完成，感谢你的帮助！';

  @override
  String get qaModeDeleteFact => '删除卡片';

  @override
  String get qaModeDeleteFactTitle => '删除这张卡片？';

  @override
  String get qaModeDeleteFactConfirm => '该卡片及其所有关联内容（包括复习记录）将被永久删除。';

  @override
  String get qaModeHideFact => '隐藏卡片';

  @override
  String get qaModeHideFactTitle => '隐藏这张卡片？';

  @override
  String get qaModeHideFactConfirm => '这张卡片将不再出现在你的复习队列中。';

  @override
  String get qaModeFactDeleted => '卡片已删除';

  @override
  String get qaModeFactHidden => '卡片已隐藏';

  @override
  String get qaFlagRecheck => '标记需重新检查';

  @override
  String get qaFlagRecheckDone => '卡片已重新加入质量检查';

  @override
  String get qaReviewType => '内容核对';

  @override
  String qaReviewSummary(int facts, int aspects) {
    return '已校验 $facts 个词条（$aspects 项校验）';
  }

  @override
  String get qaReviewSharedNotice => '离开质量检查时，你的校验会分享给卡组作者。';

  @override
  String qaReviewSent(int aspects) {
    return '已向作者发送 $aspects 项校验';
  }

  @override
  String get qaReviewNothingToSend => '暂无可发送的内容。只有与作者当前版本一致的校验才能发送。';

  @override
  String get qaReviewOwnDeck => '这是你自己的卡组，你的校验已经生效。';

  @override
  String qaReviewAccepted(int signed) {
    return '已确认 $signed 项核对结果';
  }

  @override
  String get qaReviewViewFields => '查看校验';

  @override
  String qaReviewPreviewSummary(int ready, int total) {
    return '$total 项校验中有 $ready 项可签署';
  }

  @override
  String get qaReviewStatusReady => '待确认';

  @override
  String get qaReviewStatusChanged => '内容已变更';

  @override
  String get qaReviewStatusVerified => '已校验';

  @override
  String get qaReviewStatusRemoved => '词条已删除';

  @override
  String get qaReviewAspectText => '文本';

  @override
  String get qaReviewAspectAudio => '音频';

  @override
  String get qaReviewNoFields => '暂无核对记录。';

  @override
  String get qaVerifyConfirmTitle => '发送核验';

  @override
  String qaVerifyConfirmFields(String fields) {
    return '将核验：$fields';
  }

  @override
  String get qaEditSubmitted => '编辑已发送给作者';

  @override
  String pendingSendSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已发送 $count 条贡献',
      one: '已发送 1 条贡献',
    );
    return '$_temp0';
  }

  @override
  String pendingSendPartial(int sent, int failed) {
    return '已发送 $sent 条；$failed 条失败';
  }

  @override
  String pendingDiscarded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已丢弃 $count 项',
      one: '已丢弃 1 项',
    );
    return '$_temp0';
  }

  @override
  String pendingCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已清空 $count 项待发送',
      one: '已清空 1 项待发送',
    );
    return '$_temp0';
  }

  @override
  String pendingSkippedGone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 项已发送或已移除',
      one: '1 项已发送或已移除',
    );
    return '$_temp0';
  }

  @override
  String get pendingKindEdit => '词条修改';

  @override
  String get pendingKindAdd => '新增词条';

  @override
  String get pendingKindDeckTags => '卡组标签';

  @override
  String get pendingKindFactTags => '词条标签';

  @override
  String get pendingKindTemplate => '模板';

  @override
  String get pendingKindFieldRename => '列修改';

  @override
  String get pendingKindDescription => '卡组描述';

  @override
  String get pendingKindReport => '报告';

  @override
  String get pendingNotSubmittable => '暂时无法发送此项贡献';

  @override
  String get forgotPasswordHint => '输入账户邮箱，我们将发送重置链接。';

  @override
  String get resetPasswordTitle => '设置新密码';

  @override
  String get resetPasswordHint => '为你的账户选择一个新密码。';

  @override
  String get resetPasswordSuccess => '密码已重置，请登录。';

  @override
  String get resetPasswordMissingToken => '重置链接缺失或无效。';

  @override
  String get newPassword => '新密码';

  @override
  String get verifyEmailTitle => '验证邮箱';

  @override
  String get verifyEmailContinueOnWeb => '在网页上继续';

  @override
  String get verifyEmailSuccess => '邮箱验证成功。';

  @override
  String get verifyEmailMissingToken => '验证链接缺失或无效。';

  @override
  String get verifyEmailInProgress => '正在验证邮箱…';

  @override
  String get registerSuccessCheckEmail => '请查收邮件完成注册。打开邮件中的链接后才会创建账号。';

  @override
  String get signupCodeTitle => '输入验证码';

  @override
  String signupCodeSentTo(String email) {
    return '我们已向 $email 发送 6 位验证码，15 分钟内有效。';
  }

  @override
  String get signupCodeLabel => '6 位验证码';

  @override
  String get signupCodeSubmit => '完成注册';

  @override
  String get signupCodeResend => '重新发送验证码';

  @override
  String signupCodeResendIn(int seconds) {
    return '$seconds 秒后可重新发送';
  }

  @override
  String get signupCodeResent => '新验证码已发送，请使用最新的验证码。';

  @override
  String get signupCodeIncomplete => '请输入完整的 6 位验证码。';

  @override
  String get signupCodeInvalid => '验证码错误或已过期。';

  @override
  String get signupCodeWait => '请等待一分钟后再获取验证码。';

  @override
  String get emailNotVerified => '邮箱尚未验证。验证后即可发布卡组和提交贡献。';

  @override
  String get resendVerification => '重新发送验证邮件';

  @override
  String get verificationEmailSent => '若该邮箱未验证，验证链接已发送。';

  @override
  String get authVerifyTokenInvalid => '验证链接无效或已过期';

  @override
  String get verifyEmailLinkUsed => '此链接已使用或已过期。如果你已完成验证，请直接登录；否则请重新注册。';

  @override
  String get emailVerifiedBadge => '邮箱已验证';

  @override
  String get apiTokenRequired => '需要令牌';

  @override
  String get apiServerValidateVerifyToken => '无法验证令牌，请重试';

  @override
  String get apiServerVerifyEmail => '无法验证邮箱，请重试';

  @override
  String get offlineDeckNeedsDownload => '请联网下载此卡组后再离线学习';

  @override
  String get studyLoadFailed => '无法加载下一张卡片';

  @override
  String get offlineSyncOffline => '离线学习';

  @override
  String get offlineSyncPending => '待同步';

  @override
  String get offlineSyncSyncing => '同步中';

  @override
  String get offlineSyncFailed => '同步失败';

  @override
  String get offlineSyncNeedsLogin => '需要重新登录';

  @override
  String get offlineSyncNow => '立即同步';

  @override
  String get logoutPendingSyncMessage => '还有学习记录没有上传。';

  @override
  String get logoutSyncAndLogout => '同步后退出';

  @override
  String get logoutKeepAndLogout => '保留并退出';

  @override
  String get logoutDiscardAndLogout => '丢弃并退出';

  @override
  String get logoutSyncIncomplete => '部分记录上传失败，保留还是丢弃？';

  @override
  String get offlineSyncRejectedTitle => '学习记录未上传';

  @override
  String offlineSyncRejectedMessage(int count) {
    return '服务器拒绝了 $count 条学习记录。';
  }

  @override
  String get offlineSyncDiscardRejected => '丢弃';

  @override
  String get deckAvailableOffline => '可离线学习';

  @override
  String get logoutSyncInProgress => '正在上传学习记录…';

  @override
  String get deleteAccount => '删除账号';

  @override
  String get deleteAccountMessage =>
      '这将永久删除你的账号、私有卡组和学习记录。已发布的卡组仍可供已导入的用户使用，但不再显示你的名字。请输入密码确认。';

  @override
  String get deleteAccountWrongPassword => '密码错误';

  @override
  String get apiPasswordRequired => '请输入密码';

  @override
  String get apiTooManyDeleteAttempts => '尝试次数过多，请稍后再试。';

  @override
  String get emailVerificationRequired => '请先验证邮箱。可在“我的”页面重新发送链接或修改邮箱。';

  @override
  String get invalidEmailAddress => '邮箱地址无效';

  @override
  String get changeEmailSame => '该邮箱与你当前的邮箱相同';

  @override
  String get changeEmail => '修改邮箱';

  @override
  String changeEmailMessage(String email) {
    return '当前邮箱：$email。我们会向新邮箱发送确认链接，打开链接前邮箱保持不变。';
  }

  @override
  String get newEmail => '新邮箱';

  @override
  String changeEmailSuccess(String email) {
    return '请查收发送到 $email 的确认链接，打开后邮箱才会更改。';
  }

  @override
  String get apiTooManyAttempts => '尝试次数过多，请稍后再试。';

  @override
  String get contributeHelpTitle => '一起完善这个卡组';

  @override
  String get contributeHelpMessage =>
      '使用这个卡组的人都可以修正卡片。你的修改会立即应用到你的副本，并发送给作者审核。作者采纳后，所有使用这个卡组的人都会获得这项修正。';

  @override
  String get contributeHelpGotIt => '知道了';

  @override
  String get reportIssueFixYourself => '自己修正';

  @override
  String get factEditContributeNotice => '你的修改会发送给作者审核。';

  @override
  String get reportIssueFixYourselfHint => '知道正确答案？自己修正吧，作者会审核你的修改。';

  @override
  String get qaVerifiedBadgeExplain => '所有卡片都经过人工核对。';

  @override
  String get displayName => '显示名称';

  @override
  String displayNameMessage(String username) {
    return '显示在你分享的卡组和贡献致谢中。留空则显示用户名 $username。';
  }

  @override
  String get displayNameUpdated => '显示名称已更新';

  @override
  String get apiDisplayNameTaken => '该显示名称已被使用';

  @override
  String get apiDisplayNameLength => '显示名称须为 2–32 个字符';

  @override
  String get apiDisplayNameInvalid => '显示名称不能以 @ 开头，也不能包含换行或不可见字符';

  @override
  String get apiDisplayNameWait => '显示名称每 7 天只能修改一次';

  @override
  String get sharedSuggestionsTitle => '匹配建议';

  @override
  String get sharedSuggestionsEnable => '接收来自可信核对者的录音和文字修改建议';

  @override
  String sharedSuggestionsSummary(
    int open,
    int accepted,
    int dismissed,
    int withdrawn,
  ) {
    return '待处理 $open · 已接受 $accepted · 已忽略 $dismissed · 已撤回 $withdrawn';
  }

  @override
  String get sharedSuggestionsEmpty => '没有待处理的建议';

  @override
  String get sharedSuggestionKindAdd => '新增录音';

  @override
  String get sharedSuggestionKindReplace => '更好的录音';

  @override
  String get sharedSuggestionKindCorrect => '文本更正';

  @override
  String get sharedSuggestionsBefore => '当前';

  @override
  String get sharedSuggestionsAfter => '建议';

  @override
  String get sharedSuggestionsNoRecording => '无录音';

  @override
  String sharedSuggestionsUnsigns(String columns) {
    return '采纳后，以下列需要重新核对：$columns';
  }

  @override
  String sharedSuggestionsFrom(String signer, String deck) {
    return '由 $signer 在 $deck 中确认';
  }

  @override
  String sharedSuggestionsAcceptAll(int count) {
    return '全部接受（$count）';
  }

  @override
  String get sharedSuggestionsDismissAll => '全部忽略';

  @override
  String sharedSuggestionsAccepted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已接受 $count 条建议',
      zero: '没有可接受的建议',
    );
    return '$_temp0';
  }

  @override
  String sharedSuggestionsRefreshed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 条建议在你查看后已变化，未应用',
    );
    return '$_temp0';
  }

  @override
  String sharedSuggestionsFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条建议失败',
    );
    return '$_temp0';
  }

  @override
  String sharedSuggestionsWithdrawn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 条建议已被签署人撤回',
    );
    return '$_temp0';
  }

  @override
  String sharedSuggestionsDismissed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已忽略 $count 条建议',
      zero: '没有可忽略的建议',
    );
    return '$_temp0';
  }

  @override
  String get deckFieldTagLabel => '匹配标签（可选）';

  @override
  String get inboxVerifiedHelp =>
      '可信签署人提供的、与你的卡片匹配的录音和文本更正。接受之前，这里列出的内容不会改动任何卡片。';

  @override
  String get inboxLearnersTitle => '来自学习者';

  @override
  String get inboxLearnersHelp =>
      '导入你卡组的用户提交的修改和问题反馈。接受修改会更新你的工作副本，发布后其他人才能看到。';

  @override
  String get fieldTagAdd => '+ 标签';

  @override
  String get fieldTagHelp => '只有文本和标签都相同时，卡片才会匹配。';

  @override
  String get fieldTagNone => '无标签';

  @override
  String get fieldTagInvalid => '只能使用字母、数字或连字符，例如 ja 或 zh-tw。';

  @override
  String get fieldTagSearch => '搜索语言或输入标签';

  @override
  String fieldTagUse(String tag) {
    return '使用标签“$tag”';
  }

  @override
  String get postponeHeading => '不必今日全数攻克，量力而行就好。';

  @override
  String postponeSummary(int days, int count) {
    return '$days天没碰复习，\n$count张卡片积攒成堆。';
  }

  @override
  String postponeDue(int count) {
    return '$count 张';
  }

  @override
  String postponeSplit(int reviews, int newCards) {
    return '$reviews 张待复习，$newCards 张新卡';
  }

  @override
  String postponeWholeDeck(String tag) {
    return '这会影响整个卡组，不只是“$tag”。';
  }

  @override
  String get postponeEncouragement => '从少量开始，坚持下去。';

  @override
  String postponeApply(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '复习 $count 张',
      zero: '全部推迟',
    );
    return '$_temp0';
  }

  @override
  String get postponeFailed => '无法推迟卡片，请重试。';

  @override
  String get offlineCardsOutdated => '请联网更新此卡组的复习计划';

  @override
  String studyDoneTitle(String name) {
    return '$name暂无待复习卡片';
  }

  @override
  String studyDoneCardDue(String name) {
    return '$name有待复习的卡片';
  }

  @override
  String get studyDoneGoal => '干得漂亮！';

  @override
  String studyDoneAllSeen(String name) {
    return '$name的卡片你已全部学过';
  }

  @override
  String studyDoneNextCard(String duration) {
    return '下一张待复习卡片：$duration 后';
  }

  @override
  String get studyContinue => '继续';

  @override
  String get studyKeepReviewing => '继续复习';

  @override
  String get studyAgain => '再复习一遍';

  @override
  String studyAgainAllReviewed(int count) {
    return '$count 张卡片已全部复习一遍';
  }

  @override
  String studyAgainProgress(int count, int total) {
    return '已看 $count/$total 张';
  }

  @override
  String get studyLearnTitle => '学习新卡片';

  @override
  String studyLearnButton(int count) {
    return '学习 $count 张新卡片';
  }

  @override
  String studyBatchProgress(int count, int total) {
    return '$count/$total';
  }

  @override
  String get studyStop => '停止';

  @override
  String studyRestDue(int count) {
    return '卡组其余部分有 $count 张待复习';
  }

  @override
  String studyRestUnseen(int count) {
    return '卡组其余部分有 $count 张新卡片';
  }

  @override
  String countdownSeconds(int count) {
    return '$count 秒';
  }

  @override
  String countdownMinutes(int count) {
    return '$count 分钟';
  }

  @override
  String countdownHours(int count) {
    return '$count 小时';
  }

  @override
  String countdownDays(int count) {
    return '$count 天';
  }

  @override
  String get hideCardConfirm => '这张卡片将不再出现在你的复习队列中。你可以在卡组菜单中取消隐藏。';

  @override
  String get hiddenCards => '已隐藏的卡片';

  @override
  String get hiddenCardsHint => '这些卡片不会安排复习。';

  @override
  String get hiddenCardsEmpty => '没有已隐藏的卡片';

  @override
  String get unhideCard => '取消隐藏';

  @override
  String get recentReviews => '最近复习';

  @override
  String get recentReviewsHint => '点按卡片可更改你的回答。';

  @override
  String get recentReviewsEmpty => '此设备上没有最近的复习';

  @override
  String recentReviewAgo(String ago) {
    return '$ago前';
  }

  @override
  String recentReviewSummary(String ago, String interval) {
    return '$ago前 · $interval后复习';
  }

  @override
  String recentReviewChanged(String ago) {
    return '$ago前 · 之后已变更';
  }

  @override
  String get cardListLoadFailed => '无法加载卡片';

  @override
  String get cardListSaveFailed => '无法保存更改，请重试。';
}
