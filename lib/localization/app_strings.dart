/// Centralized strings for the application (Uzbek language)
/// All UI text should be referenced from here
class AppStrings {
  AppStrings._();

  // ===== ERRORS =====
  static const String serverError = "Server öçib qolgan bölişi mumkin.";
  static const String networkError =
      "Internet yoki server bilan muammo yuz berdi.";
  static const String noAccess =
      "Bu maʼlumotni köriş uçun ruxsatingiz yöq yoki u öçirilgan";

  // ===== PLANTATION TYPES =====
  static const String bog = "Boğ";
  static const String uzumzor = "Uzumzor";
  static const String issiqxona = "Issiqxona";

  // Bog types
  static const String bogIntensiv = "Intensiv";
  static const String bogMahalliy = "Mahalliy";

  // Bog subtypes
  static const String bogPakana = "Pakana";
  static const String bogYarimPakana = "Yarim pakana";

  // Uzum types
  static const String uzumXoraki = "Xöraki";
  static const String uzumKishmish = "Kişmiş bop";
  static const String uzumSanoat = "Sanoat bop (vino bop)";

  // Issiqxona types
  static const String issiqxonaMahalliy = "Mahalliy";
  static const String issiqxonaZamonaviy = "Zamonaviy";

  // ===== LAND TYPES =====
  static const String yerLalmi = "Lalmi";
  static const String yerTogoldi = "Toğoldi";
  static const String yerAdir = "Adir";
  static const String yerSuvli = "Suvli maydon";

  // ===== SUBSIDY TYPES =====
  static const String subsidiyaTomchilatib =
      "Tomçilatib suğoriş tizimlari uçun";
  static const String subsidiyaQuduq = "Quduq/nasos stantsiyalari uçun";
  static const String subsidiyaKochat = "Köçat uçun";
  static const String subsidiyaShpalier = "Şpaller uçun";
  static const String subsidiyaLimon = "Limon uçun";
  static const String subsidiyaMuqobilenergiya = "Muqobil energiya uçun";

  // ===== REGIONS =====
  static const String regionTashkent = "Toşkent";
  static const String regionAndijan = "Andijon";
  static const String regionBukhara = "Buxoro";
  static const String regionFergana = "Farğona";
  static const String regionJizzakh = "Jizzax";
  static const String regionKashkadarya = "Qaşqadaryo";
  static const String regionNavoi = "Navoiy";
  static const String regionNamangan = "Namangan";
  static const String regionSamarkand = "Samarqand";
  static const String regionSirdarya = "Sirdaryo";
  static const String regionSurkhandarya = "Surxondaryo";
  static const String regionKarakalpakstan = "Qoraqalpoğiston";
  static const String regionKhorezm = "Xorazm";

  // ===== VALIDATION ERRORS =====
  static const String errorNotUsableAreaInvalid =
      "Foydalanişga yaroqsiz yerlar notöğri yoki böş, töldiring";
  static const String errorEmptyAreaInvalid =
      "Oçiq maydon notöğri yoki böş, töldiring";

  // ===== BUTTONS =====
  static const String buttonAdd = "Qöşiş";
  static const String buttonSave = "Saqlaş";
  static const String buttonCancel = "Bekor qiliş";
  static const String buttonDelete = "Öçiriş";
  static const String buttonSearch = "Qidiriş";
  static const String buttonTryAgain = "Qayta urinib köring";
  static const String buttonBack = "Orqaga";
  static const String buttonSelect = "Tanlaş";
  static const String loading = "Yuklanmoqda…";

  // ===== SEARCH =====
  static const String searchHint = "Qidiruv…";
  static const String searchClear = "Qidiruvni tozalaş";

  // ===== YEAR PICKER =====
  static const String yearLabel = "Yil";
  static const String yearHint = "Yilni tanlang";

  // ===== DOCUMENT FILES =====
  static const String fileUpload = "Yuklaş";
  static const String fileReplace = "Almaştiriş";
  static const String fileRemove = "Faylni olib taşlaş";

  // ===== APP UPDATE =====
  static const String updateTitle = "Ilovani yangilang";
  static const String updateMessage =
      "Ilovaning yangi versiyasi çiqdi. Işlaşni davom ettiriş uçun uni "
      "örnating.";
  static const String updateCurrentVersion = "Joriy versiya";
  static const String updateRequiredVersion = "Kerakli versiya";
  static const String updateButton = "Yangilaş";
  static const String updateNoLink = "Yuklab oliş havolasi topilmadi";
  static const String updateNoChecksum =
      "Faylni tekşiriş uçun nazorat summasi notöğri";
  static const String updateAllowUnknownSources =
      "Nomaʼlum manbalardan örnatişga ruxsat bering va qayta urinib köring";
  static const String updateInstallerFailed =
      "Örnatiş oynasini oçib bölmadi. Qayta urinib köring";
  static const String updateDownloadFailed = "Yuklab olişda xatolik yuz berdi";
  static const String updateFileCorrupted =
      "Yuklangan fayl buzilgan. Qayta urinib köring";
  static const String updateInstallFailed =
      "Yangilanişni örnatib bölmadi. Qayta urinib köring";

  // ===== HOME PAGE =====
  static const String approved = "Tasdiqlangan";
  static const String pending = "Körib çiqilmoqda";
  static const String rejected = "Rad etilgan";
  static const String deletionRequested = "Öçiriş sörovi yuborilgan";

  // ===== PLANTATION FIELDS =====
  static const String fieldInn = "INN";
  static const String fieldGardenYear = "Boğ barpo etilgan yil";
  static const String fieldFertilityScore = "Bonitet bali";
  static const String fieldRootstockType = "Payvandtag turi";

  // ===== MAPS =====
  static const String mapViewPlantation = "Plantatsiyani köriş";

  // ===== NEARBY (GA-33) =====
  static const String nearbyTitle = "Yaqin plantatsiyalar";
  static const String nearbyNewArea = "Yangi maydon";
  static const String nearbyPickFarmer = "Fermerni tanlang";
  static const String farmerEditNoAccess =
      "Bu fermerni tahrirlaşga ruxsatingiz yöq";
  static const String nearbySearchHint = "ID, F.I.O., INN, kontur...";
  static const String nearbyMap = "Xarita";
  static const String nearbyList = "Röyxat";
  static const String nearbyFilters = "Filtrlar";
  static const String nearbyZoomIn =
      "Plantatsiyalarni köriş uçun xaritani yaqinlaştiring";
  static const String nearbyTooMany =
      "Bu hududda plantatsiyalar juda köp. Çegaralarni köriş uçun yaqinlaştiring";
  static const String nearbyLocationOff =
      "Joylaşuv aniqlanmadi. Yaqinlarini köriş uçun joylaşuvni yoqing";
  static const String nearbyListNoLocation =
      "Joylaşuv yöq: avval yangi qöşilganlar körsatiladi";
  static const String nearbyEmpty = "Plantatsiyalar topilmadi";
  static const String nearbyOnMap = "Xaritada";
  static const String nearbyDetails = "Batafsil";
  static const String nearbyMine = "Meniki";
  static const String nearbyOnlyMine = "Faqat meniki";
  static const String nearbyOnlyMyDistrict = "Faqat mening tumanim";
  static const String nearbyRegion = "Viloyat";
  static const String nearbyDistrict = "Tuman";
  static const String nearbyAllRegions = "Barça viloyatlar";
  static const String nearbyStatus = "Holati";
  static const String nearbyFruit = "Meva turi";
  static const String nearbyApply = "Qöllaş";
  static const String nearbyReset = "Filtrlarni tozalaş";
  static const String nearbyArea = "Hudud";
  static const String nearbyAll = "Barçasi";
  static const String nearbyPickRegionFirst = "Avval viloyatni tanlang";
  static const String nearbyDone = "Tayyor";
  static String nearbySelected(int n) => "$n ta tanlangan";
  static const String nearbyInside = "Siz şu yerdasiz";
  static const String statusPending = "Körib çiqilmoqda";
  static const String statusApproved = "Tasdiqlangan";
  static const String statusRejected = "Rad etilgan";

  // ===== TASKS =====
  static const String tasks = "Vazifalar";
  static const String taskTitle = "Vazifa";
  static const String taskNotFound = "Vazifa topilmadi.";
  static const String taskLoadFailed = "Vazifani yuklab bölmadi.";
  static const String taskStatusUpdated = "Vazifa holati yangilandi";
  static const String taskStatusChangeFailed =
      "Vazifa holatini özgartirib bölmadi.";
  static const String taskNoPermission = "Bu amal uçun ruxsat yöq.";
  static const String tasksEmpty = "Sizga biriktirilgan vazifa yöq";
  static const String tasksEmptyFiltered = "Tanlangan filtr böyiça vazifa yöq";
  static const String tasksClearFilter = "Filtrni tozalaş";
  static const String tasksLoadMore = "Qolganlarini köriş";
  static const String pullToRefresh =
      "Maʼlumotlarni yangilaş uçun pastga torting";
  static const String taskOverdue = "Muddati ötgan";
  static const String taskDeadline = "Muddat";
  static const String taskAssignedBy = "Biriktirgan";
  static const String taskDistrict = "Tuman";
  static const String taskCreatedAt = "Yaratilgan";
  static const String taskStartedAt = "Boşlangan";
  static const String taskCompletedAt = "Topşirilgan";
  static const String taskReviewedAt = "Tekşirilgan";
  static const String taskDescription = "Tavsif";
  static const String taskResultComment = "Bajaruvçi izohi";
  static const String taskReviewComment = "Tekşiruvçi izohi";
  static const String taskFile = "Ilova qilingan fayl";
  static const String taskFileOpen = "Oçiş";
  static const String taskFileOpenFailed = "Faylni oçib bölmadi";
  static const String taskComment = "Izoh";
  static const String taskCommentRequired = "Izoh (majburiy)";

  /// TalkBack-суффикс обязательного поля: «Yer turi, majburiy».
  static const String requiredSuffix = "majburiy";
  static const String taskCommentHint = "Nima qilinganini yozing";
  static const String taskCommentEmptyError = "Bajarilgan iş haqida yozing";
  static const String taskCommentSend = "Yuboriş";
  static const String konturLabel = "Kontur raqami";
  static const String konturHint = "Masalan: 125A";
  static const String taskCommentDiscardTitle = "Özgarişlar saqlanmagan";
  static const String taskCommentDiscardBody =
      "Çiqsangiz, yozilgan izoh yöqoladi.";
  static const String taskCommentDiscardStay = "Qoliş";
  static const String taskCommentDiscardLeave = "Çiqiş";
  static const String taskPlantationArea = "Maydon";
  static const String taskPlantationModeration = "Moderatsiya";
  static String taskPlantationNumber(int id) => plantationTitle(id);

  /// Номер плантации — один формат на всех экранах: «№ 10234».
  static String plantationNo(Object? id) => "№\u00A0$id";
  static String plantationTitle(Object? id) =>
      "Plantatsiya ${plantationNo(id)}";

  // Task statuses
  static const String taskStatusNew = "Yangi";
  static const String taskStatusInProgress = "Işda";
  static const String taskStatusDone = "Bajarildi, tekşirilmoqda";
  static const String taskStatusAccepted = "Qabul qilindi";
  static const String taskStatusRejected = "Qaytarildi";

  // Task actions
  static const String taskActionStart = "Işni boşlaş";
  static const String taskActionSubmit = "Topşiriş";
  static const String taskActionResume = "Işni davom ettiriş";

  // Task submit gates (GPS + moderation)
  static const String taskLocationUnavailable =
      "Joylaşuvni aniqlab bölmadi. GPS yoqilganligini tekşiring va "
      "qayta urinib köring";
  static String taskTooFarFromPlantation(String limitLabel) =>
      "Siz plantatsiyaning $limitLabel km radiusida emassiz. "
      "Topşiriş uçun yaqinroq boring";
  static const String taskMustResubmitPlantation =
      "Plantatsiya hali rad etilgan. Avval joyida tahrirlang va "
      "moderatsiyaga qayta yuboring.";
  static const String taskPlantationNoCoords =
      "Plantatsiya koordinatalari topilmadi. Avval plantatsiyani oçib tekşiring.";
  static const String taskEditOnSite = "Tahrirlaş (joyida)";

  // ===== BLOCKED =====
  static const String blockedTitle = "Ilova bloklangan";
  static const String blockedMessage =
      "Ilovadan foydalaniş vaqtinça çeklangan. Sababini biliş uçun "
      "qöllab-quvvatlaş xizmatiga yozing.";
  static const String blockedContactBot = "@geoagro_bot botiga yoziş";
  static const String blockedRecheck = "Qayta tekşiriş";
  static const String blockedStill = "Ilova hali ham bloklangan";
  static const String telegramOpenFailed =
      "Telegram oçilmadi. Telegramda @geoagro_bot botini qidiring.";

  // ===== PROFILE =====
  static const String logout = "Çiqiş";
  static const String logoutTitle = "Akkauntdan çiqiş";
  static const String logoutMessage = "Akkauntdan çiqmoqçimisiz?";
  static const String loggingOut = "Çiqilmoqda…";
  static String logoutQueueWarning(int count) =>
      "Navbatda $count ta yuborilmagan yozuv bor. Çiqsangiz, ular "
      "öçib ketadi.";
  static const String profileLoadFailed = "Profil maʼlumotlari yuklanmadi";
  static const String permissionDenied = "Ruxsat berilmadi";
  static const String permissionOpenSettings = "Sozlamalar";
  static const String permissionMediaTitle = "Kamera va galereya";
  static const String permissionMediaSubtitle =
      "Ilova sozlamalarida boşqariladi";

  // ===== QUEUE =====
  static const String queueHint =
      "Internet paydo bölganda yozuvlar avtomatik yuboriladi.";
  static const String queueOffline =
      "Internet yöq. Yozuvlar navbatda kutib turibdi.";
  static const String queueRetryStarted = "Qayta yuboriş boşlandi";
  static const String queueDeleted = "Navbatdan öçirildi";
  static const String queueFollowUpPending =
      "Plantatsiya yaratildi · joylaşuv/izoh navbatda";

  // ===== EMPTY STATES =====
  static const String emptyStateNoData = "Maʼlumot topilmadi";
}

/// Helper class for getting localized values from maps
class AppLocalizedMaps {
  AppLocalizedMaps._();

  static Map<int, String> get plantationTypes => {
        1: AppStrings.bog,
        2: AppStrings.uzumzor,
        3: AppStrings.issiqxona,
      };

  static Map<int, String> get issiqxonaTypes => {
        1: AppStrings.issiqxonaMahalliy,
        2: AppStrings.issiqxonaZamonaviy,
      };

  static Map<int, String> get uzumTypes => {
        1: AppStrings.uzumXoraki,
        2: AppStrings.uzumKishmish,
        3: AppStrings.uzumSanoat,
      };

  static Map<int, String> get bogTypes => {
        1: AppStrings.bogIntensiv,
        2: AppStrings.bogMahalliy,
      };

  static Map<int, String> get bogSubtypes => {
        1: AppStrings.bogPakana,
        2: AppStrings.bogYarimPakana,
      };

  static Map<int, String> get yerTuri => {
        1: AppStrings.yerLalmi,
        2: AppStrings.yerTogoldi,
        3: AppStrings.yerAdir,
        4: AppStrings.yerSuvli,
      };

  static Map<int, String> get subsidyTypes => {
        1: AppStrings.subsidiyaTomchilatib,
        2: AppStrings.subsidiyaQuduq,
        3: AppStrings.subsidiyaKochat,
        4: AppStrings.subsidiyaShpalier,
        5: AppStrings.subsidiyaLimon,
        6: AppStrings.subsidiyaMuqobilenergiya,
      };

  static Map<int, String> get regions => {
        1: AppStrings.regionTashkent,
        2: AppStrings.regionAndijan,
        3: AppStrings.regionBukhara,
        4: AppStrings.regionFergana,
        5: AppStrings.regionJizzakh,
        6: AppStrings.regionKashkadarya,
        7: AppStrings.regionNavoi,
        8: AppStrings.regionNamangan,
        9: AppStrings.regionSamarkand,
        10: AppStrings.regionSirdarya,
        11: AppStrings.regionSurkhandarya,
        12: AppStrings.regionKarakalpakstan,
        13: AppStrings.regionKhorezm,
      };
}
