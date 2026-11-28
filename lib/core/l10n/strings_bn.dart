import '../auth/account_role.dart';
import '../auth/permission.dart';
import '../privacy/privacy_settings.dart';
import '../security/validation_issue.dart';
import '../tournament/tournament_enums.dart';
import 'app_formats.dart';
import 'app_language.dart';
import 'app_strings.dart';

class BanglaStrings extends AppStrings {
  const BanglaStrings();

  @override
  AppLanguage get language => AppLanguage.bangla;

  @override
  String get tabHome => 'হোম';
  @override
  String get tabExplore => 'খুঁজুন';
  @override
  String get tabCreate => 'তৈরি করুন';
  @override
  String get tabMySports => 'আমার খেলা';
  @override
  String get tabProfile => 'প্রোফাইল';

  @override
  String get goHome => 'হোমে যান';
  @override
  String get tryAgain => 'আবার চেষ্টা করুন';
  @override
  String get signIn => 'সাইন ইন';
  @override
  String get continueWithoutSigningIn => 'সাইন ইন ছাড়াই চালিয়ে যান';
  @override
  String get notSignedIn => 'সাইন ইন করা নেই';
  @override
  String get signInComingSoon => 'সাইন ইন সুবিধা ধাপ ১.১-এ তৈরি হবে।';
  @override
  String get linkInvalid => 'এই লিংকটি সঠিক নয়।';
  @override
  String get linkTitle => 'লিংক';
  @override
  String get pageNotFoundTitle => 'পাওয়া যায়নি';
  @override
  String get pageNotFoundMessage => 'এই পাতাটি নেই।';
  @override
  String get noAccessTitle => 'প্রবেশ নেই';
  @override
  String get noAccessMessage => 'এই পাতাটি দেখার অনুমতি আপনার নেই।';
  @override
  String get noAccessHint =>
      'আয়োজকের কাছে অনুমতি চান, অথবা অন্য অ্যাকাউন্টে সাইন ইন করুন।';

  @override
  String get welcome => 'স্বাগতম';
  @override
  String get homeIntro => 'আপনার এলাকার টুর্নামেন্ট এখানে দেখা যাবে (ধাপ ১.৫)।';
  @override
  String get quickLinks => 'দ্রুত লিংক';
  @override
  String get exploreIntro => 'টুর্নামেন্ট, দল, খেলোয়াড়, কোচ ও মাঠ খুঁজুন।';
  @override
  String get createIntro => 'টুর্নামেন্ট, দল, ক্লাব বা প্রোফাইল তৈরি করুন।';
  @override
  String get mySportsIntro => 'আপনার সব খেলার তথ্য এক জায়গায়।';

  @override
  String stepLabel(String step) => 'ধাপ ${formats.digits(step)}';
  @override
  String builtInStep(String step) =>
      'ধাপ ${formats.digits(step)}-এ তৈরি হবে';
  @override
  String accessLine(String access) => 'প্রবেশাধিকার: $access';
  @override
  String get idLabel => 'আইডি';
  @override
  String get accessAnyone => 'যে কেউ';
  @override
  String get accessSignedIn => 'সাইন ইন করা ব্যক্তি';

  @override
  String get errorTitle => 'কিছু একটা সমস্যা হয়েছে';
  @override
  String get offlineTitle => 'আপনি অফলাইনে আছেন';
  @override
  String get offlineMessage =>
      'সংরক্ষিত তথ্য দেখানো হচ্ছে। ইন্টারনেট ফিরলে নতুন তথ্য আসবে।';

  @override
  String offlineWithPending(int count) =>
      'অফলাইন। ${formats.number(count)}টি পরিবর্তন এই ফোনে জমা আছে, '
      'ইন্টারনেট এলে নিজে থেকেই সিঙ্ক হবে।';
  @override
  String get offlineNoPending =>
      'আপনি অফলাইনে আছেন। ইন্টারনেট ফিরলে সংরক্ষিত পরিবর্তন সিঙ্ক হবে।';
  @override
  String get syncing => 'সিঙ্ক হচ্ছে...';
  @override
  String changesFailed(int count) =>
      '${formats.number(count)}টি পরিবর্তন সংরক্ষণ করা যায়নি।';
  @override
  String changesWaiting(int count) =>
      '${formats.number(count)}টি পরিবর্তন সিঙ্কের অপেক্ষায় আছে।';

  @override
  String get privacyTitle => 'গোপনীয়তা সেটিংস';
  @override
  String get privacyWhoCanSee => 'কে দেখতে পারবে';
  @override
  String get privacyPhone => 'ফোন নম্বর';
  @override
  String get privacyAge => 'বয়স';
  @override
  String get privacyPhoto => 'প্রোফাইল ছবি';
  @override
  String get privacyContact => 'যোগাযোগ';
  @override
  String get privacyWhoCanMessage => 'কে আমাকে মেসেজ পাঠাতে পারবে';
  @override
  String get privacyFindByPhone => 'ফোন নম্বর দিয়ে অন্যরা আমাকে খুঁজে পাবে';
  @override
  String get privacyPlayers => 'খেলোয়াড়';
  @override
  String get privacyTalentSearch => 'প্রতিভা খোঁজায় আমাকে দেখান';
  @override
  String get privacyTalentSearchHint =>
      'ক্লাব ও একাডেমি আপনার প্রোফাইল খুঁজে পাবে।';
  @override
  String get privacyShowStats => 'আমার ম্যাচের পরিসংখ্যান দেখান';
  @override
  String get privacyFooter =>
      'এই পছন্দগুলো আপাতত এই ফোনে সংরক্ষিত থাকে। সাইন ইন চালু হলে এগুলো '
      'আপনার অ্যাকাউন্টের সাথে যুক্ত হবে।';

  @override
  String get languageTitle => 'ভাষা';
  @override
  String get languageIntro => 'অ্যাপের ভাষা বেছে নিন।';

  @override
  String get appearanceTitle => 'চেহারা';

  @override
  String get appearanceIntro => 'অ্যাপ কেমন দেখাবে তা বেছে নিন।';

  @override
  String get appearanceDark => 'ডার্ক';

  @override
  String get appearanceLight => 'লাইট';

  @override
  String get appearanceSystem => 'ফোনের মতো';

  @override
  String get homeBannerTitle => 'নিজের টুর্নামেন্ট তৈরি করুন!';

  @override
  String get homeBannerBody => 'আপনার খেলার আয়োজনকে জীবন্ত করে তুলুন।';

  @override
  String get actionCreateTournament => 'টুর্নামেন্ট তৈরি করুন';

  @override
  String get quickDiscoverTitle => 'টুর্নামেন্ট খুঁজুন';

  @override
  String get quickDiscoverBody => 'খুঁজুন ও যোগ দিন';

  @override
  String get quickCreateBody => 'আয়োজন শুরু করুন';

  @override
  String get quickJoinTitle => 'টুর্নামেন্টে যোগ দিন';

  @override
  String get quickJoinBody => 'অংশ নিন';

  @override
  String get trendingTitle => 'জনপ্রিয় টুর্নামেন্ট';

  @override
  String get liveMatchesTitle => 'লাইভ ম্যাচ';

  @override
  String get seeAll => 'সব দেখুন';

  @override
  String get searchHint => 'টুর্নামেন্ট খুঁজুন...';

  @override
  String get trendingEmpty => 'জনপ্রিয় টুর্নামেন্ট এখানে দেখা যাবে।';

  @override
  String get liveEmpty => 'এখন যে ম্যাচ চলছে তা এখানে দেখা যাবে।';

  @override
  String get authWelcomeBack => 'আবার স্বাগতম!';

  @override
  String get authSignInSubtitle => 'চালিয়ে যেতে মোবাইল নম্বর দিয়ে সাইন ইন করুন।';

  @override
  String get authPhoneLabel => 'মোবাইল নম্বর';

  @override
  String get authPhoneHint => 'যেমন 01712345678';

  @override
  String get authSendCode => 'কোড পাঠান';

  @override
  String get authTermsNote => 'চালিয়ে গেলে আপনি শর্তাবলি ও গোপনীয়তা নীতিতে সম্মত হচ্ছেন।';

  @override
  String get authVerifyHeading => 'কোড লিখুন';

  @override
  String get authVerify => 'যাচাই করুন';

  @override
  String get authResend => 'কোড আবার পাঠান';

  @override
  String get authChangeNumber => 'নম্বর বদলান';

  @override
  String get authCodeResent => 'নতুন কোড পাঠানো হয়েছে।';

  @override
  String get authCodeWrong => 'কোডটি ঠিক নয় বা মেয়াদ শেষ। দেখে নিন বা নতুন কোড নিন।';

  @override
  String get authTooMany => 'অনেকবার চেষ্টা হয়েছে। কয়েক মিনিট অপেক্ষা করুন।';

  @override
  String get authOffline => 'ইন্টারনেট নেই। সংযোগ দিয়ে আবার চেষ্টা করুন।';

  @override
  String get authSomethingWrong => 'কিছু ভুল হয়েছে। আবার চেষ্টা করুন।';

  @override
  String get authPreviewHint => 'প্রিভিউ মোড: এসএমএস যায় না। কোড হিসেবে 123456 দিন।';

  @override
  String get profileSetupHeading => 'আপনার পরিচয় দিন';

  @override
  String get profileSetupIntro => 'এতে আয়োজক ও দল আপনাকে চিনতে পারবে।';

  @override
  String get profileName => 'পুরো নাম';

  @override
  String get profileNameHint => 'আপনার নাম';

  @override
  String get profileDivision => 'বিভাগ';

  @override
  String get profileDivisionHint => 'বিভাগ বেছে নিন';

  @override
  String get profileDivisionNone => 'বাছা হয়নি';

  @override
  String get profileRoleTitle => 'আমি মূলত চাই';

  @override
  String get roleFanTitle => 'দর্শক';

  @override
  String get roleFanBody => 'অনুসরণ করুন ও খবর রাখুন';

  @override
  String get roleOrganizerTitle => 'আয়োজক';

  @override
  String get roleOrganizerBody => 'টুর্নামেন্ট বানান ও চালান';

  @override
  String get rolePlayerTitle => 'খেলোয়াড়';

  @override
  String get rolePlayerBody => 'আপনার দল নিয়ে টুর্নামেন্টে অংশ নিন';

  @override
  String get roleNote => 'পরে বদলাতে পারবেন। এতে আপনার অনুমতি বদলায় না।';

  @override
  String get photoAdd => 'ছবি দিন';

  @override
  String get photoChange => 'ছবি বদলান';

  @override
  String get photoRemove => 'ছবি সরান';

  @override
  String get photoFailed => 'ছবিটি নেওয়া যায়নি। অন্য ছবি চেষ্টা করুন।';

  @override
  String get profileContinue => 'চালিয়ে যান';

  @override
  String get profileSave => 'সংরক্ষণ করুন';

  @override
  String get profileSaved => 'প্রোফাইল সংরক্ষণ হয়েছে।';

  @override
  String get profileUseOtherNumber => 'অন্য নম্বর ব্যবহার করুন';

  @override
  String get signOut => 'সাইন আউট';

  @override
  String get signOutTitle => 'সাইন আউট করবেন?';

  @override
  String get signOutBody => 'আবার মোবাইল নম্বর দিয়ে সাইন ইন করতে পারবেন।';

  @override
  String get actionCancel => 'বাতিল';

  @override
  String get profileSignedOutHint => 'টুর্নামেন্ট বানাতে ও যোগ দিতে সাইন ইন করুন।';

  @override
  String get locationLabel => 'আপনার এলাকা';

  @override
  String get locationHint => 'এলাকা বেছে নিন';

  @override
  String get locationSheetTitle => 'লোকেশন বাছুন';

  @override
  String get locDistrict => 'জেলা';

  @override
  String get locDistrictHint => 'জেলা বেছে নিন';

  @override
  String get locUpazila => 'উপজেলা';

  @override
  String get locUpazilaHint => 'উপজেলার নাম লিখুন';

  @override
  String get locUnion => 'ইউনিয়ন';

  @override
  String get locUnionHint => 'ইউনিয়নের নাম লিখুন';

  @override
  String get locVillage => 'গ্রাম বা পাড়া';

  @override
  String get locVillageHint => 'গ্রাম বা পাড়ার নাম';

  @override
  String get locConfirm => 'লোকেশন নিশ্চিত করুন';

  @override
  String get locClear => 'মুছে ফেলুন';

  @override
  String get locSearchHint => 'খুঁজুন...';

  @override
  String get locNoResults => 'কিছু পাওয়া যায়নি';

  @override
  String get groundNameLabel => 'মাঠের নাম';

  @override
  String get groundNameHint => 'যেমন রংপুর স্টেডিয়াম';

  @override
  String get locKindVillage => 'গ্রাম';

  @override
  String get locKindCity => 'শহর';

  @override
  String get locCity => 'শহর বা শহরের নাম';

  @override
  String get locCityHint => 'সিটি কর্পোরেশন, পৌরসভা বা শহরের নাম';

  @override
  String get locThana => 'থানা';

  @override
  String get locThanaHint => 'থানার নাম';

  @override
  String get locWard => 'ওয়ার্ড নম্বর';

  @override
  String get locWardHint => 'যেমন ১২';

  @override
  String get locArea => 'এলাকা বা মহল্লা';

  @override
  String get locAreaHint => 'যেমন বনানী';

  @override
  String get locRoad => 'রোড নম্বর বা নাম';

  @override
  String get locRoadHint => 'যেমন ৫';

  @override
  String get locHouse => 'বাড়ি বা হোল্ডিং নম্বর';

  @override
  String get locHouseHint => 'যেমন ১২/এ';

  @override
  String get locDetails => 'আরও তথ্য (ঐচ্ছিক)';

  @override
  String get locDetailsHint => 'মসজিদ, স্কুল, বাজারের কাছে...';

  @override
  String get mapsLinkLabel => 'Google Maps লিংক (ঐচ্ছিক)';

  @override
  String get mapsLinkHint => 'Google Maps থেকে লিংক পেস্ট করুন';

  @override
  String get mapPick => 'ম্যাপে বাছুন';

  @override
  String get mapChange => 'বদলান';

  @override
  String get mapOpen => 'ম্যাপে খুলুন';

  @override
  String get mapRemove => 'পিন সরান';

  @override
  String get mapUseHere => 'এই জায়গা নিন';

  @override
  String get mapMoveHint => 'ম্যাপ সরিয়ে পিনটা মাঠের ওপর আনুন।';

  @override
  String get mapOutside => 'জায়গাটি বাংলাদেশের বাইরে। ম্যাপ সরান।';

  @override
  String get mapOpenFailed => 'ম্যাপ খোলা যায়নি।';

  @override
  String get tcStepBasic => 'মূল তথ্য';

  @override
  String get tcStepRules => 'নিয়ম';

  @override
  String get tcStepPrize => 'পুরস্কার ও ফি';

  @override
  String get tcStepPlace => 'স্থান';

  @override
  String get tcStepReview => 'যাচাই';

  @override
  String get tcNext => 'পরের ধাপ';

  @override
  String get tcBack => 'আগের ধাপ';

  @override
  String get tcSubmit => 'যাচাইয়ের জন্য পাঠান';

  @override
  String get tcSaveDraft => 'খসড়া হিসেবে রাখুন';

  @override
  String get tcSubmitted => 'যাচাইয়ের জন্য পাঠানো হয়েছে। আমার টুর্নামেন্টে দেখতে পাবেন।';

  @override
  String get tcDraftSaved => 'খসড়া হিসেবে রাখা হয়েছে।';

  @override
  String get tcSaveFailed => 'সংরক্ষণ করা যায়নি। আবার চেষ্টা করুন।';

  @override
  String get tcDiscardTitle => 'সংরক্ষণ না করে বের হবেন?';

  @override
  String get tcDiscardBody => 'যা লিখেছেন তা হারিয়ে যাবে।';

  @override
  String get tcDiscardStay => 'লেখা চালিয়ে যান';

  @override
  String get tcDiscardLeave => 'বের হয়ে যান';

  @override
  String get tcReviewNote => 'প্রকাশের আগে আপনার টুর্নামেন্ট যাচাই করা হবে।';

  @override
  String get tcReviewTitle => 'সব ঠিক আছে কিনা দেখুন';

  @override
  String get tcName => 'টুর্নামেন্টের নাম';

  @override
  String get tcNameHint => 'যেমন রংপুর ফুটবল চ্যাম্পিয়নশিপ ২০২৬';

  @override
  String get tcSport => 'খেলা';

  @override
  String get tcFootball => 'ফুটবল';

  @override
  String get tcCricket => 'ক্রিকেট';

  @override
  String get tcStartDate => 'শুরুর তারিখ';

  @override
  String get tcEndDate => 'শেষের তারিখ';

  @override
  String get tcDateHint => 'তারিখ বাছাই করুন';

  @override
  String get tcMaxTeams => 'দলের সংখ্যা';

  @override
  String get tcDescription => 'বিবরণ (ঐচ্ছিক)';

  @override
  String get tcDescriptionHint => 'দল ও দর্শকদের টুর্নামেন্ট সম্পর্কে জানান';

  @override
  String get tcPoster => 'টুর্নামেন্টের পোস্টার';

  @override
  String get tcPosterHint => 'ছবি যোগ করতে ট্যাপ করুন';

  @override
  String get tcPhotoRemove => 'ছবি সরান';

  @override
  String get tcPhotoTooBig => 'ছবিটি অনেক বড়। ছোট একটি ছবি বাছাই করুন।';

  @override
  String get tcFormat => 'টুর্নামেন্ট কীভাবে খেলা হবে';

  @override
  String get tcFormatKnockout => 'নকআউট';

  @override
  String get tcFormatLeague => 'লিগ';

  @override
  String get tcFormatGroup => 'গ্রুপ পর্ব';

  @override
  String get tcFormatGroupKnockout => 'গ্রুপ ও নকআউট';

  @override
  String get tcFormatDouble => 'ডাবল এলিমিনেশন';

  @override
  String get tcCricketFormat => 'ক্রিকেট ফরম্যাট';

  @override
  String get tcOvers => 'প্রতি ইনিংসে ওভার';

  @override
  String get tcOversUnit => 'ওভার';

  @override
  String get tcMatchTime => 'এক ম্যাচের সময়';

  @override
  String get tcAgeTitle => 'বয়সসীমা (ঐচ্ছিক)';

  @override
  String get tcAgeMin => 'সর্বনিম্ন বয়স';

  @override
  String get tcAgeMax => 'সর্বোচ্চ বয়স';

  @override
  String get tcAgeHint => 'সীমা না থাকলে ফাঁকা রাখুন';

  @override
  String get tcRules => 'নিয়ম';

  @override
  String get tcRulesHint => 'দলগুলোকে যে প্রধান নিয়মগুলো মানতে হবে তা লিখুন';

  @override
  String get tcDeadline => 'নিবন্ধনের শেষ তারিখ (ঐচ্ছিক)';

  @override
  String get tcClear => 'মুছুন';

  @override
  String get tcEntryTitle => 'নিবন্ধনের সময় দলকে কী দিতে হবে?';

  @override
  String get tcEntryCaptainTitle => 'শুধু অধিনায়ক';

  @override
  String get tcEntryCaptainBody => 'দলের নাম, অধিনায়কের নাম ও ফোন। সবচেয়ে সহজ উপায়।';

  @override
  String get tcEntrySquadTitle => 'অধিনায়ক ও খেলোয়াড়';

  @override
  String get tcEntrySquadBody => 'প্রতিটি খেলোয়াড়ের নামও দিতে হবে। বয়স যাচাই ও দল লক করতে কাজে লাগে।';

  @override
  String get tcPlayersMin => 'সর্বনিম্ন খেলোয়াড়';

  @override
  String get tcPlayersMax => 'সর্বোচ্চ খেলোয়াড়';

  @override
  String get tcFee => 'প্রতি দলের ফি (টাকা)';

  @override
  String get tcFeeHint => '০ মানে বিনামূল্যে';

  @override
  String get tcFeeNote => 'দল সরাসরি আয়োজককে ফি দেবে। অনলাইন পেমেন্ট পরে আসছে।';

  @override
  String get tcPrizesTitle => 'পুরস্কারের টাকা';

  @override
  String get tcPrizeChampion => 'চ্যাম্পিয়ন (টাকা)';

  @override
  String get tcPrizeRunnerUp => 'রানার্সআপ (টাকা)';

  @override
  String get tcPrizeThird => 'তৃতীয় স্থান (টাকা)';

  @override
  String get tcPrizeHint => 'না থাকলে ফাঁকা রাখুন';

  @override
  String get tcAwardsTitle => 'খেলোয়াড়দের পুরস্কার';

  @override
  String get tcPrizeNote => 'অন্যান্য পুরস্কার (ঐচ্ছিক)';

  @override
  String get tcPrizeNoteHint => 'যেমন ট্রফি, মেডেল, জার্সি';

  @override
  String get tcPrizePhoto => 'পুরস্কারের ছবি (ঐচ্ছিক)';

  @override
  String get tcPlaceTitle => 'কোথায় খেলা হবে?';

  @override
  String get tcGroundTitle => 'মাঠ';

  @override
  String get tcGroundPhoto => 'মাঠের ছবি (ঐচ্ছিক)';

  @override
  String get tcOrganizerTitle => 'আয়োজক';

  @override
  String get tcOrganizerName => 'আয়োজকের নাম';

  @override
  String get tcOrganization => 'ক্লাব বা প্রতিষ্ঠান (ঐচ্ছিক)';

  @override
  String get tcOrganizationHint => 'যেমন রংপুর স্পোর্টস ক্লাব';

  @override
  String get tcContactPhone => 'যোগাযোগের ফোন';

  @override
  String get tcContactNote => 'দলগুলো এই নম্বর দেখতে পাবে।';

  @override
  String get tnDates => 'তারিখ';

  @override
  String get tnPlace => 'স্থান';

  @override
  String get tnTeams => 'দল';

  @override
  String get tnFee => 'এন্ট্রি ফি';

  @override
  String get tnFree => 'বিনামূল্যে';

  @override
  String get tnPrizes => 'পুরস্কার';

  @override
  String get tnRegistration => 'দল নিবন্ধন';

  @override
  String get tnRegisterBy => 'নিবন্ধনের শেষ তারিখ';

  @override
  String get tnOrganizedBy => 'আয়োজক';

  @override
  String get tnContact => 'যোগাযোগ';

  @override
  String get tnAbout => 'বিবরণ';

  @override
  String get tnMatches => 'ম্যাচ';

  @override
  String get tnNotFoundTitle => 'টুর্নামেন্ট পাওয়া যায়নি';

  @override
  String get tnNotFoundBody => 'এটি ব্যক্তিগত হতে পারে, অথবা এই ফোনে সংরক্ষিত নেই।';

  @override
  String get tmEmptyTitle => 'এখনো কোনো টুর্নামেন্ট নেই';

  @override
  String get tmEmptyBody => 'আপনার তৈরি টুর্নামেন্ট এখানে দেখা যাবে।';

  @override
  String tcMinutes(int minutes) => '${formats.number(minutes)} মিনিট';

  @override
  String tnTeamsCount(int count) => '${formats.number(count)}টি দল';

  @override
  String tnSquadSize(int min, int max) =>
      '${formats.number(min)} থেকে ${formats.number(max)} জন খেলোয়াড়';

  @override
  String tnCricketLine(String label, int overs) =>
      '$label, ${formats.number(overs)} ওভার';

  @override
  String tnAgeRange(int? min, int? max) {
    if (min != null && max != null) {
      return 'বয়স ${formats.number(min)} থেকে ${formats.number(max)}';
    }
    if (min != null) {
      return 'বয়স ${formats.number(min)} বা তার বেশি';
    }
    if (max != null) {
      return '${formats.number(max)} বছর পর্যন্ত';
    }
    return 'সব বয়সের জন্য';
  }

  @override
  String tcFormatName(TournamentFormat format) {
    switch (format) {
      case TournamentFormat.knockout:
        return tcFormatKnockout;
      case TournamentFormat.league:
        return tcFormatLeague;
      case TournamentFormat.groupStage:
        return tcFormatGroup;
      case TournamentFormat.groupKnockout:
        return tcFormatGroupKnockout;
      case TournamentFormat.doubleElimination:
        return tcFormatDouble;
    }
  }

  @override
  String tcAward(TournamentAward award) {
    switch (award) {
      case TournamentAward.manOfTournament:
        return 'টুর্নামেন্ট সেরা';
      case TournamentAward.bestPlayer:
        return 'সেরা খেলোয়াড়';
      case TournamentAward.topScorer:
        return 'সেরা গোলদাতা';
      case TournamentAward.bestGoalkeeper:
        return 'সেরা গোলরক্ষক';
      case TournamentAward.topBatsman:
        return 'সেরা ব্যাটসম্যান';
      case TournamentAward.topBowler:
        return 'সেরা বোলার';
    }
  }

  @override
  String tnStatus(TournamentStatus status) {
    switch (status) {
      case TournamentStatus.draft:
        return 'খসড়া';
      case TournamentStatus.pendingApproval:
        return 'যাচাইয়ের অপেক্ষায়';
      case TournamentStatus.published:
        return 'প্রকাশিত';
      case TournamentStatus.registrationOpen:
        return 'নিবন্ধন চালু';
      case TournamentStatus.registrationClosed:
        return 'নিবন্ধন বন্ধ';
      case TournamentStatus.ongoing:
        return 'চলছে';
      case TournamentStatus.completed:
        return 'শেষ হয়েছে';
      case TournamentStatus.cancelled:
        return 'বাতিল';
    }
  }

  @override
  String authCodeSentTo(String phone) => '$phone নম্বরে ৬ সংখ্যার কোড পাঠানো হয়েছে।';

  @override
  String authResendIn(int seconds) => '$seconds সেকেন্ড পরে কোড আবার পাঠানো যাবে';

  @override
  String permission(Permission permission) {
    switch (permission) {
      case Permission.createTournament:
        return 'টুর্নামেন্ট তৈরি করা';
      case Permission.registerTeam:
        return 'দল নিবন্ধন করা';
      case Permission.createPost:
        return 'কমিউনিটিতে পোস্ট করা';
      case Permission.reportContent:
        return 'কনটেন্ট বা ব্যবহারকারীকে রিপোর্ট করা';
      case Permission.editOwnProfile:
        return 'নিজের প্রোফাইল সম্পাদনা';
      case Permission.editTournament:
        return 'টুর্নামেন্টের তথ্য সম্পাদনা';
      case Permission.manageRegistrations:
        return 'দল অনুমোদন বা বাতিল';
      case Permission.manageFixtures:
        return 'ফিক্সচার তৈরি ও পরিবর্তন';
      case Permission.enterScore:
        return 'লাইভ স্কোর ও ফলাফল লেখা';
      case Permission.manageSquad:
        return 'দলের খেলোয়াড় তালিকা সম্পাদনা';
      case Permission.sendAnnouncement:
        return 'ঘোষণা পাঠানো';
      case Permission.viewFinance:
        return 'টুর্নামেন্টের হিসাব দেখা';
      case Permission.manageFinance:
        return 'টুর্নামেন্টের হিসাব সম্পাদনা';
      case Permission.resolveProtest:
        return 'প্রতিবাদের সিদ্ধান্ত দেওয়া';
      case Permission.disqualifyTeam:
        return 'দল বাতিল করা';
      case Permission.assignScorer:
        return 'স্কোরার নিয়োগ';
      case Permission.approveTournament:
        return 'টুর্নামেন্ট অনুমোদন';
      case Permission.verifyOrganizer:
        return 'আয়োজক যাচাই';
      case Permission.moderateContent:
        return 'কনটেন্ট মডারেশন';
      case Permission.viewAnalytics:
        return 'পরিসংখ্যান দেখা';
      case Permission.suspendAccount:
        return 'অ্যাকাউন্ট স্থগিত করা';
      case Permission.viewAuditLogs:
        return 'অডিট লগ দেখা';
      case Permission.manageAdmins:
        return 'অ্যাডমিন ব্যবস্থাপনা';
      case Permission.managePayments:
        return 'পেমেন্ট ব্যবস্থাপনা';
    }
  }

  @override
  String accountRole(AccountRole role) {
    switch (role) {
      case AccountRole.member:
        return 'সদস্য';
      case AccountRole.moderator:
        return 'মডারেটর';
      case AccountRole.superAdmin:
        return 'সুপার অ্যাডমিন';
    }
  }

  @override
  String audience(Audience audience) {
    switch (audience) {
      case Audience.everyone:
        return 'সবাই';
      case Audience.teammates:
        return 'শুধু আমার দলের সদস্যরা';
      case Audience.nobody:
        return 'শুধু আমি';
    }
  }

  @override
  String validation(ValidationIssue issue) {
    switch (issue) {
      case ValidationIssue.phoneRequired:
        return 'মোবাইল নম্বর দিন।';
      case ValidationIssue.phoneInvalid:
        return 'সঠিক বাংলাদেশি মোবাইল নম্বর দিন, যেমন ০১৭১২৩৪৫৬৭৮।';
      case ValidationIssue.nameTooShort:
        return 'নামটি খুব ছোট।';
      case ValidationIssue.nameTooLong:
        return 'নামটি খুব বড় (সর্বোচ্চ ৬০ অক্ষর)।';
      case ValidationIssue.nameInvalidChars:
        return 'নামে শুধু অক্ষর, ফাঁকা জায়গা, ডট, ড্যাশ ও অ্যাপোস্ট্রফি থাকতে পারবে।';
      case ValidationIssue.titleTooShort:
        return 'শিরোনাম খুব ছোট।';
      case ValidationIssue.titleTooLong:
        return 'শিরোনাম খুব বড় (সর্বোচ্চ ৮০ অক্ষর)।';
      case ValidationIssue.titleNeedsLetters:
        return 'শিরোনামে অক্ষর বা সংখ্যা থাকতে হবে।';
      case ValidationIssue.amountRequired:
        return 'টাকার পরিমাণ লিখুন।';
      case ValidationIssue.amountInvalid:
        return 'টাকায় একটি পূর্ণ সংখ্যা লিখুন (০ থেকে ১,০০,০০,০০০)।';
      case ValidationIssue.mapsLinkInvalid:
        return 'Google Maps-এর লিংক দিন (https://maps.app.goo.gl/... বা https://www.google.com/maps/...)।';
      case ValidationIssue.dateRequired:
        return 'একটি তারিখ বাছাই করুন।';
      case ValidationIssue.startInPast:
        return 'শুরুর তারিখ অতীতে হতে পারবে না।';
      case ValidationIssue.endBeforeStart:
        return 'শেষের তারিখ শুরুর তারিখের আগে হতে পারবে না।';
      case ValidationIssue.deadlineInvalid:
        return 'শেষ তারিখ আজ বা তার পরে হতে হবে এবং শুরুর তারিখের পরে নয়।';
      case ValidationIssue.rulesTooShort:
        return 'নিয়ম কয়েকটি শব্দে লিখুন (অন্তত ১০ অক্ষর)।';
      case ValidationIssue.rulesTooLong:
        return 'নিয়ম অনেক লম্বা (সর্বোচ্চ ১০০০ অক্ষর)।';
      case ValidationIssue.ageInvalid:
        return '৩ থেকে ৮০ এর মধ্যে বয়স দিন।';
      case ValidationIssue.ageRangeInvalid:
        return 'সর্বনিম্ন বয়স সর্বোচ্চ বয়সের বেশি হতে পারবে না।';
      case ValidationIssue.locationRequired:
        return 'অন্তত বিভাগ বাছাই করুন।';
      case ValidationIssue.squadRangeInvalid:
        return 'সর্বনিম্ন খেলোয়াড় অন্তত ১ হবে এবং সর্বোচ্চের বেশি নয় (সর্বোচ্চ ৩০)।';
      case ValidationIssue.organizationTooLong:
        return 'নামটি অনেক লম্বা (সর্বোচ্চ ৮০ অক্ষর)।';
    }
  }

  @override
  String get tsDraft => 'খসড়া';
  @override
  String get tsPendingApproval => 'অনুমোদনের অপেক্ষায়';
  @override
  String get tsPublished => 'প্রকাশিত';
  @override
  String get tsRegistrationOpen => 'নিবন্ধন চলছে';
  @override
  String get tsRegistrationClosed => 'নিবন্ধন বন্ধ';
  @override
  String get tsOngoing => 'চলমান';
  @override
  String get tsCompleted => 'সমাপ্ত';
  @override
  String get tsCancelled => 'বাতিল';
  @override
  String get tsRegistrationStep => 'নিবন্ধন';
  @override
  String get tsActionSubmit => 'অনুমোদনের জন্য পাঠান';
  @override
  String get tsActionWithdraw => 'অনুরোধ ফিরিয়ে নিন';
  @override
  String get tsActionApprove => 'অনুমোদন করে প্রকাশ করুন';
  @override
  String get tsActionReject => 'খসড়ায় ফেরত পাঠান';
  @override
  String get tsActionOpenRegistration => 'নিবন্ধন শুরু করুন';
  @override
  String get tsActionCloseRegistration => 'নিবন্ধন বন্ধ করুন';
  @override
  String get tsActionReopenRegistration => 'নিবন্ধন আবার খুলুন';
  @override
  String get tsActionStart => 'টুর্নামেন্ট শুরু করুন';
  @override
  String get tsActionComplete => 'টুর্নামেন্ট শেষ করুন';
  @override
  String get tsActionCancel => 'টুর্নামেন্ট বাতিল করুন';
  @override
  String get tsHintSubmit => 'প্রকাশের আগে একজন অ্যাডমিন দেখবেন।';
  @override
  String get tsHintWithdraw => 'এটি খসড়ায় ফিরবে, আপনি সম্পাদনা করতে পারবেন।';
  @override
  String get tsHintApprove => 'সবাই এটি দেখতে পাবে।';
  @override
  String get tsHintReject => 'আয়োজক ঠিক করার জন্য ফেরত পাবেন।';
  @override
  String get tsHintOpenRegistration => 'দলগুলো নিবন্ধন করতে পারবে।';
  @override
  String get tsHintCloseRegistration => 'আর নতুন দল নিবন্ধন করতে পারবে না।';
  @override
  String get tsHintReopenRegistration => 'দলগুলো আবার নিবন্ধন করতে পারবে।';
  @override
  String get tsHintStart =>
      'ফিক্সচার ও লাইভ স্কোর শুরু হবে। নিবন্ধন আর খোলা যাবে না।';
  @override
  String get tsHintComplete => 'টুর্নামেন্ট শেষ হবে ও ফলাফল জমা থাকবে।';
  @override
  String get tsHintCancel => 'এটি আর ফেরানো যাবে না।';
  @override
  String get tsConfirmBody => 'আপনি কি নিশ্চিত?';
  @override
  String get tsConfirmYes => 'হ্যাঁ, এগিয়ে যান';
  @override
  String get tsReasonLabel => 'কারণ';
  @override
  String get tsReasonHint => 'কমপক্ষে ১০ অক্ষর লিখুন';
  @override
  String get tsReasonTooShort => 'কমপক্ষে ১০ অক্ষর লিখুন।';
  @override
  String get tsManageTitle => 'অবস্থা পরিচালনা';
  @override
  String get tsHistoryTitle => 'অবস্থার ইতিহাস';
  @override
  String get tsHistoryEmpty => 'এখনও কোনো পরিবর্তন নেই।';
  @override
  String get tsChangeSaved => 'অবস্থা বদলানো হয়েছে।';
  @override
  String get tsChangeQueued => 'সংরক্ষিত। ইন্টারনেট এলে সার্ভারে যাবে।';
  @override
  String get tsChangeRefused => 'সার্ভার এই পরিবর্তন গ্রহণ করেনি।';
  @override
  String get tsDenied => 'এই কাজ করার অনুমতি আপনার নেই।';
  @override
  String get tsIllegal => 'এখন এই পরিবর্তন সম্ভব নয়।';
  @override
  String get tsNoActions => 'এখন কোনো কাজ নেই।';
  @override
  String get tsCancelledBanner => 'এই টুর্নামেন্ট বাতিল করা হয়েছে।';
  @override
  String tsByWho(String name) => 'করেছেন $name';
  @override
  String tsFromTo(String from, String to) => '$from থেকে $to';

  @override
  String get srTitle =>
      'অনুসন্ধান';
  @override
  String get srPlaceholder =>
      'টুর্নামেন্ট, দল, গ্রাম বা মাঠ খুঁজুন';
  @override
  String get srPlaceholderHint =>
      'আপনার এলাকার টুর্নামেন্ট খুঁজুন';
  @override
  String get srTournaments =>
      'টুর্নামেন্ট';
  @override
  String get srTeams =>
      'দল';
  @override
  String get srFilters =>
      'ফিল্টার';
  @override
  String get srApply =>
      'প্রয়োগ করুন';
  @override
  String get srClearAll =>
      'সব মুছুন';
  @override
  String get srClearSearch =>
      'অনুসন্ধান মুছুন';
  @override
  String get srSport =>
      'খেলা';
  @override
  String get srFootball =>
      'ফুটবল';
  @override
  String get srCricket =>
      'ক্রিকেট';
  @override
  String get srStatus =>
      'অবস্থা';
  @override
  String get srUpcoming =>
      'আসন্ন';
  @override
  String get srOngoing =>
      'চলমান';
  @override
  String get srCompleted =>
      'সম্পন্ন';
  @override
  String get srEntryFee =>
      'প্রবেশ ফি';
  @override
  String get srAll =>
      'সব';
  @override
  String get srFree =>
      'বিনামূল্যে';
  @override
  String get srPaid =>
      'ফি প্রদানযোগ্য';
  @override
  String get srFormat =>
      'টুর্নামেন্টের ধরন';
  @override
  String get srFormatKnockout =>
      'নকআউট';
  @override
  String get srFormatLeague =>
      'লিগ';
  @override
  String get srFormatGroup =>
      'গ্রুপ পর্ব';
  @override
  String get srFormatGroupKnockout =>
      'গ্রুপ + নকআউট';
  @override
  String get srFormatDouble =>
      'ডাবল এলিমিনেশন';
  @override
  String get srFormatOther =>
      'অন্যান্য';
  @override
  String get srPrize =>
      'পুরস্কার';
  @override
  String get srPrizeAny =>
      'যেকোনো';
  @override
  String get srPrizeAvailable =>
      'পুরস্কার আছে';
  @override
  String get srPrizeNone =>
      'পুরস্কার উল্লেখ নেই';
  @override
  String get srMinPrize =>
      'সর্বনিম্ন পরিমাণ';
  @override
  String get srMaxPrize =>
      'সর্বোচ্চ পরিমাণ';
  @override
  String get srPrizeRangeInvalid =>
      'সর্বনিম্ন পরিমাণ সর্বোচ্চের বেশি হতে পারে না।';
  @override
  String get srPrizeConflict =>
      '"পুরস্কার উল্লেখ নেই" বেছে পরিমাণ দেওয়া যাবে না।';
  @override
  String get srDate =>
      'তারিখ';
  @override
  String get srStartDate =>
      'শুরুর তারিখ';
  @override
  String get srEndDate =>
      'শেষ তারিখ';
  @override
  String get srPickDate =>
      'তারিখ বাছুন';
  @override
  String get srDateRangeInvalid =>
      'শেষ তারিখ শুরুর তারিখের আগে হতে পারে না।';
  @override
  String get srLocation =>
      'এলাকা';
  @override
  String get srDivision =>
      'বিভাগ';
  @override
  String get srDistrict =>
      'জেলা';
  @override
  String get srUpazila =>
      'উপজেলা';
  @override
  String get srUnion =>
      'ইউনিয়ন';
  @override
  String get srVillage =>
      'গ্রাম';
  @override
  String get srSelect =>
      'বাছুন';
  @override
  String get srSelectParentFirst =>
      'আগে উপরের এলাকা বাছুন';
  @override
  String get srFilterOptions =>
      'তালিকায় খুঁজুন';
  @override
  String get srNoOptions =>
      'কিছু পাওয়া যায়নি';
  @override
  String get srNoResults =>
      'কোনো ফলাফল পাওয়া যায়নি। অন্য নাম বা এলাকা দিয়ে চেষ্টা করুন।';
  @override
  String get srErrorServer =>
      'কিছু ভুল হয়েছে। আবার চেষ্টা করুন।';
  @override
  String get srErrorNetwork =>
      'সার্ভারে পৌঁছানো যায়নি।';
  @override
  String get srRetry =>
      'আবার চেষ্টা করুন';
  @override
  String get srOfflineBanner =>
      'আপনি অফলাইনে আছেন। শুধু এই ফোনে সংরক্ষিত ফলাফল দেখানো হচ্ছে।';
  @override
  String get srLoadMoreFailed =>
      'আরও লোড করা যায়নি।';
  @override
  String srFiltersWithCount(String n) =>
      'ফিল্টার ($n)';
  @override
  String srFeeAmount(String a) =>
      'ফি ৳$a';
  @override
  String srPrizeAmount(String a) =>
      'পুরস্কার ৳$a';
  @override
  String srPrizeFrom(String a) =>
      'সর্বনিম্ন ৳$a';
  @override
  String srPrizeUpTo(String a) =>
      'সর্বোচ্চ ৳$a';
  @override
  String srDateFrom(String d) =>
      '$d থেকে';
  @override
  String srDateUntil(String d) =>
      '$d পর্যন্ত';
  @override
  String srRemoveFilter(String label) =>
      'ফিল্টার সরান $label';

  @override
  String get trWizardTitle =>
      'আপনার দল নিবন্ধন করুন';
  @override
  String get trStepTournament =>
      'টুর্নামেন্ট';
  @override
  String get trStepTeam =>
      'দল';
  @override
  String get trStepPlayers =>
      'খেলোয়াড়';
  @override
  String get trStepReview =>
      'যাচাই';
  @override
  String get trStepSubmit =>
      'জমা';
  @override
  String get trBack =>
      'পেছনে';
  @override
  String get trNext =>
      'পরের ধাপ';
  @override
  String get trAcceptRules =>
      'আমি টুর্নামেন্টের তথ্য পড়েছি এবং মেনে চলতে রাজি।';
  @override
  String get trTournamentUnavailable =>
      'টুর্নামেন্টের তথ্য পাওয়া যাচ্ছে না। ইন্টারনেট সংযোগ দিয়ে আবার চেষ্টা করুন।';
  @override
  String get trClosed =>
      'নিবন্ধন বন্ধ আছে।';
  @override
  String get trFullWaitlist =>
      'সব জায়গা পূর্ণ। আপনি অপেক্ষা তালিকায় যাবেন।';
  @override
  String get trChooseTeam =>
      'একটি দল বেছে নিন';
  @override
  String get trNewTeam =>
      'নতুন দল';
  @override
  String get trTeamName =>
      'দলের নাম';
  @override
  String get trTeamNameHint =>
      'যেমন রংপুর টাইগার্স';
  @override
  String get trTeamNameInvalid =>
      'দলের নাম ৩ থেকে ৪০ অক্ষরের হতে হবে এবং তাতে অক্ষর থাকতে হবে।';
  @override
  String get trTeamLogo =>
      'দলের লোগো';
  @override
  String get trLogoAdd =>
      'লোগো দিন';
  @override
  String get trLogoChange =>
      'লোগো বদলান';
  @override
  String get trLogoRequired =>
      'দলের লোগো দিন।';
  @override
  String get trPhotoTooBig =>
      'ছবিটি বেশি বড়। ছোট একটি ছবি বেছে নিন।';
  @override
  String get trTeamAbout =>
      'দল সম্পর্কে (ঐচ্ছিক)';
  @override
  String get trTeamAboutHint =>
      'আপনার দল সম্পর্কে কয়েকটি কথা';
  @override
  String get trTeamArea =>
      'দলের এলাকা';
  @override
  String get trContactPhone =>
      'যোগাযোগের নম্বর';
  @override
  String get trContactNote =>
      'শুধু আয়োজক এই নম্বর দেখবেন।';
  @override
  String get trSaveTeam =>
      'দল সংরক্ষণ করুন';
  @override
  String get trTeamSaved =>
      'দল সংরক্ষিত হয়েছে।';
  @override
  String get trCreateTeam =>
      'দল তৈরি করুন';
  @override
  String get trNoTeams =>
      'আপনার এখনও কোনো দল নেই।';
  @override
  String get trTeamLimitReached =>
      'আপনি সর্বোচ্চ ৫টি দল রাখতে পারবেন।';
  @override
  String get trDeleteTeam =>
      'দল মুছুন';
  @override
  String get trDeleteTeamBody =>
      'এতে আপনার তালিকা থেকে দলটি মুছে যাবে।';
  @override
  String get trAddPlayer =>
      'খেলোয়াড় যোগ করুন';
  @override
  String get trEditPlayer =>
      'খেলোয়াড় সম্পাদনা';
  @override
  String get trRemovePlayer =>
      'খেলোয়াড় সরান';
  @override
  String get trPlayerName =>
      'খেলোয়াড়ের নাম';
  @override
  String get trJersey =>
      'জার্সি নম্বর';
  @override
  String get trPosition =>
      'পজিশন';
  @override
  String get trMakeCaptain =>
      'অধিনায়ক করুন';
  @override
  String get trCaptainChip =>
      'অধিনায়ক';
  @override
  String get trNeedCaptain =>
      'একজন অধিনায়ক বেছে নিন।';
  @override
  String get trJerseyTaken =>
      'এই জার্সি নম্বর আগেই নেওয়া হয়েছে।';
  @override
  String get trJerseyInvalid =>
      '০ থেকে ৯৯-এর মধ্যে একটি সংখ্যা দিন।';
  @override
  String get trShowPhotos =>
      'সবাইকে খেলোয়াড়ের ছবি দেখান';
  @override
  String get trShowPhotosHint =>
      'বন্ধ থাকলে শুধু আপনি ও আয়োজক দেখবেন।';
  @override
  String get trPosGk =>
      'গোলরক্ষক';
  @override
  String get trPosDf =>
      'ডিফেন্ডার';
  @override
  String get trPosMf =>
      'মিডফিল্ডার';
  @override
  String get trPosFw =>
      'ফরোয়ার্ড';
  @override
  String get trPosBat =>
      'ব্যাটার';
  @override
  String get trPosBowl =>
      'বোলার';
  @override
  String get trPosAll =>
      'অলরাউন্ডার';
  @override
  String get trPosWk =>
      'উইকেটরক্ষক';
  @override
  String get trPlayersChangeNote =>
      'টুর্নামেন্ট শুরুর আগে পর্যন্ত খেলোয়াড় বদলাতে পারবেন।';
  @override
  String get trPlayersSaved =>
      'খেলোয়াড় তালিকা সংরক্ষিত হয়েছে।';
  @override
  String get trReviewTitle =>
      'আপনার তথ্য দেখে নিন';
  @override
  String get trFeeTitle =>
      'নিবন্ধন ফি';
  @override
  String get trFeeFree =>
      'বিনামূল্যে';
  @override
  String get trFeeNote =>
      'ফি সরাসরি আয়োজককে দিন। অনলাইনে পেমেন্ট এখনও চালু হয়নি।';
  @override
  String get trSubmit =>
      'নিবন্ধন জমা দিন';
  @override
  String get trSubmitNote =>
      'আয়োজক আপনার দল যাচাই করবেন।';
  @override
  String get trSubmitted =>
      'নিবন্ধন পাঠানো হয়েছে। আয়োজকের উত্তরের অপেক্ষা।';
  @override
  String get trSubmittedOffline =>
      'সংরক্ষিত। ইন্টারনেট এলে পাঠানো হবে।';
  @override
  String get trOpenMyRegistrations =>
      'আমার নিবন্ধন';
  @override
  String get trDraftSaved =>
      'খসড়া এই ফোনে সংরক্ষিত।';
  @override
  String get trLeaveTitle =>
      'নিবন্ধন ছেড়ে যাবেন?';
  @override
  String get trLeaveBody =>
      'আপনার খসড়া এই ফোনে থাকবে।';
  @override
  String get trLeave =>
      'ছেড়ে যান';
  @override
  String get trStay =>
      'থাকুন';
  @override
  String get trAlreadyRegistered =>
      'এই দল আগেই নিবন্ধিত।';
  @override
  String get trNameTaken =>
      'এই নামে একটি দল এই টুর্নামেন্টে আছে।';
  @override
  String get trTooManyRegistrations =>
      'আপনার অনেকগুলো নিবন্ধন চলমান আছে।';
  @override
  String get trStatusPending =>
      'যাচাইয়ের অপেক্ষায়';
  @override
  String get trStatusApproved =>
      'অনুমোদিত';
  @override
  String get trStatusRejected =>
      'প্রত্যাখ্যাত';
  @override
  String get trStatusWaitlisted =>
      'অপেক্ষা তালিকায়';
  @override
  String get trStatusWithdrawn =>
      'প্রত্যাহার করা';
  @override
  String get trStatusSending =>
      'পাঠানো হচ্ছে...';
  @override
  String get trStatusNotAccepted =>
      'গ্রহণ করা হয়নি';
  @override
  String get trRejectionReason =>
      'আয়োজকের কারণ';
  @override
  String get trNoRegistrations =>
      'এখনও কোনো নিবন্ধন নেই।';
  @override
  String get trWithdraw =>
      'দল প্রত্যাহার করুন';
  @override
  String get trWithdrawBody =>
      'আপনার জায়গা ছেড়ে দেওয়া হবে।';
  @override
  String get trTabPending =>
      'অপেক্ষায়';
  @override
  String get trTabApproved =>
      'অনুমোদিত';
  @override
  String get trTabWaiting =>
      'অপেক্ষা তালিকা';
  @override
  String get trTabRejected =>
      'প্রত্যাখ্যাত';
  @override
  String get trApprove =>
      'অনুমোদন';
  @override
  String get trReject =>
      'প্রত্যাখ্যান';
  @override
  String get trMoveToWaiting =>
      'অপেক্ষা তালিকায় রাখুন';
  @override
  String get trViewTeam =>
      'দেখুন';
  @override
  String get trRejectTitle =>
      'এই দল প্রত্যাখ্যান করবেন?';
  @override
  String get trRejectReasonHint =>
      'কারণ জানান (কমপক্ষে ১০ অক্ষর)';
  @override
  String get trReasonTooShort =>
      'কমপক্ষে ১০ অক্ষর লিখুন।';
  @override
  String get trNoSlot =>
      'সব জায়গা পূর্ণ। দলটিকে অপেক্ষা তালিকায় রাখুন বা আগে জায়গা খালি করুন।';
  @override
  String get trSlotFreeHint =>
      'একটি জায়গা খালি আছে। আপনি অপেক্ষা তালিকার দলকে অনুমোদন দিতে পারেন।';
  @override
  String get trDecisionSaved =>
      'সিদ্ধান্ত সংরক্ষিত হয়েছে।';
  @override
  String get trDecisionRefused =>
      'সার্ভার এই সিদ্ধান্ত গ্রহণ করেনি।';
  @override
  String get trNoApplications =>
      'এখানে এখনও কোনো দল নেই।';
  @override
  String get trSearchTeams =>
      'দল খুঁজুন...';
  @override
  String get trApplicationHistory =>
      'ইতিহাস';
  @override
  String get trDenied =>
      'এই কাজ করার অনুমতি আপনার নেই।';
  @override
  String get trRegisteredTeams =>
      'নিবন্ধিত দল';
  @override
  String get trAbout =>
      'পরিচিতি';
  @override
  String get trSquad =>
      'খেলোয়াড় তালিকা';
  @override
  String get trTeamNotFound =>
      'দলটি পাওয়া যায়নি।';
  @override
  String get trNotYourTeam =>
      'শুধু দলের মালিক এটি বদলাতে পারবেন।';
  @override
  String get trAboutTooLong =>
      'লেখাটি বেশি বড় (সর্বোচ্চ ২০০ অক্ষর)।';
  @override
  String get trErrorGeneric =>
      'কিছু ভুল হয়েছে। আবার চেষ্টা করুন।';
  @override
  String get trSignInFirst =>
      'আগে সাইন ইন করুন।';
  @override
  String get trRateLimited =>
      'অনেকবার চেষ্টা হয়েছে। কিছুক্ষণ অপেক্ষা করুন।';
  @override
  String get trTeamInUse =>
      'এই দলের একটি নিবন্ধন চলমান আছে।';
  @override
  String get trEditLocked =>
      'এখন খেলোয়াড় বদলানো যাবে না।';
  @override
  String get trRegistrationNotFound =>
      'নিবন্ধন পাওয়া যায়নি।';
  @override
  String get trCancel =>
      'বাতিল';
  @override
  String get trSport =>
      'খেলা';
  @override
  String get trFootball =>
      'ফুটবল';
  @override
  String get trCricket =>
      'ক্রিকেট';
  @override
  String get trMyTeamsTitle =>
      'আমার দল';
  @override
  String get trEditTeam =>
      'দল সম্পাদনা';
  @override
  String get trApplicationsTitle =>
      'দলের আবেদন';
  @override
  String get trPlayerPhoto =>
      'খেলোয়াড়ের ছবি (ঐচ্ছিক)';
  @override
  String get trRemovePhoto =>
      'ছবি সরান';
  @override
  String get trSavePlayer =>
      'খেলোয়াড় সংরক্ষণ করুন';
  @override
  String get trPhotoLimit =>
      'সর্বোচ্চ ১৫টি খেলোয়াড়ের ছবি দেওয়া যাবে।';
  @override
  String get trTournamentDates =>
      'তারিখ';
  @override
  String get trTournamentLocation =>
      'স্থান';
  @override
  String get trDeadline =>
      'শেষ তারিখ';
  @override
  String get trTeamLimit =>
      'দলের সীমা';
  @override
  String get trEventSubmitted =>
      'নিবন্ধন পাঠানো হয়েছে';
  @override
  String get trEventPlayersChanged =>
      'খেলোয়াড় তালিকা বদলেছে';
  @override
  String get trEventTeamChanged =>
      'দলের তথ্য বদলেছে';
  @override
  String trPlayersCount(int n, int min, int max) =>
      'খেলোয়াড়: $n (দরকার $min থেকে $max)';
  @override
  String trPlayersTooFew(int min) =>
      'কমপক্ষে $min জন খেলোয়াড় যোগ করুন।';
  @override
  String trPlayersTooMany(int max) =>
      'সর্বোচ্চ $max জন খেলোয়াড় যোগ করা যাবে।';
  @override
  String trSlots(int approved, int limit) =>
      '$approved / $limit টি দল';
  @override
  String trCaptainLabel(String name) =>
      'অধিনায়ক: $name';
  @override
  String trPlayersLabel(int n) =>
      '$n জন খেলোয়াড়';
  @override
  String trFeeTaka(int n) =>
      'ফি: ৳$n';
  @override
  String trPlacesLeft(int n) =>
      '$n টি জায়গা বাকি';
  @override
  String trPlayersRange(int min, int max) =>
      '$min থেকে $max জন খেলোয়াড়';
  @override
  String get trNoPending =>
      'কোনো দল যাচাইয়ের অপেক্ষায় নেই।';
  @override
  String get trNoApproved =>
      'এখনও কোনো দল অনুমোদিত হয়নি।';
  @override
  String get trNoWaiting =>
      'অপেক্ষা তালিকা খালি।';
  @override
  String get trNoRejected =>
      'কোনো দল প্রত্যাখ্যাত হয়নি।';

  @override
  String get ptTitle =>
      'পয়েন্ট টেবিল';
  @override
  String get ptColPos =>
      '#';
  @override
  String get ptColTeam =>
      'দল';
  @override
  String get ptColMp =>
      'ম্যাচ';
  @override
  String get ptColW =>
      'জয়';
  @override
  String get ptColD =>
      'ড্র';
  @override
  String get ptColL =>
      'হার';
  @override
  String get ptColGf =>
      'গোল দিয়েছে';
  @override
  String get ptColGa =>
      'গোল খেয়েছে';
  @override
  String get ptColGd =>
      'ব্যবধান';
  @override
  String get ptColPts =>
      'পয়েন্ট';
  @override
  String get ptColWin =>
      'জয় %';
  @override
  String get ptRulesNote =>
      'জয়ে ৩ পয়েন্ট, ড্রয়ে ১, হারে ০। পয়েন্ট, তারপর গোল ব্যবধান (GD), তারপর দেওয়া গোল (GF) দিয়ে ক্রম ঠিক হয়।';
  @override
  String get ptTiedNote =>
      'ক্রমের পরে "=" মানে পয়েন্ট, গোল ব্যবধান ও দেওয়া গোল সমান।';
  @override
  String get ptNoTeamsTitle =>
      'এখনো কোনো অনুমোদিত দল নেই';
  @override
  String get ptNoTeamsBody =>
      'আয়োজক দল অনুমোদন করলে এখানে দেখা যাবে।';
  @override
  String get ptNoTeamsInGroup =>
      'এই গ্রুপে কোনো দল নেই।';
  @override
  String get ptNoGroup =>
      'গ্রুপ ছাড়া দল';
  @override
  String get ptNotFound =>
      'এই টুর্নামেন্ট পাওয়া যায়নি।';
  @override
  String get ptNotFootball =>
      'ক্রিকেট টুর্নামেন্টে আলাদা টেবিল (নেট রান রেট সহ) থাকে।';
  @override
  String get ptFormatNoTable =>
      'এই ধরনের টুর্নামেন্টে পয়েন্ট টেবিল থাকে না। ব্র্যাকেটের জন্য ফিক্সচার দেখুন।';
  @override
  String get ptLoadError =>
      'টেবিল লোড করা যায়নি। আবার চেষ্টা করতে নিচে টানুন।';
  @override
  String get ptFromCache =>
      'সংরক্ষিত তথ্য দেখানো হচ্ছে। ইন্টারনেট এলে নতুন হবে।';
  @override
  String ptMatchesCounted(int count) =>
      '${AppFormats(language).number(count)}টি ম্যাচ গণনা হয়েছে।';
  @override
  String ptSkippedNote(int count) =>
      '${AppFormats(language).number(count)}টি শেষ হওয়া ম্যাচ গণনা হয়নি (স্কোর বা দল নেই)।';
  @override
  String ptRowSemantics(int position, String team, int points) =>
      '${AppFormats(language).number(position)} নম্বর, $team, ${AppFormats(language).number(points)} পয়েন্ট';

  @override
  String get svNotConnected =>
      'এই সেবা এখনো সংযুক্ত নয়। সার্ভার চালু হলে কাজ করবে।';
  @override
  String get svNotConnectedTitle =>
      'সংযুক্ত নয়';
  @override
  String get kbTitle =>
      'ব্র্যাকেট';
  @override
  String get kbManageTitle =>
      'ব্র্যাকেট পরিচালনা';
}
