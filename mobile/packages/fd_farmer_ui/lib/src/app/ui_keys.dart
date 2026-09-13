import 'package:fd_domain/fd_domain.dart';

// Every ui.* key the screens speak. farmer_app's pack test proves the pack has each one;
// the raw-string check (Task 4) keeps screens from using anything else.
abstract final class UiKeys {
  static const navHome = 'ui.nav.home';
  static const navGallery = 'ui.nav.gallery';
  static const navDiagnose = 'ui.nav.diagnose';
  static const navHelp = 'ui.nav.help';
  static const navKhata = 'ui.nav.khata';
  static const repeat = 'ui.common.repeat';
  static const soundUnavailable = 'ui.common.sound_unavailable';
  static const comingSoon = 'ui.common.coming_soon';
  static const allow = 'ui.common.allow';
  static const notNow = 'ui.common.not_now';
  static const goHome = 'ui.common.go_home';
  static const testModel = 'ui.common.test_model';
  static const syncWaiting = 'ui.sync.waiting';
  static const homeDiagnoseNow = 'ui.home.diagnose_now';
  static const homeAllClear = 'ui.home.all_clear';
  static const homeTip = 'ui.home.tip';
  static const firstRunRole = 'ui.first_run.role';
  static const firstRunRoleFarmer = 'ui.first_run.role.farmer';
  static const firstRunRoleHelper = 'ui.first_run.role.helper';
  static const firstRunDistrict = 'ui.first_run.district';
  static const firstRunUpazila = 'ui.first_run.upazila';
  static const firstRunUnion = 'ui.first_run.union';
  static const firstRunCamera = 'ui.first_run.camera';
  static const captureShowLeaf = 'ui.capture.show_leaf';
  static const captureHoldSteady = 'ui.capture.hold_steady';
  static const captureMoreLight = 'ui.capture.more_light';
  static const captureLessGlare = 'ui.capture.less_glare';
  static const captureReady = 'ui.capture.ready';
  static const captureShutter = 'ui.capture.shutter';
  static const captureCant = 'ui.capture.cant';
  static const captureCameraDenied = 'ui.capture.camera_denied';
  static const captureStorageLow = 'ui.capture.storage_low';
  static const captureClearSent = 'ui.capture.clear_sent';
  static const captureContinueAnyway = 'ui.capture.continue_anyway';
  static const qualityBlurry = 'ui.quality.blurry';
  static const qualityTooDark = 'ui.quality.too_dark';
  static const qualityGlare = 'ui.quality.glare';
  static const qualityRetake = 'ui.quality.retake';
  static const qualityUseAnyway = 'ui.quality.use_anyway';
  static const diagnoseLooking = 'ui.diagnose.looking';
  static const diagnoseFailed = 'ui.diagnose.failed';
  static const resultLikely = 'ui.result.likely';
  static const resultAlsoMaybe = 'ui.result.also_maybe';
  static const resultLessCertain = 'ui.result.less_certain';
  static const resultTypicalSigns = 'ui.result.typical_signs';
  static const resultRuledOut = 'ui.result.ruled_out';
  static const resultPlan = 'ui.result.plan';
  static const resultStepDone = 'ui.result.step_done';
  static const resultDoNot = 'ui.result.do_not';
  static const resultSafety = 'ui.result.safety';
  static const resultCostFree = 'ui.result.cost_free';
  static const resultCostPurchase = 'ui.result.cost_purchase';
  static const resultAskWorkerFirst = 'ui.result.ask_worker_first';
  static const resultAskPerson = 'ui.result.ask_person';
  static const resultSaved = 'ui.result.saved';
  static const resultHealthy = 'ui.result.healthy';
  static const resultNotSure = 'ui.result.not_sure';
  static const resultNotRice = 'ui.result.not_rice';
  static const resultTryAgain = 'ui.result.try_again';
  static const unsureWhatToAsk = 'ui.unsure.what_to_ask';
  static const unsureOneMorePhoto = 'ui.unsure.one_more_photo';
  static const oosOtherCrop = 'ui.oos.other_crop';
  static const oosOnlyRice = 'ui.oos.only_rice';
  static const oosSecond = 'ui.oos.second';
  static const resultNotRight = 'ui.result.not_right';
  static const disputeNoted = 'ui.dispute.noted';
  static const disputeNewPhoto = 'ui.dispute.new_photo';
  static const bandVerySure = 'ui.band.very_sure';
  static const bandFairlySure = 'ui.band.fairly_sure';
  static const bandUnsure = 'ui.band.unsure';
  static const bandDontKnow = 'ui.band.dont_know';
  static const helpIntro = 'ui.help.intro';
  static const helpCallCentre = 'ui.help.call_centre';
  static const galleryPhoto = 'ui.gallery.photo';
  static const galleryWhich = 'ui.gallery.which';
  static const galleryEmpty = 'ui.gallery.empty';
  static const diseaseMatched = 'ui.disease.matched';
  static const diseaseAbout = 'ui.disease.about';
  static const diseaseCallCentre = 'ui.disease.call_centre';
  static const diseaseFirstSteps = 'ui.disease.first_steps';
  static const diseaseMedicine = 'ui.disease.medicine';
  static const diseaseTakePhoto = 'ui.disease.take_photo';
  static const galleryIntro = 'ui.gallery.intro';
  static const galleryPrevious = 'ui.gallery.previous';
  static const galleryNext = 'ui.gallery.next';
  static const galleryMatch = 'ui.gallery.match';
  static const galleryUnmatch = 'ui.gallery.unmatch';
  static const galleryNeedThree = 'ui.gallery.need_three';
  static const galleryReady = 'ui.gallery.ready';
  static const galleryViewDisease = 'ui.gallery.view_disease';
  static const galleryStartOver = 'ui.gallery.start_over';
  static const helpConnect = 'ui.help.connect';
  static const helpConnected = 'ui.help.connected';
  static const helpCode = 'ui.help.code';
  static const helpConnecting = 'ui.help.connecting';
  static const helpConnectFailed = 'ui.help.connect_failed';
  static const khataIntro = 'ui.khata.intro';
  static const khataEmpty = 'ui.khata.empty';
  static const khataOpen = 'ui.khata.open';
  static const khataClosed = 'ui.khata.closed';
  static const khataNotSure = 'ui.khata.not_sure';
  static const khataNotRice = 'ui.khata.not_rice';
  static const khataHealthy = 'ui.khata.healthy';
  static const provisionalFirstLook = 'ui.provisional.first_look';
  static const askOneMore = 'ui.ask.one_more';
  static const askExample = 'ui.ask.example';
  static const askTake = 'ui.ask.take';
  static const askEnough = 'ui.ask.enough';
  static const askCertainty = 'ui.ask.certainty';
  static const incidenceIntro = 'ui.incidence.intro';
  static const incidenceYes = 'ui.incidence.yes';
  static const incidenceNo = 'ui.incidence.no';
  static const incidenceDone = 'ui.incidence.done';
  static const incidenceSkip = 'ui.incidence.skip';
  static const resultWidespread = 'ui.result.widespread';
  static const resultProvisional = 'ui.result.provisional';
  static const startQuestion = 'ui.start.question';
  static const startPhoto = 'ui.start.photo';
  static const startDescribe = 'ui.start.describe';
  static const describePart = 'ui.describe.part';
  static const describeSymptom = 'ui.describe.symptom';
  static const describeNone = 'ui.describe.none';
  static const describeYes = 'ui.describe.yes';
  static const describeNo = 'ui.describe.no';
  static const describeLowerCeiling = 'ui.describe.lower_ceiling';
  static const captureDeniedDescribe = 'ui.capture.denied_describe';
  static const followUpQuestion = 'ui.follow_up.question';
  static const followUpResolved = 'ui.follow_up.resolved';
  static const followUpImproving = 'ui.follow_up.improving';
  static const followUpNoChange = 'ui.follow_up.no_change';
  static const followUpWorse = 'ui.follow_up.worse';
  static const followUpWillRemind = 'ui.follow_up.will_remind';
  static const outcomeResolved = 'ui.outcome.resolved';
  static const outcomeImproving = 'ui.outcome.improving';
  static const outcomeNoChange = 'ui.outcome.no_change';
  static const outcomeWorse = 'ui.outcome.worse';
  static const homeFollowUpDue = 'ui.home.follow_up_due';
  static const notifyTitle = 'ui.notify.title';
  static const notifyBody = 'ui.notify.body';
  static const notifyChannel = 'ui.notify.channel';
  static const incidencePlants = [
    'ui.incidence.plant_1',
    'ui.incidence.plant_2',
    'ui.incidence.plant_3',
    'ui.incidence.plant_4',
  ];
  // One recorded sentence per answer, because the pack has no digit clips (P2a-7).
  static const incidenceSentences = [
    'ui.incidence.0_of_3',
    'ui.incidence.1_of_3',
    'ui.incidence.2_of_3',
    'ui.incidence.3_of_3',
    'ui.incidence.0_of_4',
    'ui.incidence.1_of_4',
    'ui.incidence.2_of_4',
    'ui.incidence.3_of_4',
    'ui.incidence.4_of_4',
  ];
  static const urgencies = [
    'ui.urgency.spreading',
    'ui.urgency.some_plants',
    'ui.urgency.not_spreading',
    'ui.urgency.monitor',
  ];

  // The question for the nth plant, counting from 1.
  static String incidencePlant(int n) => 'ui.incidence.plant_$n';

  static String incidenceSentence(Incidence incidence) =>
      'ui.incidence.${incidence.affected}_of_${incidence.checked}';

  static String urgency(Urgency urgency) => 'ui.urgency.${urgency.wire}';

  static String followUpAnswer(Outcome outcome) =>
      'ui.follow_up.${outcome.wire}';

  static String outcomeResponse(Outcome outcome) =>
      'ui.outcome.${outcome.wire}';

  static const all = [
    navHome,
    navGallery,
    navDiagnose,
    navHelp,
    navKhata,
    repeat,
    soundUnavailable,
    comingSoon,
    allow,
    notNow,
    goHome,
    testModel,
    syncWaiting,
    homeDiagnoseNow,
    homeAllClear,
    homeTip,
    firstRunRole,
    firstRunRoleFarmer,
    firstRunRoleHelper,
    firstRunDistrict,
    firstRunUpazila,
    firstRunUnion,
    firstRunCamera,
    captureShowLeaf,
    captureHoldSteady,
    captureMoreLight,
    captureLessGlare,
    captureReady,
    captureShutter,
    captureCant,
    captureCameraDenied,
    captureStorageLow,
    captureClearSent,
    captureContinueAnyway,
    qualityBlurry,
    qualityTooDark,
    qualityGlare,
    qualityRetake,
    qualityUseAnyway,
    diagnoseLooking,
    diagnoseFailed,
    resultLikely,
    resultAlsoMaybe,
    resultLessCertain,
    resultTypicalSigns,
    resultRuledOut,
    resultPlan,
    resultStepDone,
    resultDoNot,
    resultSafety,
    resultCostFree,
    resultCostPurchase,
    resultAskWorkerFirst,
    resultAskPerson,
    resultSaved,
    resultHealthy,
    resultNotSure,
    resultNotRice,
    resultTryAgain,
    unsureWhatToAsk,
    unsureOneMorePhoto,
    oosOtherCrop,
    oosOnlyRice,
    oosSecond,
    resultNotRight,
    disputeNoted,
    disputeNewPhoto,
    bandVerySure,
    bandFairlySure,
    bandUnsure,
    bandDontKnow,
    helpIntro,
    helpCallCentre,
    galleryPhoto,
    galleryWhich,
    galleryEmpty,
    diseaseMatched,
    diseaseAbout,
    diseaseCallCentre,
    diseaseFirstSteps,
    diseaseMedicine,
    diseaseTakePhoto,
    galleryIntro,
    galleryPrevious,
    galleryNext,
    galleryMatch,
    galleryUnmatch,
    galleryNeedThree,
    galleryReady,
    galleryViewDisease,
    galleryStartOver,
    helpConnect,
    helpConnected,
    helpCode,
    helpConnecting,
    helpConnectFailed,
    khataIntro,
    khataEmpty,
    khataOpen,
    khataClosed,
    khataNotSure,
    khataNotRice,
    khataHealthy,
    provisionalFirstLook,
    askOneMore,
    askExample,
    askTake,
    askEnough,
    askCertainty,
    incidenceIntro,
    incidenceYes,
    incidenceNo,
    incidenceDone,
    incidenceSkip,
    resultWidespread,
    resultProvisional,
    startQuestion,
    startPhoto,
    startDescribe,
    describePart,
    describeSymptom,
    describeNone,
    describeYes,
    describeNo,
    describeLowerCeiling,
    captureDeniedDescribe,
    followUpQuestion,
    followUpResolved,
    followUpImproving,
    followUpNoChange,
    followUpWorse,
    followUpWillRemind,
    outcomeResolved,
    outcomeImproving,
    outcomeNoChange,
    outcomeWorse,
    homeFollowUpDue,
    notifyTitle,
    notifyBody,
    notifyChannel,
    ...incidencePlants,
    ...incidenceSentences,
    ...urgencies,
  ];
}
