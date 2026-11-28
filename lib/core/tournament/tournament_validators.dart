import '../location/area_location.dart';
import '../security/input_validators.dart';
import '../security/validation_issue.dart';

/// Checks for the Create Tournament form. Each returns what is wrong, or null when the
/// value is fine. The screens turn the answer into text with `AppStrings.validation`.
///
/// The server must repeat these checks (see supabase/migrations/0003_tournaments.sql).
class TournamentValidators {
  const TournamentValidators._();

  static const int maxRulesLength = 1000;
  static const int maxDescriptionLength = 500;
  static const int maxOrganizationLength = 80;
  static const int minAge = 3;
  static const int maxAge = 80;
  static const int maxSquadSize = 30;

  static ValidationIssue? name(String? value) =>
      InputValidators.validateTournamentTitle(value);

  /// [today] is the first day that may be chosen.
  static ValidationIssue? startDate(DateTime? value, {required DateTime today}) {
    if (value == null) {
      return ValidationIssue.dateRequired;
    }
    if (value.isBefore(today)) {
      return ValidationIssue.startInPast;
    }
    return null;
  }

  static ValidationIssue? endDate(DateTime? value, {required DateTime? start}) {
    if (value == null) {
      return ValidationIssue.dateRequired;
    }
    if (start != null && value.isBefore(start)) {
      return ValidationIssue.endBeforeStart;
    }
    return null;
  }

  /// Optional. When given it must be today or later, and not after the first day.
  static ValidationIssue? registrationDeadline(
    DateTime? value, {
    required DateTime? start,
    required DateTime today,
  }) {
    if (value == null) {
      return null;
    }
    if (value.isBefore(today) || (start != null && value.isAfter(start))) {
      return ValidationIssue.deadlineInvalid;
    }
    return null;
  }

  static ValidationIssue? rules(String? value) {
    final String text = InputValidators.sanitizeText(
      value ?? '',
      maxLength: maxRulesLength + 1,
    );
    if (text.length < 10) {
      return ValidationIssue.rulesTooShort;
    }
    if (text.length > maxRulesLength) {
      return ValidationIssue.rulesTooLong;
    }
    return null;
  }

  /// Optional money field: empty is fine, otherwise a whole amount in taka.
  static ValidationIssue? optionalAmount(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return InputValidators.parseAmountBdt(value) == null
        ? ValidationIssue.amountInvalid
        : null;
  }

  /// Reads an optional money field. Empty gives null.
  static int? readAmount(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return InputValidators.parseAmountBdt(value);
  }

  /// Optional age: empty is fine, otherwise a whole number from 3 to 80.
  static ValidationIssue? optionalAge(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final int? age = readAge(value);
    return age == null ? ValidationIssue.ageInvalid : null;
  }

  static int? readAge(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final String cleaned = InputValidators.toAsciiDigits(value).trim();
    if (!RegExp(r'^\d{1,2}$').hasMatch(cleaned)) {
      return null;
    }
    final int age = int.parse(cleaned);
    return age < minAge || age > maxAge ? null : age;
  }

  static ValidationIssue? ageRange(int? min, int? max) {
    if (min != null && max != null && min > max) {
      return ValidationIssue.ageRangeInvalid;
    }
    return null;
  }

  static ValidationIssue? squadRange(int min, int max) {
    if (min < 1 || max < min || max > maxSquadSize) {
      return ValidationIssue.squadRangeInvalid;
    }
    return null;
  }

  static ValidationIssue? organizationName(String? value) {
    final String text = InputValidators.sanitizeText(value ?? '', maxLength: 200);
    return text.length > maxOrganizationLength
        ? ValidationIssue.organizationTooLong
        : null;
  }

  /// A tournament needs at least a division. The rest of the place is optional.
  static ValidationIssue? area(AreaLocation? value) =>
      value?.division == null ? ValidationIssue.locationRequired : null;
}
