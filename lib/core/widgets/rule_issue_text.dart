import 'package:flutter/widgets.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../location/area_location.dart';
import '../security/input_validators.dart';
import '../team/registration_rules.dart';

/// Message for a broken rule. [raw] is the typed text (for phone and names).
String ruleIssueText(
  BuildContext context,
  RuleIssue issue, {
  String? raw,
  int min = 0,
  int max = RegistrationRules.hardMaxPlayers,
}) {
  final s = context.s;
  switch (issue) {
    case RuleIssue.teamName:
      return s.trTeamNameInvalid;
    case RuleIssue.description:
      return s.trAboutTooLong;
    case RuleIssue.logo:
      return s.trLogoRequired;
    case RuleIssue.phone:
      final v = InputValidators.validatePhone(raw);
      return v != null ? s.validation(v) : s.trErrorGeneric;
    case RuleIssue.playerName:
      final v = InputValidators.validatePersonName(raw);
      return v != null ? s.validation(v) : s.trErrorGeneric;
    case RuleIssue.jerseyRange:
      return s.trJerseyInvalid;
    case RuleIssue.jerseyTaken:
      return s.trJerseyTaken;
    case RuleIssue.position:
      return s.trErrorGeneric;
    case RuleIssue.noCaptain:
    case RuleIssue.manyCaptains:
      return s.trNeedCaptain;
    case RuleIssue.tooFew:
      return s.trPlayersTooFew(min);
    case RuleIssue.tooMany:
      return s.trPlayersTooMany(max);
    case RuleIssue.hardLimit:
      return s.trPlayersTooMany(RegistrationRules.hardMaxPlayers);
  }
}

/// Message for an error thrown by a repository.
String registrationErrorText(
  BuildContext context,
  RegistrationException e, {
  int min = 0,
  int max = RegistrationRules.hardMaxPlayers,
}) {
  final s = context.s;
  switch (e.kind) {
    case RegistrationErrorKind.closed:
      return s.trClosed;
    case RegistrationErrorKind.tournamentUnavailable:
      return s.trTournamentUnavailable;
    case RegistrationErrorKind.duplicateName:
      return s.trNameTaken;
    case RegistrationErrorKind.alreadyRegistered:
      return s.trAlreadyRegistered;
    case RegistrationErrorKind.tooManyTeams:
      return s.trTeamLimitReached;
    case RegistrationErrorKind.tooManyRegistrations:
      return s.trTooManyRegistrations;
    case RegistrationErrorKind.notAllowed:
      return s.trDenied;
    case RegistrationErrorKind.notSignedIn:
      return s.trSignInFirst;
    case RegistrationErrorKind.invalid:
      final i = e.issue;
      return i == null ? s.trErrorGeneric : ruleIssueText(context, i, min: min, max: max);
    case RegistrationErrorKind.noFreePlace:
      return s.trNoSlot;
    case RegistrationErrorKind.reasonRequired:
      return s.trReasonTooShort;
    case RegistrationErrorKind.editLocked:
      return s.trEditLocked;
    case RegistrationErrorKind.rateLimited:
      return s.trRateLimited;
    case RegistrationErrorKind.teamInUse:
      return s.trTeamInUse;
    case RegistrationErrorKind.notFound:
      return s.trRegistrationNotFound;
    case RegistrationErrorKind.illegalStep:
      return s.trErrorGeneric;
  }
}

/// Area text in the app language.
String areaSummaryText(BuildContext context, AreaLocation? area) {
  if (area == null || area.isEmpty) return '';
  final bangla = Localizations.localeOf(context).languageCode == 'bn';
  return area.summary(bangla ? AppLanguage.bangla : AppLanguage.english);
}
