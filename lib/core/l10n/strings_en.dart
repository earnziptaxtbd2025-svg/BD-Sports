import '../auth/account_role.dart';
import '../auth/permission.dart';
import '../privacy/privacy_settings.dart';
import '../security/validation_issue.dart';
import '../tournament/tournament_enums.dart';
import 'app_language.dart';
import 'app_strings.dart';

class EnglishStrings extends AppStrings {
  const EnglishStrings();

  @override
  AppLanguage get language => AppLanguage.english;

  @override
  String get tabHome => 'Home';
  @override
  String get tabExplore => 'Explore';
  @override
  String get tabCreate => 'Create';
  @override
  String get tabMySports => 'My Sports';
  @override
  String get tabProfile => 'Profile';

  @override
  String get goHome => 'Go to Home';
  @override
  String get tryAgain => 'Try again';
  @override
  String get signIn => 'Sign in';
  @override
  String get continueWithoutSigningIn => 'Continue without signing in';
  @override
  String get notSignedIn => 'Not signed in';
  @override
  String get signInComingSoon => 'Sign-in is built in Step 1.1.';
  @override
  String get linkInvalid => 'This link is not valid.';
  @override
  String get linkTitle => 'Link';
  @override
  String get pageNotFoundTitle => 'Not found';
  @override
  String get pageNotFoundMessage => 'This page does not exist.';
  @override
  String get noAccessTitle => 'No access';
  @override
  String get noAccessMessage => 'You do not have access to this screen.';
  @override
  String get noAccessHint =>
      'Ask the organizer for permission, or sign in with another account.';

  @override
  String get welcome => 'Welcome';
  @override
  String get homeIntro => 'Tournaments near you will appear here (Step 1.5).';
  @override
  String get quickLinks => 'Quick links';
  @override
  String get exploreIntro =>
      'Find tournaments, teams, players, coaches and grounds.';
  @override
  String get createIntro => 'Start a tournament, team, club or profile.';
  @override
  String get mySportsIntro => 'Everything that belongs to you.';

  @override
  String stepLabel(String step) => 'Step $step';
  @override
  String builtInStep(String step) => 'Built in Step $step';
  @override
  String accessLine(String access) => 'Access: $access';
  @override
  String get idLabel => 'ID';
  @override
  String get accessAnyone => 'Anyone';
  @override
  String get accessSignedIn => 'Signed in';

  @override
  String get errorTitle => 'Something went wrong';
  @override
  String get offlineTitle => 'You are offline';
  @override
  String get offlineMessage =>
      'Showing saved information. It updates when the internet is back.';

  @override
  String offlineWithPending(int count) =>
      'Offline. $count change(s) saved on this phone, will sync automatically.';
  @override
  String get offlineNoPending =>
      'You are offline. Saved changes will sync when the internet is back.';
  @override
  String get syncing => 'Syncing...';
  @override
  String changesFailed(int count) => '$count change(s) could not be saved.';
  @override
  String changesWaiting(int count) => '$count change(s) waiting to sync.';

  @override
  String get privacyTitle => 'Privacy settings';
  @override
  String get privacyWhoCanSee => 'Who can see';
  @override
  String get privacyPhone => 'Phone number';
  @override
  String get privacyAge => 'Age';
  @override
  String get privacyPhoto => 'Profile photo';
  @override
  String get privacyContact => 'Contact';
  @override
  String get privacyWhoCanMessage => 'Who can message me';
  @override
  String get privacyFindByPhone => 'People can find me by phone number';
  @override
  String get privacyPlayers => 'Players';
  @override
  String get privacyTalentSearch => 'Show me in talent search';
  @override
  String get privacyTalentSearchHint =>
      'Clubs and academies can find your profile.';
  @override
  String get privacyShowStats => 'Show my match statistics';
  @override
  String get privacyFooter =>
      'These choices are saved on this phone for now. They will be linked to '
      'your account when sign-in is added.';

  @override
  String get languageTitle => 'Language';
  @override
  String get languageIntro => 'Choose the language of the app.';

  @override
  String get appearanceTitle => 'Appearance';

  @override
  String get appearanceIntro => 'Choose how the app looks.';

  @override
  String get appearanceDark => 'Dark';

  @override
  String get appearanceLight => 'Light';

  @override
  String get appearanceSystem => 'Same as phone';

  @override
  String get homeBannerTitle => 'Create Your Own Tournament!';

  @override
  String get homeBannerBody => 'Bring your sports event to life.';

  @override
  String get actionCreateTournament => 'Create Tournament';

  @override
  String get quickDiscoverTitle => 'Discover Tournaments';

  @override
  String get quickDiscoverBody => 'Find and join';

  @override
  String get quickCreateBody => 'Start your event';

  @override
  String get quickJoinTitle => 'Join Tournament';

  @override
  String get quickJoinBody => 'Be a part';

  @override
  String get trendingTitle => 'Trending Tournaments';

  @override
  String get liveMatchesTitle => 'Live Matches';

  @override
  String get seeAll => 'See All';

  @override
  String get searchHint => 'Search tournaments...';

  @override
  String get trendingEmpty => 'Popular tournaments will show here.';

  @override
  String get liveEmpty => 'Matches being played now will show here.';

  @override
  String get authWelcomeBack => 'Welcome back!';

  @override
  String get authSignInSubtitle => 'Sign in with your mobile number to continue.';

  @override
  String get authPhoneLabel => 'Mobile number';

  @override
  String get authPhoneHint => '01XXXXXXXXX';

  @override
  String get authSendCode => 'Send code';

  @override
  String get authTermsNote => 'By continuing you agree to the terms and privacy policy.';

  @override
  String get authVerifyHeading => 'Enter the code';

  @override
  String get authVerify => 'Verify';

  @override
  String get authResend => 'Resend code';

  @override
  String get authChangeNumber => 'Change number';

  @override
  String get authCodeResent => 'A new code was sent.';

  @override
  String get authCodeWrong => 'The code is not correct or has expired. Check it or ask for a new code.';

  @override
  String get authTooMany => 'Too many tries. Please wait a few minutes.';

  @override
  String get authOffline => 'No internet. Connect and try again.';

  @override
  String get authSomethingWrong => 'Something went wrong. Please try again.';

  @override
  String get authPreviewHint => 'Preview mode: no SMS is sent. Use the code 123456.';

  @override
  String get profileSetupHeading => 'Tell us about you';

  @override
  String get profileSetupIntro => 'This helps organizers and teams know who you are.';

  @override
  String get profileName => 'Full name';

  @override
  String get profileNameHint => 'Your name';

  @override
  String get profileDivision => 'Division';

  @override
  String get profileDivisionHint => 'Choose your division';

  @override
  String get profileDivisionNone => 'Not set';

  @override
  String get profileRoleTitle => 'I mainly want to';

  @override
  String get roleFanTitle => 'Fan';

  @override
  String get roleFanBody => 'Follow and stay updated';

  @override
  String get roleOrganizerTitle => 'Organizer';

  @override
  String get roleOrganizerBody => 'Create and run tournaments';

  @override
  String get rolePlayerTitle => 'Player';

  @override
  String get rolePlayerBody => 'Join tournaments with your team';

  @override
  String get roleNote => 'You can change this later. It does not change what you are allowed to do.';

  @override
  String get photoAdd => 'Add photo';

  @override
  String get photoChange => 'Change photo';

  @override
  String get photoRemove => 'Remove photo';

  @override
  String get photoFailed => 'Could not use that photo. Try another.';

  @override
  String get profileContinue => 'Continue';

  @override
  String get profileSave => 'Save';

  @override
  String get profileSaved => 'Profile saved.';

  @override
  String get profileUseOtherNumber => 'Use a different number';

  @override
  String get signOut => 'Sign out';

  @override
  String get signOutTitle => 'Sign out?';

  @override
  String get signOutBody => 'You can sign in again with your mobile number.';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get profileSignedOutHint => 'Sign in to create and join tournaments.';

  @override
  String get locationLabel => 'Your area';

  @override
  String get locationHint => 'Choose your area';

  @override
  String get locationSheetTitle => 'Select location';

  @override
  String get locDistrict => 'District';

  @override
  String get locDistrictHint => 'Choose district';

  @override
  String get locUpazila => 'Upazila';

  @override
  String get locUpazilaHint => 'Type the upazila name';

  @override
  String get locUnion => 'Union';

  @override
  String get locUnionHint => 'Type the union name';

  @override
  String get locVillage => 'Village or area';

  @override
  String get locVillageHint => 'Name of the village or neighbourhood';

  @override
  String get locConfirm => 'Confirm location';

  @override
  String get locClear => 'Clear';

  @override
  String get locSearchHint => 'Search...';

  @override
  String get locNoResults => 'Nothing found';

  @override
  String get groundNameLabel => 'Ground name';

  @override
  String get groundNameHint => 'For example Rangpur Stadium';

  @override
  String get locKindVillage => 'Village';

  @override
  String get locKindCity => 'City or town';

  @override
  String get locCity => 'City or town';

  @override
  String get locCityHint => 'City corporation, pourashava or town';

  @override
  String get locThana => 'Thana';

  @override
  String get locThanaHint => 'Name of the thana';

  @override
  String get locWard => 'Ward no.';

  @override
  String get locWardHint => 'For example 12';

  @override
  String get locArea => 'Area or neighbourhood';

  @override
  String get locAreaHint => 'For example Banani';

  @override
  String get locRoad => 'Road no. or name';

  @override
  String get locRoadHint => 'For example 5';

  @override
  String get locHouse => 'House or holding no.';

  @override
  String get locHouseHint => 'For example 12/A';

  @override
  String get locDetails => 'Extra details (optional)';

  @override
  String get locDetailsHint => 'Near the mosque, school, market...';

  @override
  String get mapsLinkLabel => 'Google Maps link (optional)';

  @override
  String get mapsLinkHint => 'Paste the link from Google Maps';

  @override
  String get mapPick => 'Pick on map';

  @override
  String get mapChange => 'Change';

  @override
  String get mapOpen => 'Open in Maps';

  @override
  String get mapRemove => 'Remove pin';

  @override
  String get mapUseHere => 'Use this spot';

  @override
  String get mapMoveHint => 'Move the map until the pin is on the ground.';

  @override
  String get mapOutside => 'This spot is outside Bangladesh. Move the map.';

  @override
  String get mapOpenFailed => 'Could not open Maps.';

  @override
  String get tcStepBasic => 'Basic info';

  @override
  String get tcStepRules => 'Rules';

  @override
  String get tcStepPrize => 'Prize and fee';

  @override
  String get tcStepPlace => 'Location';

  @override
  String get tcStepReview => 'Review';

  @override
  String get tcNext => 'Next';

  @override
  String get tcBack => 'Back';

  @override
  String get tcSubmit => 'Submit for review';

  @override
  String get tcSaveDraft => 'Save as draft';

  @override
  String get tcSubmitted => 'Sent for review. You can follow it in My tournaments.';

  @override
  String get tcDraftSaved => 'Saved as a draft.';

  @override
  String get tcSaveFailed => 'Could not save. Please try again.';

  @override
  String get tcDiscardTitle => 'Leave without saving?';

  @override
  String get tcDiscardBody => 'What you typed will be lost.';

  @override
  String get tcDiscardStay => 'Keep editing';

  @override
  String get tcDiscardLeave => 'Leave';

  @override
  String get tcReviewNote => 'Your tournament will be reviewed before it is published.';

  @override
  String get tcReviewTitle => 'Check everything';

  @override
  String get tcName => 'Tournament name';

  @override
  String get tcNameHint => 'For example Rangpur Football Championship 2026';

  @override
  String get tcSport => 'Sport';

  @override
  String get tcFootball => 'Football';

  @override
  String get tcCricket => 'Cricket';

  @override
  String get tcStartDate => 'Start date';

  @override
  String get tcEndDate => 'End date';

  @override
  String get tcDateHint => 'Choose a date';

  @override
  String get tcMaxTeams => 'Number of teams';

  @override
  String get tcDescription => 'Description (optional)';

  @override
  String get tcDescriptionHint => 'Tell teams and fans about the tournament';

  @override
  String get tcPoster => 'Tournament poster';

  @override
  String get tcPosterHint => 'Tap to add a picture';

  @override
  String get tcPhotoRemove => 'Remove picture';

  @override
  String get tcPhotoTooBig => 'This picture is too big. Choose a smaller one.';

  @override
  String get tcFormat => 'How the tournament is played';

  @override
  String get tcFormatKnockout => 'Knockout';

  @override
  String get tcFormatLeague => 'League';

  @override
  String get tcFormatGroup => 'Group stage';

  @override
  String get tcFormatGroupKnockout => 'Group and knockout';

  @override
  String get tcFormatDouble => 'Double elimination';

  @override
  String get tcCricketFormat => 'Cricket format';

  @override
  String get tcOvers => 'Overs per innings';

  @override
  String get tcOversUnit => 'overs';

  @override
  String get tcMatchTime => 'Time of one match';

  @override
  String get tcAgeTitle => 'Age limit (optional)';

  @override
  String get tcAgeMin => 'Youngest age';

  @override
  String get tcAgeMax => 'Oldest age';

  @override
  String get tcAgeHint => 'Leave empty for no limit';

  @override
  String get tcRules => 'Rules';

  @override
  String get tcRulesHint => 'Write the main rules teams must follow';

  @override
  String get tcDeadline => 'Registration deadline (optional)';

  @override
  String get tcClear => 'Clear';

  @override
  String get tcEntryTitle => 'What must a team give when it registers?';

  @override
  String get tcEntryCaptainTitle => 'Captain only';

  @override
  String get tcEntryCaptainBody => 'Team name, captain\'s name and phone. The quickest way.';

  @override
  String get tcEntrySquadTitle => 'Captain and players';

  @override
  String get tcEntrySquadBody => 'The name of every player too. Needed to check ages and lock the squad.';

  @override
  String get tcPlayersMin => 'Fewest players';

  @override
  String get tcPlayersMax => 'Most players';

  @override
  String get tcFee => 'Entry fee per team (Tk)';

  @override
  String get tcFeeHint => '0 means free';

  @override
  String get tcFeeNote => 'Teams pay the organizer directly. Online payment comes later.';

  @override
  String get tcPrizesTitle => 'Prize money';

  @override
  String get tcPrizeChampion => 'Champion (Tk)';

  @override
  String get tcPrizeRunnerUp => 'Runner-up (Tk)';

  @override
  String get tcPrizeThird => 'Third place (Tk)';

  @override
  String get tcPrizeHint => 'Leave empty if none';

  @override
  String get tcAwardsTitle => 'Awards for players';

  @override
  String get tcPrizeNote => 'Other prizes (optional)';

  @override
  String get tcPrizeNoteHint => 'For example trophy, medals, jerseys';

  @override
  String get tcPrizePhoto => 'Prize photo (optional)';

  @override
  String get tcPlaceTitle => 'Where is it played?';

  @override
  String get tcGroundTitle => 'Ground';

  @override
  String get tcGroundPhoto => 'Ground photo (optional)';

  @override
  String get tcOrganizerTitle => 'Organizer';

  @override
  String get tcOrganizerName => 'Organizer name';

  @override
  String get tcOrganization => 'Club or organization (optional)';

  @override
  String get tcOrganizationHint => 'For example Rangpur Sports Club';

  @override
  String get tcContactPhone => 'Contact phone';

  @override
  String get tcContactNote => 'Teams will see this number.';

  @override
  String get tnDates => 'Dates';

  @override
  String get tnPlace => 'Place';

  @override
  String get tnTeams => 'Teams';

  @override
  String get tnFee => 'Entry fee';

  @override
  String get tnFree => 'Free';

  @override
  String get tnPrizes => 'Prizes';

  @override
  String get tnRegistration => 'Team registration';

  @override
  String get tnRegisterBy => 'Register by';

  @override
  String get tnOrganizedBy => 'Organized by';

  @override
  String get tnContact => 'Contact';

  @override
  String get tnAbout => 'About';

  @override
  String get tnMatches => 'Matches';

  @override
  String get tnNotFoundTitle => 'Tournament not found';

  @override
  String get tnNotFoundBody => 'It may be private, or not saved on this phone.';

  @override
  String get tmEmptyTitle => 'No tournaments yet';

  @override
  String get tmEmptyBody => 'Tournaments you create will appear here.';

  @override
  String tcMinutes(int minutes) => '${formats.number(minutes)} minutes';

  @override
  String tnTeamsCount(int count) =>
      count == 1 ? '1 team' : '${formats.number(count)} teams';

  @override
  String tnSquadSize(int min, int max) =>
      '${formats.number(min)} to ${formats.number(max)} players';

  @override
  String tnCricketLine(String label, int overs) =>
      '$label, ${formats.number(overs)} overs';

  @override
  String tnAgeRange(int? min, int? max) {
    if (min != null && max != null) {
      return 'Age ${formats.number(min)} to ${formats.number(max)}';
    }
    if (min != null) {
      return 'Age ${formats.number(min)} and above';
    }
    if (max != null) {
      return 'Up to age ${formats.number(max)}';
    }
    return 'Open to all ages';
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
        return 'Man of the tournament';
      case TournamentAward.bestPlayer:
        return 'Best player';
      case TournamentAward.topScorer:
        return 'Top goalscorer';
      case TournamentAward.bestGoalkeeper:
        return 'Best goalkeeper';
      case TournamentAward.topBatsman:
        return 'Best batsman';
      case TournamentAward.topBowler:
        return 'Best bowler';
    }
  }

  @override
  String tnStatus(TournamentStatus status) {
    switch (status) {
      case TournamentStatus.draft:
        return 'Draft';
      case TournamentStatus.pendingApproval:
        return 'Waiting for review';
      case TournamentStatus.published:
        return 'Published';
      case TournamentStatus.registrationOpen:
        return 'Registration open';
      case TournamentStatus.registrationClosed:
        return 'Registration closed';
      case TournamentStatus.ongoing:
        return 'Ongoing';
      case TournamentStatus.completed:
        return 'Completed';
      case TournamentStatus.cancelled:
        return 'Cancelled';
    }
  }

  @override
  String authCodeSentTo(String phone) => 'We sent a 6-digit code to $phone.';

  @override
  String authResendIn(int seconds) => 'Resend code in ${seconds}s';

  @override
  String permission(Permission permission) {
    switch (permission) {
      case Permission.createTournament:
        return 'Create a tournament';
      case Permission.registerTeam:
        return 'Register a team';
      case Permission.createPost:
        return 'Post in the community';
      case Permission.reportContent:
        return 'Report content or a user';
      case Permission.editOwnProfile:
        return 'Edit own profile';
      case Permission.editTournament:
        return 'Edit tournament details';
      case Permission.manageRegistrations:
        return 'Approve or reject teams';
      case Permission.manageFixtures:
        return 'Create and change fixtures';
      case Permission.enterScore:
        return 'Enter live score and results';
      case Permission.manageSquad:
        return 'Edit a team squad';
      case Permission.sendAnnouncement:
        return 'Send announcements';
      case Permission.viewFinance:
        return 'View tournament finance';
      case Permission.manageFinance:
        return 'Edit tournament finance';
      case Permission.resolveProtest:
        return 'Decide protests';
      case Permission.disqualifyTeam:
        return 'Disqualify a team';
      case Permission.assignScorer:
        return 'Assign scorers';
      case Permission.approveTournament:
        return 'Approve tournaments';
      case Permission.verifyOrganizer:
        return 'Verify organizers';
      case Permission.moderateContent:
        return 'Moderate content';
      case Permission.viewAnalytics:
        return 'View analytics';
      case Permission.suspendAccount:
        return 'Suspend accounts';
      case Permission.viewAuditLogs:
        return 'View audit logs';
      case Permission.manageAdmins:
        return 'Manage admins';
      case Permission.managePayments:
        return 'Manage payments';
    }
  }

  @override
  String accountRole(AccountRole role) {
    switch (role) {
      case AccountRole.member:
        return 'Member';
      case AccountRole.moderator:
        return 'Moderator';
      case AccountRole.superAdmin:
        return 'Super Admin';
    }
  }

  @override
  String audience(Audience audience) {
    switch (audience) {
      case Audience.everyone:
        return 'Everyone';
      case Audience.teammates:
        return 'My teams only';
      case Audience.nobody:
        return 'Only me';
    }
  }

  @override
  String validation(ValidationIssue issue) {
    switch (issue) {
      case ValidationIssue.phoneRequired:
        return 'Enter a mobile number.';
      case ValidationIssue.phoneInvalid:
        return 'Enter a valid Bangladesh mobile number, like 01712345678.';
      case ValidationIssue.nameTooShort:
        return 'Name is too short.';
      case ValidationIssue.nameTooLong:
        return 'Name is too long (maximum 60 letters).';
      case ValidationIssue.nameInvalidChars:
        return 'Name can only have letters, spaces, dot, dash and apostrophe.';
      case ValidationIssue.titleTooShort:
        return 'Title is too short.';
      case ValidationIssue.titleTooLong:
        return 'Title is too long (maximum 80 characters).';
      case ValidationIssue.titleNeedsLetters:
        return 'Title needs letters or numbers.';
      case ValidationIssue.amountRequired:
        return 'Enter an amount.';
      case ValidationIssue.amountInvalid:
        return 'Enter a whole amount in taka (0 to 10,000,000).';
      case ValidationIssue.mapsLinkInvalid:
        return 'Paste a link from Google Maps (https://maps.app.goo.gl/... or https://www.google.com/maps/...).';
      case ValidationIssue.dateRequired:
        return 'Choose a date.';
      case ValidationIssue.startInPast:
        return 'The start date cannot be in the past.';
      case ValidationIssue.endBeforeStart:
        return 'The end date cannot be before the start date.';
      case ValidationIssue.deadlineInvalid:
        return 'The deadline must be today or later, and not after the start date.';
      case ValidationIssue.rulesTooShort:
        return 'Write the rules in a few words (at least 10 letters).';
      case ValidationIssue.rulesTooLong:
        return 'Rules are too long (maximum 1000 characters).';
      case ValidationIssue.ageInvalid:
        return 'Enter an age from 3 to 80.';
      case ValidationIssue.ageRangeInvalid:
        return 'The youngest age cannot be above the oldest age.';
      case ValidationIssue.locationRequired:
        return 'Choose at least the division.';
      case ValidationIssue.squadRangeInvalid:
        return 'The fewest players must be at least 1 and not above the most (maximum 30).';
      case ValidationIssue.organizationTooLong:
        return 'The name is too long (maximum 80 characters).';
    }
  }

  @override
  String get tsDraft => 'Draft';
  @override
  String get tsPendingApproval => 'Pending approval';
  @override
  String get tsPublished => 'Published';
  @override
  String get tsRegistrationOpen => 'Registration open';
  @override
  String get tsRegistrationClosed => 'Registration closed';
  @override
  String get tsOngoing => 'Ongoing';
  @override
  String get tsCompleted => 'Completed';
  @override
  String get tsCancelled => 'Cancelled';
  @override
  String get tsRegistrationStep => 'Registration';
  @override
  String get tsActionSubmit => 'Submit for approval';
  @override
  String get tsActionWithdraw => 'Withdraw request';
  @override
  String get tsActionApprove => 'Approve and publish';
  @override
  String get tsActionReject => 'Send back to draft';
  @override
  String get tsActionOpenRegistration => 'Open registration';
  @override
  String get tsActionCloseRegistration => 'Close registration';
  @override
  String get tsActionReopenRegistration => 'Reopen registration';
  @override
  String get tsActionStart => 'Start tournament';
  @override
  String get tsActionComplete => 'Finish tournament';
  @override
  String get tsActionCancel => 'Cancel tournament';
  @override
  String get tsHintSubmit => 'An admin will review it before it is published.';
  @override
  String get tsHintWithdraw => 'It goes back to draft and you can edit it.';
  @override
  String get tsHintApprove => 'Everyone will be able to see it.';
  @override
  String get tsHintReject => 'The organizer gets it back to fix.';
  @override
  String get tsHintOpenRegistration => 'Teams will be able to register.';
  @override
  String get tsHintCloseRegistration => 'No new teams can register.';
  @override
  String get tsHintReopenRegistration => 'Teams can register again.';
  @override
  String get tsHintStart =>
      'Fixtures and live scores start. Registration cannot be reopened.';
  @override
  String get tsHintComplete => 'The tournament ends and the results are kept.';
  @override
  String get tsHintCancel => 'This cannot be undone.';
  @override
  String get tsConfirmBody => 'Are you sure?';
  @override
  String get tsConfirmYes => 'Yes, continue';
  @override
  String get tsReasonLabel => 'Reason';
  @override
  String get tsReasonHint => 'Write at least 10 letters';
  @override
  String get tsReasonTooShort => 'Write at least 10 letters.';
  @override
  String get tsManageTitle => 'Manage status';
  @override
  String get tsHistoryTitle => 'Status history';
  @override
  String get tsHistoryEmpty => 'No changes yet.';
  @override
  String get tsChangeSaved => 'Status updated.';
  @override
  String get tsChangeQueued =>
      'Saved. It will reach the server when you are online.';
  @override
  String get tsChangeRefused => 'The server did not accept this change.';
  @override
  String get tsDenied => 'You are not allowed to do this.';
  @override
  String get tsIllegal => 'This change is not possible now.';
  @override
  String get tsNoActions => 'No actions available.';
  @override
  String get tsCancelledBanner => 'This tournament was cancelled.';
  @override
  String tsByWho(String name) => 'by $name';
  @override
  String tsFromTo(String from, String to) => '$from to $to';

  @override
  String get srTitle =>
      'Search';
  @override
  String get srPlaceholder =>
      'Search tournaments, teams, villages or grounds';
  @override
  String get srPlaceholderHint =>
      'Find sports tournaments near your area';
  @override
  String get srTournaments =>
      'Tournaments';
  @override
  String get srTeams =>
      'Teams';
  @override
  String get srFilters =>
      'Filters';
  @override
  String get srApply =>
      'Apply';
  @override
  String get srClearAll =>
      'Clear all';
  @override
  String get srClearSearch =>
      'Clear search';
  @override
  String get srSport =>
      'Sport';
  @override
  String get srFootball =>
      'Football';
  @override
  String get srCricket =>
      'Cricket';
  @override
  String get srStatus =>
      'Status';
  @override
  String get srUpcoming =>
      'Upcoming';
  @override
  String get srOngoing =>
      'Ongoing';
  @override
  String get srCompleted =>
      'Completed';
  @override
  String get srEntryFee =>
      'Entry fee';
  @override
  String get srAll =>
      'All';
  @override
  String get srFree =>
      'Free';
  @override
  String get srPaid =>
      'Paid';
  @override
  String get srFormat =>
      'Tournament type';
  @override
  String get srFormatKnockout =>
      'Knockout';
  @override
  String get srFormatLeague =>
      'League';
  @override
  String get srFormatGroup =>
      'Group stage';
  @override
  String get srFormatGroupKnockout =>
      'Group + Knockout';
  @override
  String get srFormatDouble =>
      'Double elimination';
  @override
  String get srFormatOther =>
      'Other';
  @override
  String get srPrize =>
      'Prize';
  @override
  String get srPrizeAny =>
      'Any';
  @override
  String get srPrizeAvailable =>
      'Prize available';
  @override
  String get srPrizeNone =>
      'No prize specified';
  @override
  String get srMinPrize =>
      'Minimum amount';
  @override
  String get srMaxPrize =>
      'Maximum amount';
  @override
  String get srPrizeRangeInvalid =>
      'Minimum amount cannot be more than maximum.';
  @override
  String get srPrizeConflict =>
      'Amounts cannot be used with "No prize specified".';
  @override
  String get srDate =>
      'Date';
  @override
  String get srStartDate =>
      'Start date';
  @override
  String get srEndDate =>
      'End date';
  @override
  String get srPickDate =>
      'Select date';
  @override
  String get srDateRangeInvalid =>
      'End date cannot be before start date.';
  @override
  String get srLocation =>
      'Location';
  @override
  String get srDivision =>
      'Division';
  @override
  String get srDistrict =>
      'District';
  @override
  String get srUpazila =>
      'Upazila';
  @override
  String get srUnion =>
      'Union';
  @override
  String get srVillage =>
      'Village';
  @override
  String get srSelect =>
      'Select';
  @override
  String get srSelectParentFirst =>
      'Select the area above first';
  @override
  String get srFilterOptions =>
      'Filter the list';
  @override
  String get srNoOptions =>
      'Nothing found';
  @override
  String get srNoResults =>
      'No results found. Try another name or area.';
  @override
  String get srErrorServer =>
      'Something went wrong. Please try again.';
  @override
  String get srErrorNetwork =>
      'Could not reach the server.';
  @override
  String get srRetry =>
      'Try again';
  @override
  String get srOfflineBanner =>
      'You are offline. Showing only results saved on this phone.';
  @override
  String get srLoadMoreFailed =>
      'Could not load more.';
  @override
  String srFiltersWithCount(String n) =>
      'Filters ($n)';
  @override
  String srFeeAmount(String a) =>
      'Fee Tk $a';
  @override
  String srPrizeAmount(String a) =>
      'Prize Tk $a';
  @override
  String srPrizeFrom(String a) =>
      'From Tk $a';
  @override
  String srPrizeUpTo(String a) =>
      'Up to Tk $a';
  @override
  String srDateFrom(String d) =>
      'From $d';
  @override
  String srDateUntil(String d) =>
      'Until $d';
  @override
  String srRemoveFilter(String label) =>
      'Remove filter $label';

  @override
  String get trWizardTitle =>
      'Register your team';
  @override
  String get trStepTournament =>
      'Tournament';
  @override
  String get trStepTeam =>
      'Team';
  @override
  String get trStepPlayers =>
      'Players';
  @override
  String get trStepReview =>
      'Review';
  @override
  String get trStepSubmit =>
      'Submit';
  @override
  String get trBack =>
      'Back';
  @override
  String get trNext =>
      'Next';
  @override
  String get trAcceptRules =>
      'I have read the tournament details and agree to follow them.';
  @override
  String get trTournamentUnavailable =>
      'Tournament details are not available. Connect to the internet and try again.';
  @override
  String get trClosed =>
      'Registration is closed.';
  @override
  String get trFullWaitlist =>
      'All places are taken. You will join the waiting list.';
  @override
  String get trChooseTeam =>
      'Choose a team';
  @override
  String get trNewTeam =>
      'New team';
  @override
  String get trTeamName =>
      'Team name';
  @override
  String get trTeamNameHint =>
      'For example Rangpur Tigers';
  @override
  String get trTeamNameInvalid =>
      'Team name needs 3 to 40 characters with letters.';
  @override
  String get trTeamLogo =>
      'Team logo';
  @override
  String get trLogoAdd =>
      'Add logo';
  @override
  String get trLogoChange =>
      'Change logo';
  @override
  String get trLogoRequired =>
      'Add a team logo.';
  @override
  String get trPhotoTooBig =>
      'That photo is too big. Choose a smaller one.';
  @override
  String get trTeamAbout =>
      'About the team (optional)';
  @override
  String get trTeamAboutHint =>
      'A few words about your team';
  @override
  String get trTeamArea =>
      'Team area';
  @override
  String get trContactPhone =>
      'Contact number';
  @override
  String get trContactNote =>
      'Only the organizer sees this number.';
  @override
  String get trSaveTeam =>
      'Save team';
  @override
  String get trTeamSaved =>
      'Team saved.';
  @override
  String get trCreateTeam =>
      'Create team';
  @override
  String get trNoTeams =>
      'You have no teams yet.';
  @override
  String get trTeamLimitReached =>
      'You can keep at most 5 teams.';
  @override
  String get trDeleteTeam =>
      'Delete team';
  @override
  String get trDeleteTeamBody =>
      'This removes the saved team from your list.';
  @override
  String get trAddPlayer =>
      'Add player';
  @override
  String get trEditPlayer =>
      'Edit player';
  @override
  String get trRemovePlayer =>
      'Remove player';
  @override
  String get trPlayerName =>
      'Player name';
  @override
  String get trJersey =>
      'Jersey number';
  @override
  String get trPosition =>
      'Position';
  @override
  String get trMakeCaptain =>
      'Make captain';
  @override
  String get trCaptainChip =>
      'Captain';
  @override
  String get trNeedCaptain =>
      'Choose one captain.';
  @override
  String get trJerseyTaken =>
      'This jersey number is already used.';
  @override
  String get trJerseyInvalid =>
      'Use a number from 0 to 99.';
  @override
  String get trShowPhotos =>
      'Show player photos to everyone';
  @override
  String get trShowPhotosHint =>
      'If off, only you and the organizer see them.';
  @override
  String get trPosGk =>
      'Goalkeeper';
  @override
  String get trPosDf =>
      'Defender';
  @override
  String get trPosMf =>
      'Midfielder';
  @override
  String get trPosFw =>
      'Forward';
  @override
  String get trPosBat =>
      'Batter';
  @override
  String get trPosBowl =>
      'Bowler';
  @override
  String get trPosAll =>
      'All-rounder';
  @override
  String get trPosWk =>
      'Wicketkeeper';
  @override
  String get trPlayersChangeNote =>
      'You can change players until the tournament starts.';
  @override
  String get trPlayersSaved =>
      'Players saved.';
  @override
  String get trReviewTitle =>
      'Check your details';
  @override
  String get trFeeTitle =>
      'Registration fee';
  @override
  String get trFeeFree =>
      'Free';
  @override
  String get trFeeNote =>
      'Pay the organizer directly. Online payment is not available yet.';
  @override
  String get trSubmit =>
      'Submit registration';
  @override
  String get trSubmitNote =>
      'The organizer will review your team.';
  @override
  String get trSubmitted =>
      'Registration sent. Waiting for the organizer.';
  @override
  String get trSubmittedOffline =>
      'Saved. It will be sent when you are online.';
  @override
  String get trOpenMyRegistrations =>
      'My registrations';
  @override
  String get trDraftSaved =>
      'Draft saved on this phone.';
  @override
  String get trLeaveTitle =>
      'Leave registration?';
  @override
  String get trLeaveBody =>
      'Your draft stays on this phone.';
  @override
  String get trLeave =>
      'Leave';
  @override
  String get trStay =>
      'Stay';
  @override
  String get trAlreadyRegistered =>
      'This team is already registered.';
  @override
  String get trNameTaken =>
      'A team with this name is already in this tournament.';
  @override
  String get trTooManyRegistrations =>
      'You have too many open registrations.';
  @override
  String get trStatusPending =>
      'Pending review';
  @override
  String get trStatusApproved =>
      'Approved';
  @override
  String get trStatusRejected =>
      'Rejected';
  @override
  String get trStatusWaitlisted =>
      'Waiting list';
  @override
  String get trStatusWithdrawn =>
      'Withdrawn';
  @override
  String get trStatusSending =>
      'Sending...';
  @override
  String get trStatusNotAccepted =>
      'Not accepted';
  @override
  String get trRejectionReason =>
      'Reason from the organizer';
  @override
  String get trNoRegistrations =>
      'No registrations yet.';
  @override
  String get trWithdraw =>
      'Withdraw team';
  @override
  String get trWithdrawBody =>
      'Your place will be given up.';
  @override
  String get trTabPending =>
      'Pending';
  @override
  String get trTabApproved =>
      'Approved';
  @override
  String get trTabWaiting =>
      'Waiting';
  @override
  String get trTabRejected =>
      'Rejected';
  @override
  String get trApprove =>
      'Approve';
  @override
  String get trReject =>
      'Reject';
  @override
  String get trMoveToWaiting =>
      'Waiting list';
  @override
  String get trViewTeam =>
      'View';
  @override
  String get trRejectTitle =>
      'Reject this team?';
  @override
  String get trRejectReasonHint =>
      'Tell the team why (at least 10 letters)';
  @override
  String get trReasonTooShort =>
      'Write at least 10 letters.';
  @override
  String get trNoSlot =>
      'All places are taken. Put this team on the waiting list or make room first.';
  @override
  String get trSlotFreeHint =>
      'A place is free. You can approve a waiting team.';
  @override
  String get trDecisionSaved =>
      'Decision saved.';
  @override
  String get trDecisionRefused =>
      'The server did not accept this decision.';
  @override
  String get trNoApplications =>
      'No teams here yet.';
  @override
  String get trSearchTeams =>
      'Search teams...';
  @override
  String get trApplicationHistory =>
      'History';
  @override
  String get trDenied =>
      'You are not allowed to do this.';
  @override
  String get trRegisteredTeams =>
      'Registered teams';
  @override
  String get trAbout =>
      'About';
  @override
  String get trSquad =>
      'Squad';
  @override
  String get trTeamNotFound =>
      'This team was not found.';
  @override
  String get trNotYourTeam =>
      'Only the owner can change this team.';
  @override
  String get trAboutTooLong =>
      'The text is too long (at most 200 letters).';
  @override
  String get trErrorGeneric =>
      'Something went wrong. Please try again.';
  @override
  String get trSignInFirst =>
      'Please sign in first.';
  @override
  String get trRateLimited =>
      'Too many tries. Please wait a while.';
  @override
  String get trTeamInUse =>
      'This team has an open registration.';
  @override
  String get trEditLocked =>
      'Players cannot be changed now.';
  @override
  String get trRegistrationNotFound =>
      'Registration not found.';
  @override
  String get trCancel =>
      'Cancel';
  @override
  String get trSport =>
      'Sport';
  @override
  String get trFootball =>
      'Football';
  @override
  String get trCricket =>
      'Cricket';
  @override
  String get trMyTeamsTitle =>
      'My teams';
  @override
  String get trEditTeam =>
      'Edit team';
  @override
  String get trApplicationsTitle =>
      'Team applications';
  @override
  String get trPlayerPhoto =>
      'Player photo (optional)';
  @override
  String get trRemovePhoto =>
      'Remove photo';
  @override
  String get trSavePlayer =>
      'Save player';
  @override
  String get trPhotoLimit =>
      'You can add at most 15 player photos.';
  @override
  String get trTournamentDates =>
      'Dates';
  @override
  String get trTournamentLocation =>
      'Location';
  @override
  String get trDeadline =>
      'Deadline';
  @override
  String get trTeamLimit =>
      'Team limit';
  @override
  String get trEventSubmitted =>
      'Registration sent';
  @override
  String get trEventPlayersChanged =>
      'Players changed';
  @override
  String get trEventTeamChanged =>
      'Team details changed';
  @override
  String trPlayersCount(int n, int min, int max) =>
      'Players: $n (needs $min to $max)';
  @override
  String trPlayersTooFew(int min) =>
      'Add at least $min players.';
  @override
  String trPlayersTooMany(int max) =>
      'You can add at most $max players.';
  @override
  String trSlots(int approved, int limit) =>
      '$approved / $limit teams';
  @override
  String trCaptainLabel(String name) =>
      'Captain: $name';
  @override
  String trPlayersLabel(int n) =>
      '$n players';
  @override
  String trFeeTaka(int n) =>
      'Fee: Tk $n';
  @override
  String trPlacesLeft(int n) =>
      '$n places left';
  @override
  String trPlayersRange(int min, int max) =>
      '$min to $max players';
  @override
  String get trNoPending =>
      'No teams are waiting for review.';
  @override
  String get trNoApproved =>
      'No approved teams yet.';
  @override
  String get trNoWaiting =>
      'The waiting list is empty.';
  @override
  String get trNoRejected =>
      'No rejected teams.';

  @override
  String get ptTitle =>
      'Points table';
  @override
  String get ptColPos =>
      '#';
  @override
  String get ptColTeam =>
      'Team';
  @override
  String get ptColMp =>
      'MP';
  @override
  String get ptColW =>
      'W';
  @override
  String get ptColD =>
      'D';
  @override
  String get ptColL =>
      'L';
  @override
  String get ptColGf =>
      'GF';
  @override
  String get ptColGa =>
      'GA';
  @override
  String get ptColGd =>
      'GD';
  @override
  String get ptColPts =>
      'Pts';
  @override
  String get ptColWin =>
      'Win %';
  @override
  String get ptRulesNote =>
      '3 points for a win, 1 for a draw, 0 for a loss. Teams are ranked by points, then goal difference (GD), then goals for (GF).';
  @override
  String get ptTiedNote =>
      'A "=" after the position means the teams are equal on points, goal difference and goals for.';
  @override
  String get ptNoTeamsTitle =>
      'No approved teams yet';
  @override
  String get ptNoTeamsBody =>
      'Teams appear here after the organizer approves them.';
  @override
  String get ptNoTeamsInGroup =>
      'No teams in this group.';
  @override
  String get ptNoGroup =>
      'Teams without a group';
  @override
  String get ptNotFound =>
      'This tournament was not found.';
  @override
  String get ptNotFootball =>
      'Cricket tournaments use a different table (with net run rate).';
  @override
  String get ptFormatNoTable =>
      'This tournament format has no points table. See the fixtures for the bracket.';
  @override
  String get ptLoadError =>
      'The table could not be loaded. Pull down to try again.';
  @override
  String get ptFromCache =>
      'Showing saved data. It updates when you are online.';
  @override
  String ptMatchesCounted(int count) =>
      '$count ${count == 1 ? 'match' : 'matches'} counted.';
  @override
  String ptSkippedNote(int count) =>
      '$count completed ${count == 1 ? 'match was' : 'matches were'} not counted (a score or team is missing).';
  @override
  String ptRowSemantics(int position, String team, int points) =>
      'Position $position, $team, $points points';

  @override
  String get svNotConnected =>
      'This service is not connected yet. It works after the server is set up.';
  @override
  String get svNotConnectedTitle =>
      'Not connected';
  @override
  String get kbTitle =>
      'Bracket';
  @override
  String get kbManageTitle =>
      'Manage bracket';
}
