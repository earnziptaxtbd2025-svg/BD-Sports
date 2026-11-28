import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../auth/account_role.dart';
import '../auth/permission.dart';
import '../navigation/screen_spec.dart';
import '../privacy/privacy_settings.dart';
import '../security/validation_issue.dart';
import '../tournament/tournament_enums.dart';
import 'app_formats.dart';
import 'app_language.dart';
import 'strings_bn.dart';
import 'strings_en.dart';

/// Every piece of text the app shows, in one typed list.
///
/// Both languages must write every item: a missing translation is a compile error,
/// not a blank screen. Screens read text with `context.s`, never as raw quotes.
/// Developer tools (role tester, sync tester, ...) are not translated.
abstract class AppStrings {
  const AppStrings();

  static const LocalizationsDelegate<AppStrings> delegate =
      _AppStringsDelegate();

  /// Text for the current language. Falls back to English where the app's
  /// localization is not set up (for example in small widget tests).
  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings) ??
      const EnglishStrings();

  AppLanguage get language;

  AppFormats get formats => AppFormats(language);

  // ---- Bottom navigation ----
  String get tabHome;
  String get tabExplore;
  String get tabCreate;
  String get tabMySports;
  String get tabProfile;

  // ---- Common ----
  String get goHome;
  String get tryAgain;
  String get signIn;
  String get continueWithoutSigningIn;
  String get notSignedIn;
  String get signInComingSoon;
  String get linkInvalid;
  String get linkTitle;
  String get pageNotFoundTitle;
  String get pageNotFoundMessage;
  String get noAccessTitle;
  String get noAccessMessage;
  String get noAccessHint;

  // ---- Home and tabs ----
  String get welcome;
  String get homeIntro;
  String get quickLinks;
  String get exploreIntro;
  String get createIntro;
  String get mySportsIntro;

  // ---- Planned screens ----
  String stepLabel(String step);
  String builtInStep(String step);
  String accessLine(String access);
  String get idLabel;
  String get accessAnyone;
  String get accessSignedIn;

  // ---- Loading, empty, error and offline ----
  String get errorTitle;
  String get offlineTitle;
  String get offlineMessage;

  // ---- Offline bar ----
  String offlineWithPending(int count);
  String get offlineNoPending;
  String get syncing;
  String changesFailed(int count);
  String changesWaiting(int count);

  // ---- Privacy settings ----
  String get privacyTitle;
  String get privacyWhoCanSee;
  String get privacyPhone;
  String get privacyAge;
  String get privacyPhoto;
  String get privacyContact;
  String get privacyWhoCanMessage;
  String get privacyFindByPhone;
  String get privacyPlayers;
  String get privacyTalentSearch;
  String get privacyTalentSearchHint;
  String get privacyShowStats;
  String get privacyFooter;

  // ---- Language screen ----
  String get languageTitle;
  String get languageIntro;

  // ---- Appearance screen ----
  String get appearanceTitle;
  String get appearanceIntro;
  String get appearanceDark;
  String get appearanceLight;
  String get appearanceSystem;

  // ---- Home and tab screens ----
  String get homeBannerTitle;
  String get homeBannerBody;
  String get actionCreateTournament;
  String get quickDiscoverTitle;
  String get quickDiscoverBody;
  String get quickCreateBody;
  String get quickJoinTitle;
  String get quickJoinBody;
  String get trendingTitle;
  String get liveMatchesTitle;
  String get seeAll;
  String get searchHint;
  String get trendingEmpty;
  String get liveEmpty;

  // ---- Sign in and profile (Step 1.1) ----
  String get authWelcomeBack;
  String get authSignInSubtitle;
  String get authPhoneLabel;
  String get authPhoneHint;
  String get authSendCode;
  String get authTermsNote;
  String get authVerifyHeading;
  String get authVerify;
  String get authResend;
  String get authChangeNumber;
  String get authCodeResent;
  String get authCodeWrong;
  String get authTooMany;
  String get authOffline;
  String get authSomethingWrong;
  String get authPreviewHint;
  String get profileSetupHeading;
  String get profileSetupIntro;
  String get profileName;
  String get profileNameHint;
  String get profileDivision;
  String get profileDivisionHint;
  String get profileDivisionNone;
  String get profileRoleTitle;
  String get roleFanTitle;
  String get roleFanBody;
  String get roleOrganizerTitle;
  String get roleOrganizerBody;
  String get rolePlayerTitle;
  String get rolePlayerBody;
  String get roleNote;
  String get photoAdd;
  String get photoChange;
  String get photoRemove;
  String get photoFailed;
  String get profileContinue;
  String get profileSave;
  String get profileSaved;
  String get profileUseOtherNumber;
  String get signOut;
  String get signOutTitle;
  String get signOutBody;
  String get actionCancel;
  String get profileSignedOutHint;

  // ---- Location and map (Step 1.2) ----
  String get locationLabel;
  String get locationHint;
  String get locationSheetTitle;
  String get locDistrict;
  String get locDistrictHint;
  String get locUpazila;
  String get locUpazilaHint;
  String get locUnion;
  String get locUnionHint;
  String get locVillage;
  String get locVillageHint;
  String get locConfirm;
  String get locClear;
  String get locSearchHint;
  String get locNoResults;
  String get groundNameLabel;
  String get groundNameHint;
  String get locKindVillage;
  String get locKindCity;
  String get locCity;
  String get locCityHint;
  String get locThana;
  String get locThanaHint;
  String get locWard;
  String get locWardHint;
  String get locArea;
  String get locAreaHint;
  String get locRoad;
  String get locRoadHint;
  String get locHouse;
  String get locHouseHint;
  String get locDetails;
  String get locDetailsHint;
  String get mapsLinkLabel;
  String get mapsLinkHint;
  String get mapPick;
  String get mapChange;
  String get mapOpen;
  String get mapRemove;
  String get mapUseHere;
  String get mapMoveHint;
  String get mapOutside;
  String get mapOpenFailed;

  // ---- Create tournament (Step 1.3) ----
  String get tcStepBasic;
  String get tcStepRules;
  String get tcStepPrize;
  String get tcStepPlace;
  String get tcStepReview;
  String get tcNext;
  String get tcBack;
  String get tcSubmit;
  String get tcSaveDraft;
  String get tcSubmitted;
  String get tcDraftSaved;
  String get tcSaveFailed;
  String get tcDiscardTitle;
  String get tcDiscardBody;
  String get tcDiscardStay;
  String get tcDiscardLeave;
  String get tcReviewNote;
  String get tcReviewTitle;
  String get tcName;
  String get tcNameHint;
  String get tcSport;
  String get tcFootball;
  String get tcCricket;
  String get tcStartDate;
  String get tcEndDate;
  String get tcDateHint;
  String get tcMaxTeams;
  String get tcDescription;
  String get tcDescriptionHint;
  String get tcPoster;
  String get tcPosterHint;
  String get tcPhotoRemove;
  String get tcPhotoTooBig;
  String get tcFormat;
  String get tcFormatKnockout;
  String get tcFormatLeague;
  String get tcFormatGroup;
  String get tcFormatGroupKnockout;
  String get tcFormatDouble;
  String get tcCricketFormat;
  String get tcOvers;
  String get tcOversUnit;
  String get tcMatchTime;
  String get tcAgeTitle;
  String get tcAgeMin;
  String get tcAgeMax;
  String get tcAgeHint;
  String get tcRules;
  String get tcRulesHint;
  String get tcDeadline;
  String get tcClear;
  String get tcEntryTitle;
  String get tcEntryCaptainTitle;
  String get tcEntryCaptainBody;
  String get tcEntrySquadTitle;
  String get tcEntrySquadBody;
  String get tcPlayersMin;
  String get tcPlayersMax;
  String get tcFee;
  String get tcFeeHint;
  String get tcFeeNote;
  String get tcPrizesTitle;
  String get tcPrizeChampion;
  String get tcPrizeRunnerUp;
  String get tcPrizeThird;
  String get tcPrizeHint;
  String get tcAwardsTitle;
  String get tcPrizeNote;
  String get tcPrizeNoteHint;
  String get tcPrizePhoto;
  String get tcPlaceTitle;
  String get tcGroundTitle;
  String get tcGroundPhoto;
  String get tcOrganizerTitle;
  String get tcOrganizerName;
  String get tcOrganization;
  String get tcOrganizationHint;
  String get tcContactPhone;
  String get tcContactNote;
  String get tnDates;
  String get tnPlace;
  String get tnTeams;
  String get tnFee;
  String get tnFree;
  String get tnPrizes;
  String get tnRegistration;
  String get tnRegisterBy;
  String get tnOrganizedBy;
  String get tnContact;
  String get tnAbout;
  String get tnMatches;
  String get tnNotFoundTitle;
  String get tnNotFoundBody;
  String get tmEmptyTitle;
  String get tmEmptyBody;

  String tcMinutes(int minutes);
  String tnTeamsCount(int count);
  String tnSquadSize(int min, int max);
  String tnCricketLine(String label, int overs);
  String tnAgeRange(int? min, int? max);
  String tcFormatName(TournamentFormat format);
  String tcAward(TournamentAward award);
  String tnStatus(TournamentStatus status);

  String authCodeSentTo(String phone);
  String authResendIn(int seconds);

  // ---- Names of enum values ----
  String permission(Permission permission);
  String accountRole(AccountRole role);
  String audience(Audience audience);
  String validation(ValidationIssue issue);

  /// Who may open a screen, in words.
  String accessOf(ScreenSpec spec) {
    switch (spec.access) {
      case ScreenAccess.public:
        return accessAnyone;
      case ScreenAccess.signedIn:
        return accessSignedIn;
      case ScreenAccess.permission:
        return permission(spec.permission!);
    }
  }

  /// All plain texts, for tests that check the two languages are complete.
  /// Add new plain texts here too.
  String get tsDraft;
  String get tsPendingApproval;
  String get tsPublished;
  String get tsRegistrationOpen;
  String get tsRegistrationClosed;
  String get tsOngoing;
  String get tsCompleted;
  String get tsCancelled;
  String get tsRegistrationStep;
  String get tsActionSubmit;
  String get tsActionWithdraw;
  String get tsActionApprove;
  String get tsActionReject;
  String get tsActionOpenRegistration;
  String get tsActionCloseRegistration;
  String get tsActionReopenRegistration;
  String get tsActionStart;
  String get tsActionComplete;
  String get tsActionCancel;
  String get tsHintSubmit;
  String get tsHintWithdraw;
  String get tsHintApprove;
  String get tsHintReject;
  String get tsHintOpenRegistration;
  String get tsHintCloseRegistration;
  String get tsHintReopenRegistration;
  String get tsHintStart;
  String get tsHintComplete;
  String get tsHintCancel;
  String get tsConfirmBody;
  String get tsConfirmYes;
  String get tsReasonLabel;
  String get tsReasonHint;
  String get tsReasonTooShort;
  String get tsManageTitle;
  String get tsHistoryTitle;
  String get tsHistoryEmpty;
  String get tsChangeSaved;
  String get tsChangeQueued;
  String get tsChangeRefused;
  String get tsDenied;
  String get tsIllegal;
  String get tsNoActions;
  String get tsCancelledBanner;
  String tsByWho(String name);
  String tsFromTo(String from, String to);

  String get srTitle;
  String get srPlaceholder;
  String get srPlaceholderHint;
  String get srTournaments;
  String get srTeams;
  String get srFilters;
  String get srApply;
  String get srClearAll;
  String get srClearSearch;
  String get srSport;
  String get srFootball;
  String get srCricket;
  String get srStatus;
  String get srUpcoming;
  String get srOngoing;
  String get srCompleted;
  String get srEntryFee;
  String get srAll;
  String get srFree;
  String get srPaid;
  String get srFormat;
  String get srFormatKnockout;
  String get srFormatLeague;
  String get srFormatGroup;
  String get srFormatGroupKnockout;
  String get srFormatDouble;
  String get srFormatOther;
  String get srPrize;
  String get srPrizeAny;
  String get srPrizeAvailable;
  String get srPrizeNone;
  String get srMinPrize;
  String get srMaxPrize;
  String get srPrizeRangeInvalid;
  String get srPrizeConflict;
  String get srDate;
  String get srStartDate;
  String get srEndDate;
  String get srPickDate;
  String get srDateRangeInvalid;
  String get srLocation;
  String get srDivision;
  String get srDistrict;
  String get srUpazila;
  String get srUnion;
  String get srVillage;
  String get srSelect;
  String get srSelectParentFirst;
  String get srFilterOptions;
  String get srNoOptions;
  String get srNoResults;
  String get srErrorServer;
  String get srErrorNetwork;
  String get srRetry;
  String get srOfflineBanner;
  String get srLoadMoreFailed;
  String srFiltersWithCount(String n);
  String srFeeAmount(String a);
  String srPrizeAmount(String a);
  String srPrizeFrom(String a);
  String srPrizeUpTo(String a);
  String srDateFrom(String d);
  String srDateUntil(String d);
  String srRemoveFilter(String label);

  srTitle,
  srPlaceholder,
  srPlaceholderHint,
  srTournaments,
  srTeams,
  srFilters,
  srApply,
  srClearAll,
  srClearSearch,
  srSport,
  srFootball,
  srCricket,
  srStatus,
  srUpcoming,
  srOngoing,
  srCompleted,
  srEntryFee,
  srAll,
  srFree,
  srPaid,
  srFormat,
  srFormatKnockout,
  srFormatLeague,
  srFormatGroup,
  srFormatGroupKnockout,
  srFormatDouble,
  srFormatOther,
  srPrize,
  srPrizeAny,
  srPrizeAvailable,
  srPrizeNone,
  srMinPrize,
  srMaxPrize,
  srPrizeRangeInvalid,
  srPrizeConflict,
  srDate,
  srStartDate,
  srEndDate,
  srPickDate,
  srDateRangeInvalid,
  srLocation,
  srDivision,
  srDistrict,
  srUpazila,
  srUnion,
  srVillage,
  srSelect,
  srSelectParentFirst,
  srFilterOptions,
  srNoOptions,
  srNoResults,
  srErrorServer,
  srErrorNetwork,
  srRetry,
  srOfflineBanner,
  srLoadMoreFailed,

  String get trWizardTitle;
  String get trStepTournament;
  String get trStepTeam;
  String get trStepPlayers;
  String get trStepReview;
  String get trStepSubmit;
  String get trBack;
  String get trNext;
  String get trAcceptRules;
  String get trTournamentUnavailable;
  String get trClosed;
  String get trFullWaitlist;
  String get trChooseTeam;
  String get trNewTeam;
  String get trTeamName;
  String get trTeamNameHint;
  String get trTeamNameInvalid;
  String get trTeamLogo;
  String get trLogoAdd;
  String get trLogoChange;
  String get trLogoRequired;
  String get trPhotoTooBig;
  String get trTeamAbout;
  String get trTeamAboutHint;
  String get trTeamArea;
  String get trContactPhone;
  String get trContactNote;
  String get trSaveTeam;
  String get trTeamSaved;
  String get trCreateTeam;
  String get trNoTeams;
  String get trTeamLimitReached;
  String get trDeleteTeam;
  String get trDeleteTeamBody;
  String get trAddPlayer;
  String get trEditPlayer;
  String get trRemovePlayer;
  String get trPlayerName;
  String get trJersey;
  String get trPosition;
  String get trMakeCaptain;
  String get trCaptainChip;
  String get trNeedCaptain;
  String get trJerseyTaken;
  String get trJerseyInvalid;
  String get trShowPhotos;
  String get trShowPhotosHint;
  String get trPosGk;
  String get trPosDf;
  String get trPosMf;
  String get trPosFw;
  String get trPosBat;
  String get trPosBowl;
  String get trPosAll;
  String get trPosWk;
  String get trPlayersChangeNote;
  String get trPlayersSaved;
  String get trReviewTitle;
  String get trFeeTitle;
  String get trFeeFree;
  String get trFeeNote;
  String get trSubmit;
  String get trSubmitNote;
  String get trSubmitted;
  String get trSubmittedOffline;
  String get trOpenMyRegistrations;
  String get trDraftSaved;
  String get trLeaveTitle;
  String get trLeaveBody;
  String get trLeave;
  String get trStay;
  String get trAlreadyRegistered;
  String get trNameTaken;
  String get trTooManyRegistrations;
  String get trStatusPending;
  String get trStatusApproved;
  String get trStatusRejected;
  String get trStatusWaitlisted;
  String get trStatusWithdrawn;
  String get trStatusSending;
  String get trStatusNotAccepted;
  String get trRejectionReason;
  String get trNoRegistrations;
  String get trWithdraw;
  String get trWithdrawBody;
  String get trTabPending;
  String get trTabApproved;
  String get trTabWaiting;
  String get trTabRejected;
  String get trApprove;
  String get trReject;
  String get trMoveToWaiting;
  String get trViewTeam;
  String get trRejectTitle;
  String get trRejectReasonHint;
  String get trReasonTooShort;
  String get trNoSlot;
  String get trSlotFreeHint;
  String get trDecisionSaved;
  String get trDecisionRefused;
  String get trNoApplications;
  String get trSearchTeams;
  String get trApplicationHistory;
  String get trDenied;
  String get trRegisteredTeams;
  String get trAbout;
  String get trSquad;
  String get trTeamNotFound;
  String get trNotYourTeam;
  String get trAboutTooLong;
  String get trErrorGeneric;
  String get trSignInFirst;
  String get trRateLimited;
  String get trTeamInUse;
  String get trEditLocked;
  String get trRegistrationNotFound;
  String get trCancel;
  String get trSport;
  String get trFootball;
  String get trCricket;
  String get trMyTeamsTitle;
  String get trEditTeam;
  String get trApplicationsTitle;
  String get trPlayerPhoto;
  String get trRemovePhoto;
  String get trSavePlayer;
  String get trPhotoLimit;
  String get trTournamentDates;
  String get trTournamentLocation;
  String get trDeadline;
  String get trTeamLimit;
  String get trEventSubmitted;
  String get trEventPlayersChanged;
  String get trEventTeamChanged;
  String trPlayersCount(int n, int min, int max);
  String trPlayersTooFew(int min);
  String trPlayersTooMany(int max);
  String trSlots(int approved, int limit);
  String trCaptainLabel(String name);
  String trPlayersLabel(int n);
  String trFeeTaka(int n);
  String trPlacesLeft(int n);
  String trPlayersRange(int min, int max);
  String get trNoPending;
  String get trNoApproved;
  String get trNoWaiting;
  String get trNoRejected;

  trWizardTitle,
  trStepTournament,
  trStepTeam,
  trStepPlayers,
  trStepReview,
  trStepSubmit,
  trBack,
  trNext,
  trAcceptRules,
  trTournamentUnavailable,
  trClosed,
  trFullWaitlist,
  trChooseTeam,
  trNewTeam,
  trTeamName,
  trTeamNameHint,
  trTeamNameInvalid,
  trTeamLogo,
  trLogoAdd,
  trLogoChange,
  trLogoRequired,
  trPhotoTooBig,
  trTeamAbout,
  trTeamAboutHint,
  trTeamArea,
  trContactPhone,
  trContactNote,
  trSaveTeam,
  trTeamSaved,
  trCreateTeam,
  trNoTeams,
  trTeamLimitReached,
  trDeleteTeam,
  trDeleteTeamBody,
  trAddPlayer,
  trEditPlayer,
  trRemovePlayer,
  trPlayerName,
  trJersey,
  trPosition,
  trMakeCaptain,
  trCaptainChip,
  trNeedCaptain,
  trJerseyTaken,
  trJerseyInvalid,
  trShowPhotos,
  trShowPhotosHint,
  trPosGk,
  trPosDf,
  trPosMf,
  trPosFw,
  trPosBat,
  trPosBowl,
  trPosAll,
  trPosWk,
  trPlayersChangeNote,
  trPlayersSaved,
  trReviewTitle,
  trFeeTitle,
  trFeeFree,
  trFeeNote,
  trSubmit,
  trSubmitNote,
  trSubmitted,
  trSubmittedOffline,
  trOpenMyRegistrations,
  trDraftSaved,
  trLeaveTitle,
  trLeaveBody,
  trLeave,
  trStay,
  trAlreadyRegistered,
  trNameTaken,
  trTooManyRegistrations,
  trStatusPending,
  trStatusApproved,
  trStatusRejected,
  trStatusWaitlisted,
  trStatusWithdrawn,
  trStatusSending,
  trStatusNotAccepted,
  trRejectionReason,
  trNoRegistrations,
  trWithdraw,
  trWithdrawBody,
  trTabPending,
  trTabApproved,
  trTabWaiting,
  trTabRejected,
  trApprove,
  trReject,
  trMoveToWaiting,
  trViewTeam,
  trRejectTitle,
  trRejectReasonHint,
  trReasonTooShort,
  trNoSlot,
  trSlotFreeHint,
  trDecisionSaved,
  trDecisionRefused,
  trNoApplications,
  trSearchTeams,
  trApplicationHistory,
  trDenied,
  trRegisteredTeams,
  trAbout,
  trSquad,
  trTeamNotFound,
  trNotYourTeam,
  trAboutTooLong,
  trErrorGeneric,
  trSignInFirst,
  trRateLimited,
  trTeamInUse,
  trEditLocked,
  trRegistrationNotFound,
  trCancel,
  trSport,
  trFootball,
  trCricket,
  trMyTeamsTitle,
  trEditTeam,
  trApplicationsTitle,
  trPlayerPhoto,
  trRemovePhoto,
  trSavePlayer,
  trPhotoLimit,
  trTournamentDates,
  trTournamentLocation,
  trDeadline,
  trTeamLimit,
  trEventSubmitted,
  trEventPlayersChanged,
  trEventTeamChanged,
  trNoPending,
  trNoApproved,
  trNoWaiting,
  trNoRejected,

  String get ptTitle;
  String get ptColPos;
  String get ptColTeam;
  String get ptColMp;
  String get ptColW;
  String get ptColD;
  String get ptColL;
  String get ptColGf;
  String get ptColGa;
  String get ptColGd;
  String get ptColPts;
  String get ptColWin;
  String get ptRulesNote;
  String get ptTiedNote;
  String get ptNoTeamsTitle;
  String get ptNoTeamsBody;
  String get ptNoTeamsInGroup;
  String get ptNoGroup;
  String get ptNotFound;
  String get ptNotFootball;
  String get ptFormatNoTable;
  String get ptLoadError;
  String get ptFromCache;
  String ptMatchesCounted(int count);
  String ptSkippedNote(int count);
  String ptRowSemantics(int position, String team, int points);

  String get svNotConnected;
  String get svNotConnectedTitle;
  String get kbTitle;
  String get kbManageTitle;

  List<String> get debugAllTexts => <String>[
        tabHome, tabExplore, tabCreate, tabMySports, tabProfile,
        goHome, tryAgain, signIn, continueWithoutSigningIn, notSignedIn,
        signInComingSoon, linkInvalid, linkTitle, pageNotFoundTitle,
        pageNotFoundMessage, noAccessTitle, noAccessMessage, noAccessHint,
        welcome, homeIntro, quickLinks, exploreIntro, createIntro,
        mySportsIntro, idLabel, accessAnyone, accessSignedIn, errorTitle,
        offlineTitle, offlineMessage, offlineNoPending, syncing,
        privacyTitle, privacyWhoCanSee, privacyPhone, privacyAge,
        privacyPhoto, privacyContact, privacyWhoCanMessage,
        privacyFindByPhone, privacyPlayers, privacyTalentSearch,
        privacyTalentSearchHint, privacyShowStats, privacyFooter,
        languageTitle, languageIntro,
        appearanceTitle, appearanceIntro, appearanceDark, appearanceLight,
        appearanceSystem,
        homeBannerTitle,
        homeBannerBody,
        actionCreateTournament,
        quickDiscoverTitle,
        quickDiscoverBody,
        quickCreateBody,
        quickJoinTitle,
        quickJoinBody,
        trendingTitle,
        liveMatchesTitle,
        seeAll,
        searchHint,
        trendingEmpty,
        liveEmpty,
        authWelcomeBack,
        authSignInSubtitle,
        authPhoneLabel,
        authPhoneHint,
        authSendCode,
        authTermsNote,
        authVerifyHeading,
        authVerify,
        authResend,
        authChangeNumber,
        authCodeResent,
        authCodeWrong,
        authTooMany,
        authOffline,
        authSomethingWrong,
        authPreviewHint,
        profileSetupHeading,
        profileSetupIntro,
        profileName,
        profileNameHint,
        profileDivision,
        profileDivisionHint,
        profileDivisionNone,
        profileRoleTitle,
        roleFanTitle,
        roleFanBody,
        roleOrganizerTitle,
        roleOrganizerBody,
        rolePlayerTitle,
        rolePlayerBody,
        roleNote,
        photoAdd,
        photoChange,
        photoRemove,
        photoFailed,
        profileContinue,
        profileSave,
        profileSaved,
        profileUseOtherNumber,
        signOut,
        signOutTitle,
        signOutBody,
        actionCancel,
        locationLabel,
        locationHint,
        locationSheetTitle,
        locDistrict,
        locDistrictHint,
        locUpazila,
        locUpazilaHint,
        locUnion,
        locUnionHint,
        locVillage,
        locVillageHint,
        locConfirm,
        locClear,
        locSearchHint,
        locNoResults,
        groundNameLabel,
        groundNameHint,
        locKindVillage,
        locKindCity,
        locCity,
        locCityHint,
        locThana,
        locThanaHint,
        locWard,
        locWardHint,
        locArea,
        locAreaHint,
        locRoad,
        locRoadHint,
        locHouse,
        locHouseHint,
        locDetails,
        locDetailsHint,
        mapsLinkLabel,
        mapsLinkHint,
        mapPick,
        mapChange,
        mapOpen,
        mapRemove,
        mapUseHere,
        mapMoveHint,
        mapOutside,
        mapOpenFailed,
        profileSignedOutHint,
        tcStepBasic, tcStepRules, tcStepPrize, tcStepPlace, tcStepReview,
        tcNext, tcBack, tcSubmit, tcSaveDraft, tcSubmitted, tcDraftSaved,
        tcSaveFailed, tcDiscardTitle, tcDiscardBody, tcDiscardStay,
        tcDiscardLeave, tcReviewNote, tcReviewTitle, tcName, tcNameHint,
        tcSport, tcFootball, tcCricket, tcStartDate, tcEndDate, tcDateHint,
        tcMaxTeams, tcDescription, tcDescriptionHint, tcPoster, tcPosterHint,
        tcPhotoRemove, tcPhotoTooBig, tcFormat, tcFormatKnockout,
        tcFormatLeague, tcFormatGroup, tcFormatGroupKnockout, tcFormatDouble,
        tcCricketFormat, tcOvers, tcOversUnit, tcMatchTime, tcAgeTitle,
        tcAgeMin, tcAgeMax, tcAgeHint, tcRules, tcRulesHint, tcDeadline,
        tcClear, tcEntryTitle, tcEntryCaptainTitle, tcEntryCaptainBody,
        tcEntrySquadTitle, tcEntrySquadBody, tcPlayersMin, tcPlayersMax,
        tcFee, tcFeeHint, tcFeeNote, tcPrizesTitle, tcPrizeChampion,
        tcPrizeRunnerUp, tcPrizeThird, tcPrizeHint, tcAwardsTitle,
        tcPrizeNote, tcPrizeNoteHint, tcPrizePhoto, tcPlaceTitle,
        tcGroundTitle, tcGroundPhoto, tcOrganizerTitle, tcOrganizerName,
        tcOrganization, tcOrganizationHint, tcContactPhone, tcContactNote,
        tnDates, tnPlace, tnTeams, tnFee, tnFree, tnPrizes, tnRegistration,
        tnRegisterBy, tnOrganizedBy, tnContact, tnAbout, tnMatches,
        tnNotFoundTitle, tnNotFoundBody, tmEmptyTitle, tmEmptyBody,
        tsDraft,
        tsPendingApproval,
        tsPublished,
        tsRegistrationOpen,
        tsRegistrationClosed,
        tsOngoing,
        tsCompleted,
        tsCancelled,
        tsRegistrationStep,
        tsActionSubmit,
        tsActionWithdraw,
        tsActionApprove,
        tsActionReject,
        tsActionOpenRegistration,
        tsActionCloseRegistration,
        tsActionReopenRegistration,
        tsActionStart,
        tsActionComplete,
        tsActionCancel,
        tsHintSubmit,
        tsHintWithdraw,
        tsHintApprove,
        tsHintReject,
        tsHintOpenRegistration,
        tsHintCloseRegistration,
        tsHintReopenRegistration,
        tsHintStart,
        tsHintComplete,
        tsHintCancel,
        tsConfirmBody,
        tsConfirmYes,
        tsReasonLabel,
        tsReasonHint,
        tsReasonTooShort,
        tsManageTitle,
        tsHistoryTitle,
        tsHistoryEmpty,
        tsChangeSaved,
        tsChangeQueued,
        tsChangeRefused,
        tsDenied,
        tsIllegal,
        tsNoActions,
        tsCancelledBanner,
        srTitle,
        srPlaceholder,
        srPlaceholderHint,
        srTournaments,
        srTeams,
        srFilters,
        srApply,
        srClearAll,
        srClearSearch,
        srSport,
        srFootball,
        srCricket,
        srStatus,
        srUpcoming,
        srOngoing,
        srCompleted,
        srEntryFee,
        srAll,
        srFree,
        srPaid,
        srFormat,
        srFormatKnockout,
        srFormatLeague,
        srFormatGroup,
        srFormatGroupKnockout,
        srFormatDouble,
        srFormatOther,
        srPrize,
        srPrizeAny,
        srPrizeAvailable,
        srPrizeNone,
        srMinPrize,
        srMaxPrize,
        srPrizeRangeInvalid,
        srPrizeConflict,
        srDate,
        srStartDate,
        srEndDate,
        srPickDate,
        srDateRangeInvalid,
        srLocation,
        srDivision,
        srDistrict,
        srUpazila,
        srUnion,
        srVillage,
        srSelect,
        srSelectParentFirst,
        srFilterOptions,
        srNoOptions,
        srNoResults,
        srErrorServer,
        srErrorNetwork,
        srRetry,
        srOfflineBanner,
        srLoadMoreFailed,
        trWizardTitle,
        trStepTournament,
        trStepTeam,
        trStepPlayers,
        trStepReview,
        trStepSubmit,
        trBack,
        trNext,
        trAcceptRules,
        trTournamentUnavailable,
        trClosed,
        trFullWaitlist,
        trChooseTeam,
        trNewTeam,
        trTeamName,
        trTeamNameHint,
        trTeamNameInvalid,
        trTeamLogo,
        trLogoAdd,
        trLogoChange,
        trLogoRequired,
        trPhotoTooBig,
        trTeamAbout,
        trTeamAboutHint,
        trTeamArea,
        trContactPhone,
        trContactNote,
        trSaveTeam,
        trTeamSaved,
        trCreateTeam,
        trNoTeams,
        trTeamLimitReached,
        trDeleteTeam,
        trDeleteTeamBody,
        trAddPlayer,
        trEditPlayer,
        trRemovePlayer,
        trPlayerName,
        trJersey,
        trPosition,
        trMakeCaptain,
        trCaptainChip,
        trNeedCaptain,
        trJerseyTaken,
        trJerseyInvalid,
        trShowPhotos,
        trShowPhotosHint,
        trPosGk,
        trPosDf,
        trPosMf,
        trPosFw,
        trPosBat,
        trPosBowl,
        trPosAll,
        trPosWk,
        trPlayersChangeNote,
        trPlayersSaved,
        trReviewTitle,
        trFeeTitle,
        trFeeFree,
        trFeeNote,
        trSubmit,
        trSubmitNote,
        trSubmitted,
        trSubmittedOffline,
        trOpenMyRegistrations,
        trDraftSaved,
        trLeaveTitle,
        trLeaveBody,
        trLeave,
        trStay,
        trAlreadyRegistered,
        trNameTaken,
        trTooManyRegistrations,
        trStatusPending,
        trStatusApproved,
        trStatusRejected,
        trStatusWaitlisted,
        trStatusWithdrawn,
        trStatusSending,
        trStatusNotAccepted,
        trRejectionReason,
        trNoRegistrations,
        trWithdraw,
        trWithdrawBody,
        trTabPending,
        trTabApproved,
        trTabWaiting,
        trTabRejected,
        trApprove,
        trReject,
        trMoveToWaiting,
        trViewTeam,
        trRejectTitle,
        trRejectReasonHint,
        trReasonTooShort,
        trNoSlot,
        trSlotFreeHint,
        trDecisionSaved,
        trDecisionRefused,
        trNoApplications,
        trSearchTeams,
        trApplicationHistory,
        trDenied,
        trRegisteredTeams,
        trAbout,
        trSquad,
        trTeamNotFound,
        trNotYourTeam,
        trAboutTooLong,
        trErrorGeneric,
        trSignInFirst,
        trRateLimited,
        trTeamInUse,
        trEditLocked,
        trRegistrationNotFound,
        trCancel,
        trSport,
        trFootball,
        trCricket,
        trMyTeamsTitle,
        trEditTeam,
        trApplicationsTitle,
        trPlayerPhoto,
        trRemovePhoto,
        trSavePlayer,
        trPhotoLimit,
        trTournamentDates,
        trTournamentLocation,
        trDeadline,
        trTeamLimit,
        trEventSubmitted,
        trEventPlayersChanged,
        trEventTeamChanged,
        trNoPending,
        trNoApproved,
        trNoWaiting,
        trNoRejected,
        ptTitle,
        ptColPos,
        ptColTeam,
        ptColMp,
        ptColW,
        ptColD,
        ptColL,
        ptColGf,
        ptColGa,
        ptColGd,
        ptColPts,
        ptColWin,
        ptRulesNote,
        ptTiedNote,
        ptNoTeamsTitle,
        ptNoTeamsBody,
        ptNoTeamsInGroup,
        ptNoGroup,
        ptNotFound,
        ptNotFootball,
        ptFormatNoTable,
        ptLoadError,
        ptFromCache,
        svNotConnected,
        svNotConnectedTitle,
        kbTitle,
        kbManageTitle,
      ];
}

extension AppStringsContext on BuildContext {
  /// Text in the current language: `context.s.tryAgain`.
  AppStrings get s => AppStrings.of(this);
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLanguage.values.any((language) => language.code == locale.languageCode);

  @override
  Future<AppStrings> load(Locale locale) {
    final AppStrings strings =
        AppLanguage.fromCode(locale.languageCode) == AppLanguage.bangla
            ? const BanglaStrings()
            : const EnglishStrings();
    return SynchronousFuture<AppStrings>(strings);
  }

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}
