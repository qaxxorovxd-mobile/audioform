/// Tiny, type-safe localisation for O'zbekcha / English / Русский.
class L {
  const L._(this.code, this._v);
  final String code;
  final List<String> _v;

  static L t = en;

  static L of(String? code) => switch (code) {
        'uz' => uz,
        'ru' => ru,
        _ => en,
      };

  static const uz = L._('uz', _uz);
  static const en = L._('en', _en);
  static const ru = L._('ru', _ru);

  String _(int i) => _v[i];

  String get chooseLanguage => _(0);
  String get chooseLanguageSub => _(1);
  String get continueLabel => _(2);
  String get intro1Title => _(3);
  String get intro1Body => _(4);
  String get intro2Title => _(5);
  String get intro2Body => _(6);
  String get intro3Title => _(7);
  String get intro3Body => _(8);
  String get next => _(9);
  String get skip => _(10);
  String get pickModelTitle => _(11);
  String get pickModelBody => _(12);
  String get recommended => _(13);
  String get speed => _(14);
  String get accuracy => _(15);
  String get download => _(16);
  String get pause => _(17);
  String get resume => _(18);
  String get use => _(19);
  String get inUse => _(20);
  String get delete => _(21);
  String get retry => _(22);
  String needsRam(int gb) => _(23).replaceAll('{n}', '$gb');
  String get later => _(24);
  String get start => _(25);
  String get downloadFailed => _(26);
  String get wifiNote => _(27);
  String get search => _(28);
  String get all => _(29);
  String get favorites => _(30);
  String get emptyTitle => _(31);
  String get emptyBody => _(32);
  String get statusQueued => _(33);
  String statusProcessing(int p) => _(34).replaceAll('{p}', '$p');
  String get statusFailed => _(35);
  String get statusIdle => _(36);
  String get noModelBanner => _(37);
  String get choose => _(38);
  String get record => _(39);
  String get importAudio => _(40);
  String get importVideo => _(41);
  String get deleteTitle => _(42);
  String get deleteBody => _(43);
  String get cancel => _(44);
  String recordingN(int n) => _(45).replaceAll('{n}', '$n');
  String get recording => _(46);
  String get paused => _(47);
  String get done => _(48);
  String get discardTitle => _(49);
  String get discard => _(50);
  String get keepRecording => _(51);
  String get micDenied => _(52);
  String get transcription => _(53);
  String get translation => _(54);
  String get translateToEnglish => _(55);
  String get translationHint => _(56);
  String get noTranscriptYet => _(57);
  String get transcribe => _(58);
  String get transcribing => _(59);
  String get waitingInQueue => _(60);
  String get failedBody => _(61);
  String get transcribeAgain => _(62);
  String get language => _(63);
  String get model => _(64);
  String get copy => _(65);
  String get copied => _(66);
  String get exportTxt => _(67);
  String get exportSrt => _(68);
  String get exportVtt => _(69);
  String get shareAudio => _(70);
  String get rename => _(71);
  String get favorite => _(72);
  String get unfavorite => _(73);
  String get speechLanguage => _(74);
  String get autoDetect => _(75);
  String get noSpeech => _(76);
  String get export => _(77);
  String get settings => _(78);
  String get appLanguage => _(79);
  String get defaultSpeechLanguage => _(80);
  String get autoTranscribe => _(81);
  String get keepAwake => _(82);
  String get haptics => _(83);
  String get models => _(84);
  String get activeModel => _(85);
  String get none => _(86);
  String get storageUsed => _(87);
  String get about => _(88);
  String get version => _(89);
  String get offlineBadge => _(90);
  String get privacyText => _(91);
  String get modelsFooter => _(92);
  String get general => _(93);
  String get downloadedModels => _(94);
  String get availableModels => _(95);
  String get deleteModelTitle => _(96);
  String get deleteModelBody => _(97);
  String get importFailed => _(98);
  String get save => _(99);
  String get ok => _(100);
  String get openSettings => _(101);
  String get modelNeeded => _(102);
  String get stop => _(103);
  String get transcriptionDone => _(104);
  String get recordingsTitle => _(105);
  String get today => _(106);
  String get yesterday => _(107);
  String get noResults => _(108);
  String get privateOnDevice => _(109);
  String get words => _(110);
  String get stopTranscription => _(111);
  String get notTranscribedBody => _(112);
  String get speedLabel => _(113);
  String get welcome => _(114);
  String get appearance => _(115);
  String get themeSystem => _(116);
  String get themeLight => _(117);
  String get themeDark => _(118);
  String get importLabel => _(119);
}

const _uz = <String>[
  'Tilni tanlang', // 0
  "Uni istalgan vaqtda Sozlamalarda o'zgartirishingiz mumkin.",
  'Davom etish',
  'Telefoningizdan chiqmaydigan transkripsiya',
  "Audioform nutqni to'g'ridan-to'g'ri qurilmangizda matnga aylantiradi. Internet, server va akkaunt kerak emas.",
  "To'liq maxfiy", // 5
  "Yozuvlar va matnlar faqat shu telefonda saqlanadi. Hech narsa hech qachon yuklanmaydi.",
  "O'zbek, ingliz, rus va boshqa tillar",
  "Tilni avtomatik aniqlash, vaqt belgilari, inglizchaga tarjima hamda TXT, SRT, VTT eksport.",
  'Keyingi',
  "O'tkazish", // 10
  'AI modelni tanlang',
  "Model bir marta yuklab olinadi va telefoningizda saqlanadi. Shundan so'ng hammasi to'liq oflayn ishlaydi.",
  'Tavsiya',
  'Tezlik',
  'Aniqlik', // 15
  'Yuklab olish',
  'Pauza',
  'Davom ettirish',
  'Tanlash',
  'Faol', // 20
  "O'chirish",
  'Qayta urinish',
  '{n} GB+ RAM li telefonlar uchun',
  'Keyinroq',
  'Boshlash', // 25
  "Yuklab bo'lmadi. Internetni tekshirib, qayta urining.",
  'Katta modellar uchun Wi‑Fi tavsiya etiladi.',
  'Qidirish',
  'Barchasi',
  'Sevimlilar', // 30
  "Hali yozuvlar yo'q",
  "Yozish uchun qizil tugmani bosing yoki audio/video faylni import qiling.",
  'Navbatda',
  'Transkripsiya {p}%',
  'Xatolik', // 35
  "Transkripsiya qilinmagan",
  "Transkripsiya uchun model yuklab oling",
  'Tanlash',
  'Yozish',
  'Audio import', // 40
  'Video import',
  "Yozuv o'chirilsinmi?",
  "Ushbu yozuv va uning matni butunlay o'chiriladi.",
  'Bekor qilish',
  'Yozuv {n}', // 45
  'Yozilmoqda',
  "To'xtatilgan",
  'Tayyor',
  'Yozuv bekor qilinsinmi?',
  'Bekor qilish', // 50
  'Davom etish',
  "Mikrofonga ruxsat yo'q. Yozish uchun Sozlamalarda ruxsat bering.",
  'Transkripsiya',
  'Tarjima',
  'Inglizchaga tarjima', // 55
  "Whisper matnni to'g'ridan-to'g'ri ingliz tiliga oflayn tarjima qiladi.",
  "Hali matn yo'q",
  'Transkripsiya qilish',
  'Transkripsiya qilinmoqda…',
  'Navbatda kutmoqda', // 60
  "Transkripsiya bajarilmadi. Qayta urinib ko'ring yoki boshqa modelni tanlang.",
  'Qayta transkripsiya',
  'Til',
  'Model',
  'Nusxalash', // 65
  'Nusxalandi',
  'TXT sifatida eksport',
  'SRT subtitr',
  'VTT subtitr',
  'Audioni ulashish', // 70
  "Nomini o'zgartirish",
  "Sevimlilarga qo'shish",
  'Sevimlilardan olish',
  'Nutq tili',
  'Avtomatik aniqlash', // 75
  'Bu yozuvda nutq topilmadi.',
  'Eksport',
  'Sozlamalar',
  'Ilova tili',
  'Standart nutq tili', // 80
  'Avtomatik transkripsiya',
  'Transkripsiya paytida ekran yoniq tursin',
  'Haptik tebranish',
  'AI modellar',
  'Faol model', // 85
  "Yo'q",
  'Band qilingan joy',
  'Ilova haqida',
  'Versiya',
  "100% oflayn · Serversiz · Akkauntsiz", // 90
  "Audioform hech qanday ma'lumotni internetga yubormaydi. Internet faqat modelni bir marta yuklab olish uchun kerak.",
  "Yuklab olingan modellar qurilmada saqlanadi va oflayn ishlaydi. Kattaroq model aniqroq, lekin sekinroq.",
  'Umumiy',
  'Yuklab olingan',
  'Mavjud modellar', // 95
  "Model o'chirilsinmi?",
  "Undan foydalanish uchun qayta yuklab olishingiz kerak bo'ladi.",
  "Faylni import qilib bo'lmadi.",
  'Saqlash',
  'OK', // 100
  'Sozlamalar',
  'Avval AI modelni yuklab oling',
  "To'xtatish",
  'Transkripsiya tayyor',
  'Yozuvlar', // 105
  'Bugun',
  'Kecha',
  'Hech narsa topilmadi',
  "Qurilmada, maxfiy",
  "so'z", // 110
  "Transkripsiyani to'xtatish",
  "Matnni olish uchun transkripsiyani boshlang. Hammasi oflayn bajariladi.",
  'Tezlik',
  'Xush kelibsiz',
  'Ko\'rinish',
  'Tizim bo\'yicha',
  'Yorug\'',
  'Qorong\'i',
  'Import',
];

const _en = <String>[
  'Choose your language',
  'You can change it anytime in Settings.',
  'Continue',
  'Transcription that never leaves your phone',
  'Audioform turns speech into text right on your device. No internet, no servers, no accounts.',
  'Private by design',
  'Your recordings and transcripts stay on this phone. Nothing is ever uploaded.',
  'Uzbek, English, Russian & more',
  'Automatic language detection, timestamps, translation to English and export to TXT, SRT and VTT.',
  'Next',
  'Skip',
  'Choose an AI model',
  'The model is downloaded once and stored on your phone. After that everything works fully offline.',
  'Recommended',
  'Speed',
  'Accuracy',
  'Download',
  'Pause',
  'Resume',
  'Use',
  'In use',
  'Delete',
  'Retry',
  'Best on phones with {n} GB+ RAM',
  'Later',
  'Get started',
  'Download failed. Check your connection and try again.',
  'Wi‑Fi is recommended for larger models.',
  'Search',
  'All',
  'Favorites',
  'No recordings yet',
  'Tap the red button to record, or import an audio or video file.',
  'Waiting',
  'Transcribing {p}%',
  'Failed',
  'Not transcribed',
  'Download a model to start transcribing',
  'Choose',
  'Record',
  'Import audio',
  'Import video',
  'Delete recording?',
  'This recording and its transcript will be permanently deleted.',
  'Cancel',
  'Recording {n}',
  'Recording',
  'Paused',
  'Done',
  'Discard this recording?',
  'Discard',
  'Keep recording',
  'Microphone access is off. Allow it in Settings to record.',
  'Transcription',
  'Translation',
  'Translate to English',
  'Whisper translates speech straight into English, fully offline.',
  'No transcript yet',
  'Transcribe',
  'Transcribing…',
  'Waiting in queue',
  'Transcription failed. Try again or pick another model.',
  'Transcribe again',
  'Language',
  'Model',
  'Copy',
  'Copied',
  'Export as TXT',
  'SRT subtitles',
  'VTT subtitles',
  'Share audio',
  'Rename',
  'Add to favorites',
  'Remove from favorites',
  'Speech language',
  'Auto-detect',
  'No speech was detected in this recording.',
  'Export',
  'Settings',
  'App language',
  'Default speech language',
  'Transcribe automatically',
  'Keep screen on while transcribing',
  'Haptic feedback',
  'AI models',
  'Active model',
  'None',
  'Storage used',
  'About',
  'Version',
  '100% offline · No servers · No account',
  'Audioform never sends your data anywhere. The internet is only needed once, to download a model.',
  'Downloaded models live on your device and work offline. Larger models are more accurate but slower.',
  'General',
  'Downloaded',
  'Available models',
  'Delete this model?',
  'You will need to download it again to use it.',
  'Could not import this file.',
  'Save',
  'OK',
  'Settings',
  'Download an AI model first',
  'Stop',
  'Transcription ready',
  'Recordings',
  'Today',
  'Yesterday',
  'Nothing found',
  'On device, private',
  'words',
  'Stop transcription',
  'Start transcription to get the text. Everything runs offline.',
  'Speed',
  'Welcome',
  'Appearance',
  'System',
  'Light',
  'Dark',
  'Import',
];

const _ru = <String>[
  'Выберите язык',
  'Его можно изменить в любое время в Настройках.',
  'Продолжить',
  'Расшифровка, которая не покидает телефон',
  'Audioform превращает речь в текст прямо на устройстве. Без интернета, серверов и аккаунтов.',
  'Конфиденциально',
  'Записи и тексты хранятся только на этом телефоне. Ничего никогда не загружается.',
  'Узбекский, английский, русский и другие',
  'Автоопределение языка, таймкоды, перевод на английский и экспорт в TXT, SRT и VTT.',
  'Далее',
  'Пропустить',
  'Выберите AI‑модель',
  'Модель скачивается один раз и хранится на телефоне. После этого всё работает полностью офлайн.',
  'Рекомендуем',
  'Скорость',
  'Точность',
  'Скачать',
  'Пауза',
  'Продолжить',
  'Выбрать',
  'Активна',
  'Удалить',
  'Повторить',
  'Для телефонов с {n} ГБ+ ОЗУ',
  'Позже',
  'Начать',
  'Не удалось скачать. Проверьте соединение и попробуйте снова.',
  'Для больших моделей рекомендуется Wi‑Fi.',
  'Поиск',
  'Все',
  'Избранное',
  'Пока нет записей',
  'Нажмите красную кнопку для записи или импортируйте аудио или видео.',
  'В очереди',
  'Расшифровка {p}%',
  'Ошибка',
  'Не расшифровано',
  'Скачайте модель, чтобы начать расшифровку',
  'Выбрать',
  'Запись',
  'Импорт аудио',
  'Импорт видео',
  'Удалить запись?',
  'Запись и её текст будут удалены без возможности восстановления.',
  'Отмена',
  'Запись {n}',
  'Идёт запись',
  'Пауза',
  'Готово',
  'Удалить эту запись?',
  'Удалить',
  'Продолжить запись',
  'Нет доступа к микрофону. Разрешите его в Настройках.',
  'Расшифровка',
  'Перевод',
  'Перевести на английский',
  'Whisper переводит речь сразу на английский — полностью офлайн.',
  'Текста пока нет',
  'Расшифровать',
  'Расшифровка…',
  'Ожидает в очереди',
  'Не удалось расшифровать. Повторите или выберите другую модель.',
  'Расшифровать заново',
  'Язык',
  'Модель',
  'Копировать',
  'Скопировано',
  'Экспорт в TXT',
  'Субтитры SRT',
  'Субтитры VTT',
  'Поделиться аудио',
  'Переименовать',
  'В избранное',
  'Убрать из избранного',
  'Язык речи',
  'Автоопределение',
  'В этой записи речь не обнаружена.',
  'Экспорт',
  'Настройки',
  'Язык приложения',
  'Язык речи по умолчанию',
  'Расшифровывать автоматически',
  'Не выключать экран при расшифровке',
  'Тактильный отклик',
  'AI‑модели',
  'Активная модель',
  'Нет',
  'Занято места',
  'О приложении',
  'Версия',
  '100% офлайн · Без серверов · Без аккаунта',
  'Audioform никуда не отправляет ваши данные. Интернет нужен только один раз — чтобы скачать модель.',
  'Скачанные модели хранятся на устройстве и работают офлайн. Большие модели точнее, но медленнее.',
  'Общие',
  'Скачанные',
  'Доступные модели',
  'Удалить модель?',
  'Чтобы снова её использовать, придётся скачать заново.',
  'Не удалось импортировать файл.',
  'Сохранить',
  'OK',
  'Настройки',
  'Сначала скачайте AI‑модель',
  'Стоп',
  'Расшифровка готова',
  'Записи',
  'Сегодня',
  'Вчера',
  'Ничего не найдено',
  'На устройстве, приватно',
  'слов',
  'Остановить расшифровку',
  'Запустите расшифровку, чтобы получить текст. Всё работает офлайн.',
  'Скорость',
  'Добро пожаловать',
  'Оформление',
  'Как в системе',
  'Светлое',
  'Тёмное',
  'Импорт',
];

/// Native name of a speech language code (for pickers).
String speechLanguageName(String code) => switch (code) {
      '' => L.t.autoDetect,
      'uz' => "O'zbekcha",
      'en' => 'English',
      'ru' => 'Русский',
      'tr' => 'Türkçe',
      'kk' => 'Қазақша',
      'tg' => 'Тоҷикӣ',
      'ar' => 'العربية',
      'de' => 'Deutsch',
      'fr' => 'Français',
      'es' => 'Español',
      'zh' => '中文',
      'ko' => '한국어',
      'ja' => '日本語',
      _ => code.toUpperCase(),
    };
