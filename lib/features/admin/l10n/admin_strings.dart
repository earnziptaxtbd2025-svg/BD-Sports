import 'package:flutter/widgets.dart';

/// Self-contained Bangla / English strings for the admin module.
/// Bangla is the default; English is used when the app locale is `en`.
/// To follow your app's own language switch, set [S.languageCodeProvider]
/// once at startup (e.g. `S.languageCodeProvider = () => myLang.code;`).
class S {
  S._(this._lang);
  static String? Function()? languageCodeProvider;

  static S of(BuildContext context) {
    final code = languageCodeProvider?.call() ?? Localizations.localeOf(context).languageCode;
    return S._(code == 'en' ? 'en' : 'bn');
  }

  static S forLang(String lang) => S._(lang == 'en' ? 'en' : 'bn');

  final String _lang;
  bool has(String key) => en.containsKey(key);
  String call(String key) => (_lang == 'en' ? en : bn)[key] ?? en[key] ?? key;

  static const Map<String, String> en = {
    'admin_panel': 'Admin Panel', 'access_denied': 'Access denied', 'login_required': 'Please log in to continue.', 'login': 'Log in', 'logout': 'Logout',
    'nav_dashboard': 'Dashboard', 'nav_tournaments': 'Tournament Approval', 'nav_users': 'User Management', 'nav_organizers': 'Organizer Management', 'nav_reports': 'Reports', 'nav_logs': 'Action History',
    'overview': 'Overview', 'quick_actions': 'Quick actions', 'qa_pending': 'View pending tournaments', 'demo_banner': 'Demo data is shown (no backend connected yet). Numbers are not real.',
    'dash_empty': 'No data to show yet.', 'refresh': 'Refresh', 'retry': 'Retry', 'empty': 'Nothing to show.', 'none': 'None', 'view': 'View', 'view_all': 'View all', 'cancel': 'Cancel',
    'st_users': 'Total users', 'st_organizers': 'Total organizers', 'st_tournaments': 'Total tournaments', 'st_pending_t': 'Pending tournaments', 'st_published_t': 'Approved / published', 'st_rejected_t': 'Rejected tournaments',
    'st_blocked_users': 'Blocked users', 'st_blocked_orgs': 'Blocked organizers', 'st_reports': 'Total reports', 'st_pending_r': 'Pending reports',
    'pending_list': 'Pending tournaments', 'recent_users': 'Recently registered users', 'recent_organizers': 'Recently registered organizers', 'recent_reports': 'Recent reports',
    'search_tournament': 'Search name, ID, organizer, district', 'search_user': 'Search name, ID, phone, location', 'search_organizer': 'Search name, ID, phone, location', 'search_report': 'Search report ID or reported entity', 'search_log': 'Search admin, target or reason',
    'f_pending': 'Pending', 'f_published': 'Published', 'f_rejected': 'Rejected', 'f_all': 'All', 'f_active': 'Active', 'f_blocked': 'Blocked', 'f_recent': 'Recent', 'f_all_locations': 'All locations', 'f_all_roles': 'All roles', 'last_7': 'Last 7 days', 'last_30': 'Last 30 days',
    'c_tournament': 'Tournament', 'c_sport': 'Sport', 'c_location': 'Location', 'c_organizer': 'Organizer', 'c_reg_period': 'Registration', 'c_fee': 'Fee', 'c_status': 'Status', 'c_submitted': 'Submitted', 'c_actions': 'Actions',
    'c_user': 'User', 'c_phone': 'Phone', 'c_id': 'ID', 'c_created': 'Joined', 'c_role': 'Role', 'c_contact': 'Contact', 'c_tournaments': 'Tournaments', 'c_type': 'Type', 'c_date': 'Date', 'c_reported': 'Reported', 'c_reporter': 'Reporter', 'c_desc': 'Description',
    'c_time': 'Time', 'c_admin': 'Admin', 'c_action': 'Action', 'c_target': 'Target', 'c_change': 'Change', 'reason': 'Reason', 'reason_optional': 'Reason (optional)', 'reject_reason': 'Rejection reason',
    'page': 'Page', 'total': 'Total', 'free': 'Free',
    'approve': 'Approve', 'reject': 'Reject', 'block': 'Block', 'unblock': 'Unblock',
    'q_approve_t': 'Approve tournament?', 'q_reject_t': 'Reject tournament?', 'q_block_u': 'Block user?', 'q_unblock_u': 'Unblock user?', 'q_block_o': 'Block organizer?', 'q_unblock_o': 'Unblock organizer?',
    'ok_approved': 'Tournament approved.', 'ok_rejected': 'Tournament rejected.', 'ok_blocked': 'Blocked successfully.', 'ok_unblocked': 'Unblocked successfully.',
    'qr_poster': 'Poster / logo is unclear', 'qr_ground': 'Ground details are missing', 'qr_dates': 'Dates are invalid', 'qr_duplicate': 'Duplicate tournament',
    't_details': 'Tournament details', 'sec_basic': 'Basic information', 'sec_location': 'Location', 'sec_rules': 'Tournament rules', 'sec_prize': 'Prizes', 'sec_status': 'Status',
    'description': 'Description', 'contact': 'Organizer contact', 'division': 'Division', 'district': 'District', 'upazila': 'Upazila', 'union': 'Union', 'village': 'Village', 'ground': 'Ground', 'map_link': 'Map link',
    'format': 'Format', 'team_limit': 'Team limit', 'age_limit': 'Age limit', 'reg_start': 'Registration start', 'reg_end': 'Registration end', 't_start': 'Tournament start', 't_end': 'Tournament end', 'match_time': 'Match time',
    'prize_champion': 'Champion', 'prize_runner': 'Runner-up', 'prize_third': 'Third place', 'prize_individual': 'Individual awards',
    'approved_by': 'Approved by', 'approved_at': 'Approved at', 'prev_decision': 'Previous decision',
    'u_details': 'User details', 'o_details': 'Organizer details', 'r_details': 'Report details', 'organizer_rel': 'Organizer relationship', 'created_tournaments': 'Created tournaments', 'org_name': 'Organization', 't_summary': 'Tournament status summary',
    'reporter': 'Reporter', 'related_entity': 'Related entity', 'related_missing': 'Related record not found.', 'open_tournament': 'Open tournament',
    'ts_draft': 'Draft', 'ts_pendingApproval': 'Pending approval', 'ts_published': 'Published', 'ts_rejected': 'Rejected', 'ts_cancelled': 'Cancelled',
    'acct_active': 'Active', 'acct_blocked': 'Blocked', 'rs_pending': 'Pending', 'rs_reviewed': 'Reviewed', 'rs_dismissed': 'Dismissed', 'rt_tournament': 'Tournament report', 'rt_user': 'User report',
    'role_admin': 'Admin', 'role_organizer': 'Organizer', 'role_player': 'Player', 'role_viewer': 'Viewer',
    'act_tournamentApproved': 'Tournament approved', 'act_tournamentRejected': 'Tournament rejected', 'act_userBlocked': 'User blocked', 'act_userUnblocked': 'User unblocked', 'act_organizerBlocked': 'Organizer blocked', 'act_organizerUnblocked': 'Organizer unblocked',
    'tgt_tournament': 'Tournament', 'tgt_user': 'User', 'tgt_organizer': 'Organizer',
    'err_unauthorized': 'Please log in again.', 'err_forbidden': 'You do not have permission to access the admin panel.', 'err_tournament_nf': 'Tournament not found.', 'err_user_nf': 'User not found.', 'err_organizer_nf': 'Organizer not found.', 'err_report_nf': 'Report not found.',
    'err_invalid_transition': 'This status change is not allowed.', 'err_already_approved': 'This tournament is already approved.', 'err_already_rejected': 'This tournament is already rejected.', 'err_already_blocked': 'Already blocked.', 'err_already_active': 'Already active.',
    'err_concurrent': 'Another admin changed this item. The list was refreshed; please check and try again.', 'err_invalid_data': 'Tournament data is invalid for approval.', 'err_reason_required': 'Please write a reason (at least 5 characters).',
    'err_self_block': 'You cannot block your own account.', 'err_last_admin': 'The last active admin cannot be blocked.', 'err_busy': 'Action already in progress.', 'err_network': 'Network problem. Check your connection and retry.', 'err_server': 'Something went wrong on the server.',
  };

  static const Map<String, String> bn = {
    'admin_panel': 'অ্যাডমিন প্যানেল', 'access_denied': 'প্রবেশাধিকার নেই', 'login_required': 'চালিয়ে যেতে লগইন করুন।', 'login': 'লগইন', 'logout': 'লগআউট',
    'nav_dashboard': 'ড্যাশবোর্ড', 'nav_tournaments': 'টুর্নামেন্ট অনুমোদন', 'nav_users': 'ইউজার ম্যানেজমেন্ট', 'nav_organizers': 'অর্গানাইজার ম্যানেজমেন্ট', 'nav_reports': 'রিপোর্ট', 'nav_logs': 'অ্যাকশন হিস্টোরি',
    'overview': 'সারসংক্ষেপ', 'quick_actions': 'দ্রুত কাজ', 'qa_pending': 'পেন্ডিং টুর্নামেন্ট দেখুন', 'demo_banner': 'ডেমো ডাটা দেখানো হচ্ছে (এখনো ব্যাকএন্ড যুক্ত নয়)। সংখ্যাগুলো আসল নয়।',
    'dash_empty': 'এখনো দেখানোর মতো কোনো ডাটা নেই।', 'refresh': 'রিফ্রেশ', 'retry': 'আবার চেষ্টা', 'empty': 'দেখানোর মতো কিছু নেই।', 'none': 'নেই', 'view': 'দেখুন', 'view_all': 'সব দেখুন', 'cancel': 'বাতিল',
    'st_users': 'মোট ইউজার', 'st_organizers': 'মোট অর্গানাইজার', 'st_tournaments': 'মোট টুর্নামেন্ট', 'st_pending_t': 'পেন্ডিং টুর্নামেন্ট', 'st_published_t': 'অনুমোদিত / পাবলিশড', 'st_rejected_t': 'বাতিল টুর্নামেন্ট',
    'st_blocked_users': 'ব্লকড ইউজার', 'st_blocked_orgs': 'ব্লকড অর্গানাইজার', 'st_reports': 'মোট রিপোর্ট', 'st_pending_r': 'পেন্ডিং রিপোর্ট',
    'pending_list': 'পেন্ডিং টুর্নামেন্ট', 'recent_users': 'সদ্য নিবন্ধিত ইউজার', 'recent_organizers': 'সদ্য নিবন্ধিত অর্গানাইজার', 'recent_reports': 'সাম্প্রতিক রিপোর্ট',
    'search_tournament': 'নাম, আইডি, অর্গানাইজার, জেলা দিয়ে খুঁজুন', 'search_user': 'নাম, আইডি, ফোন, লোকেশন দিয়ে খুঁজুন', 'search_organizer': 'নাম, আইডি, ফোন, লোকেশন দিয়ে খুঁজুন', 'search_report': 'রিপোর্ট আইডি বা অভিযুক্ত দিয়ে খুঁজুন', 'search_log': 'অ্যাডমিন, টার্গেট বা কারণ দিয়ে খুঁজুন',
    'f_pending': 'পেন্ডিং', 'f_published': 'পাবলিশড', 'f_rejected': 'বাতিল', 'f_all': 'সব', 'f_active': 'সক্রিয়', 'f_blocked': 'ব্লকড', 'f_recent': 'সাম্প্রতিক', 'f_all_locations': 'সব লোকেশন', 'f_all_roles': 'সব রোল', 'last_7': 'গত ৭ দিন', 'last_30': 'গত ৩০ দিন',
    'c_tournament': 'টুর্নামেন্ট', 'c_sport': 'খেলা', 'c_location': 'লোকেশন', 'c_organizer': 'অর্গানাইজার', 'c_reg_period': 'রেজিস্ট্রেশন', 'c_fee': 'ফি', 'c_status': 'স্ট্যাটাস', 'c_submitted': 'জমার তারিখ', 'c_actions': 'অ্যাকশন',
    'c_user': 'ইউজার', 'c_phone': 'ফোন', 'c_id': 'আইডি', 'c_created': 'যোগদান', 'c_role': 'রোল', 'c_contact': 'যোগাযোগ', 'c_tournaments': 'টুর্নামেন্ট', 'c_type': 'ধরন', 'c_date': 'তারিখ', 'c_reported': 'অভিযুক্ত', 'c_reporter': 'রিপোর্টার', 'c_desc': 'বিবরণ',
    'c_time': 'সময়', 'c_admin': 'অ্যাডমিন', 'c_action': 'অ্যাকশন', 'c_target': 'টার্গেট', 'c_change': 'পরিবর্তন', 'reason': 'কারণ', 'reason_optional': 'কারণ (ঐচ্ছিক)', 'reject_reason': 'বাতিলের কারণ',
    'page': 'পেজ', 'total': 'মোট', 'free': 'ফ্রি',
    'approve': 'অনুমোদন', 'reject': 'বাতিল করুন', 'block': 'ব্লক', 'unblock': 'আনব্লক',
    'q_approve_t': 'টুর্নামেন্ট অনুমোদন করবেন?', 'q_reject_t': 'টুর্নামেন্ট বাতিল করবেন?', 'q_block_u': 'ইউজারকে ব্লক করবেন?', 'q_unblock_u': 'ইউজারকে আনব্লক করবেন?', 'q_block_o': 'অর্গানাইজারকে ব্লক করবেন?', 'q_unblock_o': 'অর্গানাইজারকে আনব্লক করবেন?',
    'ok_approved': 'টুর্নামেন্ট অনুমোদিত হয়েছে।', 'ok_rejected': 'টুর্নামেন্ট বাতিল করা হয়েছে।', 'ok_blocked': 'সফলভাবে ব্লক করা হয়েছে।', 'ok_unblocked': 'সফলভাবে আনব্লক করা হয়েছে।',
    'qr_poster': 'পোস্টার / লোগো স্পষ্ট নয়', 'qr_ground': 'মাঠের তথ্য অনুপস্থিত', 'qr_dates': 'তারিখ সঠিক নয়', 'qr_duplicate': 'ডুপ্লিকেট টুর্নামেন্ট',
    't_details': 'টুর্নামেন্টের বিস্তারিত', 'sec_basic': 'মৌলিক তথ্য', 'sec_location': 'লোকেশন', 'sec_rules': 'টুর্নামেন্টের নিয়ম', 'sec_prize': 'পুরস্কার', 'sec_status': 'স্ট্যাটাস',
    'description': 'বিবরণ', 'contact': 'অর্গানাইজারের যোগাযোগ', 'division': 'বিভাগ', 'district': 'জেলা', 'upazila': 'উপজেলা', 'union': 'ইউনিয়ন', 'village': 'গ্রাম', 'ground': 'মাঠ', 'map_link': 'ম্যাপ লিংক',
    'format': 'ফরম্যাট', 'team_limit': 'টিম সীমা', 'age_limit': 'বয়স সীমা', 'reg_start': 'রেজিস্ট্রেশন শুরু', 'reg_end': 'রেজিস্ট্রেশন শেষ', 't_start': 'টুর্নামেন্ট শুরু', 't_end': 'টুর্নামেন্ট শেষ', 'match_time': 'ম্যাচের সময়',
    'prize_champion': 'চ্যাম্পিয়ন', 'prize_runner': 'রানার-আপ', 'prize_third': 'তৃতীয় স্থান', 'prize_individual': 'ব্যক্তিগত পুরস্কার',
    'approved_by': 'অনুমোদনকারী', 'approved_at': 'অনুমোদনের সময়', 'prev_decision': 'পূর্বের সিদ্ধান্ত',
    'u_details': 'ইউজারের বিস্তারিত', 'o_details': 'অর্গানাইজারের বিস্তারিত', 'r_details': 'রিপোর্টের বিস্তারিত', 'organizer_rel': 'অর্গানাইজার সম্পর্ক', 'created_tournaments': 'তৈরি করা টুর্নামেন্ট', 'org_name': 'সংগঠন', 't_summary': 'টুর্নামেন্ট স্ট্যাটাস সারসংক্ষেপ',
    'reporter': 'রিপোর্টকারী', 'related_entity': 'সংশ্লিষ্ট তথ্য', 'related_missing': 'সংশ্লিষ্ট রেকর্ড পাওয়া যায়নি।', 'open_tournament': 'টুর্নামেন্ট খুলুন',
    'ts_draft': 'ড্রাফট', 'ts_pendingApproval': 'অনুমোদনের অপেক্ষায়', 'ts_published': 'পাবলিশড', 'ts_rejected': 'বাতিল', 'ts_cancelled': 'ক্যানসেলড',
    'acct_active': 'সক্রিয়', 'acct_blocked': 'ব্লকড', 'rs_pending': 'পেন্ডিং', 'rs_reviewed': 'পর্যালোচিত', 'rs_dismissed': 'খারিজ', 'rt_tournament': 'টুর্নামেন্ট রিপোর্ট', 'rt_user': 'ইউজার রিপোর্ট',
    'role_admin': 'অ্যাডমিন', 'role_organizer': 'অর্গানাইজার', 'role_player': 'প্লেয়ার', 'role_viewer': 'ভিউয়ার',
    'act_tournamentApproved': 'টুর্নামেন্ট অনুমোদিত', 'act_tournamentRejected': 'টুর্নামেন্ট বাতিল', 'act_userBlocked': 'ইউজার ব্লক', 'act_userUnblocked': 'ইউজার আনব্লক', 'act_organizerBlocked': 'অর্গানাইজার ব্লক', 'act_organizerUnblocked': 'অর্গানাইজার আনব্লক',
    'tgt_tournament': 'টুর্নামেন্ট', 'tgt_user': 'ইউজার', 'tgt_organizer': 'অর্গানাইজার',
    'err_unauthorized': 'আবার লগইন করুন।', 'err_forbidden': 'অ্যাডমিন প্যানেলে প্রবেশের অনুমতি আপনার নেই।', 'err_tournament_nf': 'টুর্নামেন্ট পাওয়া যায়নি।', 'err_user_nf': 'ইউজার পাওয়া যায়নি।', 'err_organizer_nf': 'অর্গানাইজার পাওয়া যায়নি।', 'err_report_nf': 'রিপোর্ট পাওয়া যায়নি।',
    'err_invalid_transition': 'এই স্ট্যাটাস পরিবর্তন অনুমোদিত নয়।', 'err_already_approved': 'এই টুর্নামেন্ট আগেই অনুমোদিত।', 'err_already_rejected': 'এই টুর্নামেন্ট আগেই বাতিল করা হয়েছে।', 'err_already_blocked': 'আগেই ব্লক করা আছে।', 'err_already_active': 'আগে থেকেই সক্রিয়।',
    'err_concurrent': 'অন্য একজন অ্যাডমিন এটি পরিবর্তন করেছেন। তালিকা রিফ্রেশ হয়েছে, দেখে আবার চেষ্টা করুন।', 'err_invalid_data': 'অনুমোদনের জন্য টুর্নামেন্টের তথ্য সঠিক নয়।', 'err_reason_required': 'কারণ লিখুন (কমপক্ষে ৫ অক্ষর)।',
    'err_self_block': 'নিজের অ্যাকাউন্ট ব্লক করা যাবে না।', 'err_last_admin': 'শেষ সক্রিয় অ্যাডমিনকে ব্লক করা যাবে না।', 'err_busy': 'কাজটি এখনো চলছে।', 'err_network': 'নেটওয়ার্ক সমস্যা। সংযোগ দেখে আবার চেষ্টা করুন।', 'err_server': 'সার্ভারে সমস্যা হয়েছে।',
  };
}
