import 'package:flutter/widgets.dart';

import '../../domain/home_repository.dart';
import '../../domain/location.dart';
import '../../domain/match_summary.dart';
import '../../domain/sport.dart';
import '../../domain/tournament.dart';
import 'home_format.dart';

/// All user-facing Home Page text in Bangla and English.
///
/// The language follows `Localizations.localeOf(context)` (`bn` => Bangla,
/// anything else => English), so it switches with the app's locale. Because the
/// host project's localization setup could not be inspected, strings live here
/// in one place; to move them into the project's ARB/gen-l10n files, keep the
/// same getter names and have this class delegate to the generated class.
class HomeStrings {
  const HomeStrings._(this.isBangla);

  static const HomeStrings english = HomeStrings._(false);
  static const HomeStrings bangla = HomeStrings._(true);

  static HomeStrings of(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'bn' ? bangla : english;

  final bool isBangla;

  String _t(String en, String bn) => isBangla ? bn : en;

  // Header
  String get welcome => _t('Welcome', 'স্বাগতম');
  String get guestSubtitle => _t(
        'Find tournaments and matches near you',
        'আপনার আশপাশের টুর্নামেন্ট ও ম্যাচ খুঁজুন',
      );
  String get profile => _t('Profile', 'প্রোফাইল');
  String get notifications => _t('Notifications', 'নোটিফিকেশন');

  // Location
  String get locationLabel => _t('Location', 'এলাকা');
  String get selectLocation => _t('Choose location', 'এলাকা নির্বাচন করুন');
  String get notSetInProfile =>
      _t('Not set in your profile', 'প্রোফাইলে সেট করা নেই');
  String get showAllBangladesh => _t('Show All Bangladesh', 'পুরো বাংলাদেশ দেখুন');
  String get setLocation => _t('Set my location', 'আমার এলাকা সেট করুন');

  String scopeLabel(LocationScope scope) {
    switch (scope) {
      case LocationScope.nearby:
        return _t('Nearby', 'আমার আশপাশে');
      case LocationScope.union:
        return _t('My Union', 'আমার ইউনিয়ন');
      case LocationScope.upazila:
        return _t('Upazila', 'উপজেলা');
      case LocationScope.district:
        return _t('District', 'জেলা');
      case LocationScope.country:
        return _t('All Bangladesh', 'পুরো বাংলাদেশ');
    }
  }

  String scopeDescription(LocationScope scope) {
    switch (scope) {
      case LocationScope.nearby:
        return _t(
          'Based on the location saved in your profile',
          'আপনার প্রোফাইলে সংরক্ষিত এলাকার ভিত্তিতে',
        );
      case LocationScope.union:
        return _t('Your profile union', 'আপনার প্রোফাইলের ইউনিয়ন');
      case LocationScope.upazila:
        return _t('Your profile upazila', 'আপনার প্রোফাইলের উপজেলা');
      case LocationScope.district:
        return _t('Your profile district', 'আপনার প্রোফাইলের জেলা');
      case LocationScope.country:
        return _t('Tournaments across the country', 'সারা দেশের টুর্নামেন্ট');
    }
  }

  String locationNotSet(LocationScope scope) => _t(
        'Your profile has no location for “${scopeLabel(scope)}”, so '
            'tournaments cannot be matched to it.',
        'আপনার প্রোফাইলে “${scopeLabel(scope)}” এর তথ্য নেই, তাই '
            'টুর্নামেন্ট মেলানো যাচ্ছে না।',
      );

  // Sports
  String sportFilterLabel(SportFilter filter) {
    switch (filter) {
      case SportFilter.all:
        return _t('All', 'সব');
      case SportFilter.football:
        return _t('Football', 'ফুটবল');
      case SportFilter.cricket:
        return _t('Cricket', 'ক্রিকেট');
    }
  }

  String sportName(Sport sport) => sportFilterLabel(
        sport == Sport.football ? SportFilter.football : SportFilter.cricket,
      );

  // Section titles
  String get featuredTournament =>
      _t('Featured Tournament', 'ফিচার্ড টুর্নামেন্ট');
  String get todayMatches => _t("Today's Matches", 'আজকের ম্যাচ');
  String get tomorrowMatches => _t("Tomorrow's Matches", 'আগামীকালের ম্যাচ');
  String get nearbyTournaments => _t('Nearby Tournaments', 'আশপাশের টুর্নামেন্ট');
  String get newTournaments => _t('New Tournaments', 'নতুন টুর্নামেন্ট');
  String get upcomingTournaments =>
      _t('Upcoming Tournaments', 'আসন্ন টুর্নামেন্ট');
  String get popularTournaments =>
      _t('Popular Tournaments', 'জনপ্রিয় টুর্নামেন্ট');
  String get viewAll => _t('View All', 'সব দেখুন');
  String get viewDetails => _t('View Details', 'বিস্তারিত দেখুন');

  /// Title of the location-driven section for the resolved scope.
  String locationSectionTitle(ResolvedLocation location) {
    if (location.scope == LocationScope.nearby) return nearbyTournaments;
    if (location.isNationwide) {
      return _t('Tournaments in Bangladesh', 'বাংলাদেশের টুর্নামেন্ট');
    }
    final name = location.area?.name;
    if (name == null) return scopeLabel(location.scope);
    return _t('Tournaments in $name', '$name-এর টুর্নামেন্ট');
  }

  // Empty states
  String get noMatchesToday =>
      _t('No matches scheduled today', 'আজ কোনো ম্যাচ নির্ধারিত নেই');
  String get noMatchesTomorrow =>
      _t('No matches scheduled tomorrow', 'আগামীকাল কোনো ম্যাচ নির্ধারিত নেই');
  String get noTournaments => _t(
        'No tournaments found right now',
        'এই মুহূর্তে কোনো টুর্নামেন্ট পাওয়া যায়নি',
      );
  String get noNewTournaments =>
      _t('No new tournaments yet', 'নতুন কোনো টুর্নামেন্ট নেই');
  String get noUpcomingTournaments =>
      _t('No upcoming tournaments', 'আসন্ন কোনো টুর্নামেন্ট নেই');
  String get noPopularTournaments =>
      _t('No popular tournaments yet', 'জনপ্রিয় কোনো টুর্নামেন্ট নেই');

  // Errors
  String get retry => _t('Retry', 'আবার চেষ্টা করুন');
  String get connectionBanner => _t(
        'No internet connection. Some sections could not load.',
        'ইন্টারনেট সংযোগ নেই। কিছু অংশ লোড হয়নি।',
      );

  String errorMessage(HomeFailureKind? kind) {
    switch (kind) {
      case HomeFailureKind.offline:
        return _t(
          'No internet connection. Check your connection and try again.',
          'ইন্টারনেট সংযোগ নেই। সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।',
        );
      case HomeFailureKind.timeout:
        return _t(
          'This is taking too long. Please try again.',
          'সময় বেশি লাগছে। আবার চেষ্টা করুন।',
        );
      case HomeFailureKind.server:
        return _t(
          'Server problem. Please try again shortly.',
          'সার্ভারে সমস্যা হচ্ছে। একটু পরে আবার চেষ্টা করুন।',
        );
      case HomeFailureKind.unknown:
      case null:
        return _t(
          'Something went wrong. Please try again.',
          'কিছু একটা ভুল হয়েছে। আবার চেষ্টা করুন।',
        );
    }
  }

  // Tournament details
  String registrationLabel(RegistrationStatus status) {
    switch (status) {
      case RegistrationStatus.open:
        return _t('Registration Open', 'রেজিস্ট্রেশন চালু');
      case RegistrationStatus.closed:
        return _t('Registration Closed', 'রেজিস্ট্রেশন বন্ধ');
      case RegistrationStatus.notStarted:
        return _t('Registration Not Started', 'রেজিস্ট্রেশন শুরু হয়নি');
      case RegistrationStatus.unknown:
        return '';
    }
  }

  String tournamentStatusLabel(TournamentStatus status) {
    switch (status) {
      case TournamentStatus.upcoming:
        return _t('Upcoming', 'আসন্ন');
      case TournamentStatus.ongoing:
        return _t('Ongoing', 'চলমান');
      case TournamentStatus.completed:
        return _t('Completed', 'সমাপ্ত');
      case TournamentStatus.cancelled:
        return _t('Cancelled', 'বাতিল');
      case TournamentStatus.draft:
      case TournamentStatus.pendingApproval:
      case TournamentStatus.unknown:
        return '';
    }
  }

  String organizer(String name) => _t('Organizer: $name', 'আয়োজক: $name');
  String prize(String text) => _t('Prize: $text', 'পুরস্কার: $text');
  String teamsRegistered(int count) => _t(
        count == 1 ? '1 team' : '$count teams',
        '${HomeFormat.digits(count, bangla: true)} টি দল',
      );
  String rank(int position) => _t(
        'Rank $position',
        'র‍্যাঙ্ক ${HomeFormat.digits(position, bangla: true)}',
      );

  // Matches
  String get versus => _t('vs', 'বনাম');

  String matchStatusLabel(MatchStatus status) {
    switch (status) {
      case MatchStatus.scheduled:
        return _t('Scheduled', 'নির্ধারিত');
      case MatchStatus.live:
        return _t('Live', 'লাইভ');
      case MatchStatus.completed:
        return _t('Completed', 'শেষ');
      case MatchStatus.postponed:
        return _t('Postponed', 'স্থগিত');
      case MatchStatus.cancelled:
        return _t('Cancelled', 'বাতিল');
      case MatchStatus.unknown:
        return '';
    }
  }

  String date(DateTime instant) =>
      HomeFormat.date(instant, bangla: isBangla);
  String time(DateTime instant) =>
      HomeFormat.time(instant, bangla: isBangla);
}
