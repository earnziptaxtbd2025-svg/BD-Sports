// API layer (Dart port of api.ts). Every call goes through a Supabase RPC
// function defined in the SQL migration; tables are never touched directly.
import 'package:supabase_flutter/supabase_flutter.dart';

import 'types.dart';

const Map<String, String> kSafetyMessages = <String, String>{
  'NOT_AUTHENTICATED': 'অনুগ্রহ করে আগে লগইন করুন।',
  'ACCOUNT_BLOCKED': 'আপনার অ্যাকাউন্টে এই কাজটি করা যাচ্ছে না।',
  'FORBIDDEN': 'এই কাজের অনুমতি আপনার নেই।',
  'TARGET_NOT_FOUND': 'যেটি রিপোর্ট বা রিভিউ করতে চাইছেন সেটি পাওয়া যায়নি।',
  'OWN_TARGET': 'নিজের টুর্নামেন্ট রিপোর্ট করা যায় না।',
  'SELF_REPORT': 'নিজেকে বা নিজের রিভিউ রিপোর্ট করা যায় না।',
  'INVALID_CATEGORY': 'রিপোর্টের ধরন সঠিক নয়।',
  'INVALID_DESCRIPTION': 'বিবরণ খুব ছোট বা খুব বড়। দৈর্ঘ্য ঠিক করে আবার চেষ্টা করুন।',
  'DUPLICATE_REPORT': 'আপনি এই বিষয়ে আগেই রিপোর্ট করেছেন। নতুন ঘটনা হলে “নতুন ঘটনা” টিক দিন।',
  'RATE_LIMIT': 'অল্প সময়ে অনেকবার চেষ্টা করেছেন। কিছুক্ষণ পরে আবার চেষ্টা করুন।',
  'REPORT_NOT_FOUND': 'রিপোর্ট পাওয়া যায়নি।',
  'CONCURRENT_MODIFICATION': 'অন্য একজন অ্যাডমিন এই রিপোর্ট পরিবর্তন করেছেন। পেজ রিফ্রেশ করুন।',
  'CONFLICT_OF_INTEREST': 'নিজের সংশ্লিষ্ট রিপোর্টে সিদ্ধান্ত নেওয়া যায় না।',
  'REPORT_FINAL': 'রিপোর্টটি ইতিমধ্যে চূড়ান্ত হয়েছে।',
  'INVALID_TRANSITION': 'এই স্ট্যাটাসে পরিবর্তন করা যায় না।',
  'REASON_REQUIRED': 'কমপক্ষে ১০ অক্ষরের একটি বৈধ কারণ দিন।',
  'ALREADY_CLAIMED': 'রিপোর্টটি অন্য অ্যাডমিন নিয়েছেন।',
  'INVALID_RATING': 'রেটিং ১ থেকে ৫ এর মধ্যে হতে হবে।',
  'INVALID_REVIEW_TEXT': 'রিভিউ খুব ছোট বা খুব বড়।',
  'SPAM_CONTENT': 'লিংক, ফোন নম্বর, ইমেইল বা পুনরাবৃত্ত অক্ষর রিভিউতে দেওয়া যাবে না।',
  'NOT_COMPLETED': 'টুর্নামেন্ট শেষ হওয়ার পর রিভিউ দেওয়া যাবে।',
  'ORGANIZER_CANNOT_REVIEW': 'আয়োজক নিজের টুর্নামেন্টে রিভিউ দিতে পারেন না।',
  'REVIEW_WINDOW_CLOSED': 'রিভিউ দেওয়ার সময়সীমা শেষ হয়েছে।',
  'DUPLICATE_REVIEW': 'আপনি এই টুর্নামেন্টে ইতিমধ্যে রিভিউ দিয়েছেন।',
  'REVIEW_NOT_FOUND': 'রিভিউ পাওয়া যায়নি।',
  'REVIEW_LOCKED': 'এই রিভিউ আর এডিট করা যাবে না।',
  'EDIT_WINDOW_CLOSED': 'রিভিউ এডিট করার সময় শেষ।',
};

const String kGenericErrorBn = 'কিছু একটা সমস্যা হয়েছে। একটু পরে আবার চেষ্টা করুন।';
const String kOfflineErrorBn = 'ইন্টারনেট সংযোগ নেই।';

class SafetyError implements Exception {
  const SafetyError(this.code, this.message);

  final String code;

  /// Bangla, safe to show to the user.
  final String message;

  @override
  String toString() => 'SafetyError($code): $message';
}

final RegExp _codeRe = RegExp(r'SAFETY_([A-Z_]+)');

bool _looksOffline(Object e) {
  final s = e.toString();
  return s.contains('SocketException') ||
      s.contains('ClientException') ||
      s.contains('Failed host lookup') ||
      s.contains('XMLHttpRequest error') ||
      s.contains('Network is unreachable') ||
      s.contains('TimeoutException');
}

/// Converts anything thrown by Supabase / the network into a [SafetyError]
/// with a Bangla message.
SafetyError toSafetyError(Object error) {
  if (error is SafetyError) return error;
  final String text = error is PostgrestException ? error.message : error.toString();
  final match = _codeRe.firstMatch(text);
  if (match == null && _looksOffline(error)) {
    return const SafetyError('NETWORK', kOfflineErrorBn);
  }
  final String code = match?.group(1) ?? 'SERVER_ERROR';
  return SafetyError(code, kSafetyMessages[code] ?? kGenericErrorBn);
}

/// Low-level call used by [SafetyApi]. Replace it in tests with a fake.
typedef SafetyRpc = Future<dynamic> Function(String fn, Map<String, dynamic> args);

Future<dynamic> _defaultRpc(String fn, Map<String, dynamic> args) async {
  return await Supabase.instance.client.rpc(fn, params: args);
}

class SafetyApi {
  SafetyApi({SafetyRpc? rpc}) : _rpc = rpc ?? _defaultRpc;

  final SafetyRpc _rpc;

  late final SafetyAdminApi admin = SafetyAdminApi._(this);

  Future<dynamic> _call(String fn, [Map<String, dynamic>? args]) async {
    try {
      return await _rpc(fn, args ?? <String, dynamic>{});
    } catch (e) {
      throw toSafetyError(e);
    }
  }

  // ---------- reports ----------
  Future<List<ReportCategory>> categories(ReportTargetType t) async {
    final data = await _call('list_report_categories', <String, dynamic>{'p_target_type': t.name});
    return asJsonList(data).map(ReportCategory.fromJson).toList();
  }

  Future<SubmitReportResult> submitReport({
    required ReportTargetType targetType,
    required String targetId,
    required String category,
    required String description,
    required String idempotencyKey,
    required bool newIncident,
  }) async {
    final data = await _call('submit_report', <String, dynamic>{
      'p_target_type': targetType.name,
      'p_target_id': targetId,
      'p_category': category,
      'p_description': description,
      'p_idempotency_key': idempotencyKey,
      'p_new_incident': newIncident,
    });
    return SubmitReportResult.fromJson(asJson(data));
  }

  Future<Paged<MyReportItem>> myReports({int limit = 20, int offset = 0}) async {
    final data = await _call('my_reports', <String, dynamic>{'p_limit': limit, 'p_offset': offset});
    return Paged<MyReportItem>.fromJson(data, MyReportItem.fromJson);
  }

  // ---------- reviews ----------
  Future<RatingSummary> ratingSummary(String tournamentId) async {
    final data = await _call('rating_summary', <String, dynamic>{'p_tournament': tournamentId});
    return RatingSummary.fromJson(asJson(data));
  }

  Future<Paged<ReviewItem>> listReviews(String tournamentId, ReviewSort sort, int limit, int offset) async {
    final data = await _call('list_reviews', <String, dynamic>{
      'p_tournament': tournamentId,
      'p_sort': sort.name,
      'p_limit': limit,
      'p_offset': offset,
    });
    return Paged<ReviewItem>.fromJson(data, ReviewItem.fromJson);
  }

  Future<Eligibility> eligibility(String tournamentId) async {
    final data = await _call('review_eligibility', <String, dynamic>{'p_tournament': tournamentId});
    return Eligibility.fromJson(asJson(data));
  }

  /// Returns the new review id.
  Future<String> submitReview(String tournamentId, int rating, String title, String text) async {
    final data = await _call('submit_review', <String, dynamic>{
      'p_tournament': tournamentId,
      'p_rating': rating,
      'p_title': title,
      'p_text': text,
    });
    return '${asJson(data)['id'] ?? ''}';
  }

  Future<String> updateReview(String reviewId, int rating, String title, String text) async {
    final data = await _call('update_review', <String, dynamic>{
      'p_review': reviewId,
      'p_rating': rating,
      'p_title': title,
      'p_text': text,
    });
    return '${asJson(data)['id'] ?? ''}';
  }

  Future<void> deleteReview(String reviewId) async {
    await _call('delete_review', <String, dynamic>{'p_review': reviewId});
  }
}

class SafetyAdminApi {
  SafetyAdminApi._(this._api);

  final SafetyApi _api;

  Future<ReportSummary> summary() async {
    final data = await _api._call('admin_report_summary');
    return ReportSummary.fromJson(asJson(data));
  }

  /// [filters] uses the SQL parameter names: p_status, p_type, p_category,
  /// p_priority, p_search, p_assigned, p_from, p_to, p_limit, p_offset.
  Future<Paged<AdminReportRow>> listReports(Map<String, dynamic> filters) async {
    final data = await _api._call('admin_list_reports', filters);
    return Paged<AdminReportRow>.fromJson(data, AdminReportRow.fromJson);
  }

  Future<AdminReportDetail> getReport(String id) async {
    final data = await _api._call('admin_get_report', <String, dynamic>{'p_report_id': id});
    return AdminReportDetail.fromJson(asJson(data));
  }

  /// Returns {id, status, version}.
  Future<Json> setStatus(String id, String status, String reason, int version) async {
    final data = await _api._call('admin_set_report_status', <String, dynamic>{
      'p_report_id': id,
      'p_new_status': status,
      'p_reason': reason,
      'p_expected_version': version,
    });
    return asJson(data);
  }

  /// Returns {id, assigned_to, version}.
  Future<Json> claim(String id, {bool release = false}) async {
    final data = await _api._call('admin_claim_report', <String, dynamic>{
      'p_report_id': id,
      'p_release': release,
    });
    return asJson(data);
  }

  Future<void> addNote(String id, String note) async {
    await _api._call('admin_add_report_note', <String, dynamic>{'p_report_id': id, 'p_note': note});
  }

  /// [filters]: p_status, p_rating, p_tournament, p_reported_only, p_limit, p_offset.
  Future<Paged<AdminReviewRow>> listReviews(Map<String, dynamic> filters) async {
    final data = await _api._call('admin_list_reviews', filters);
    return Paged<AdminReviewRow>.fromJson(data, AdminReviewRow.fromJson);
  }

  Future<void> hideReview(String id, String reasonCategory, String reason) async {
    await _api._call('admin_hide_review', <String, dynamic>{
      'p_review': id,
      'p_reason_category': reasonCategory,
      'p_reason': reason,
    });
  }

  Future<void> restoreReview(String id, String reason) async {
    await _api._call('admin_restore_review', <String, dynamic>{'p_review': id, 'p_reason': reason});
  }
}

/// Default instance used by all widgets (uses `Supabase.instance.client`).
/// Every widget also accepts an `api:` parameter so you can inject another one.
final SafetyApi safetyApi = SafetyApi();
