// Models + constants for the Safety feature (Dart port of types.ts).
// All JSON shapes match what the SQL functions in
// supabase/migrations/20261124_step_1_15_basic_safety.sql return.

typedef Json = Map<String, dynamic>;

enum ReportTargetType { tournament, user, review }

enum ReviewSort { recent, highest, lowest }

// ---------- tiny, null-safe JSON helpers ----------
Json asJson(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

Json? asJsonOrNull(Object? v) => v is Map ? Map<String, dynamic>.from(v) : null;

List<Json> asJsonList(Object? v) => v is List ? <Json>[for (final e in v) asJson(e)] : <Json>[];

int _int(Object? v) => v is num ? v.toInt() : (int.tryParse('${v ?? ''}') ?? 0);

double _dbl(Object? v) => v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? 0);

double? _dblOrNull(Object? v) => v == null ? null : _dbl(v);

String _str(Object? v) => v == null ? '' : '$v';

String? _strOrNull(Object? v) => v == null ? null : '$v';

bool _bool(Object? v) => v is bool ? v : '${v ?? ''}'.toLowerCase() == 'true';

DateTime _date(Object? v) =>
    DateTime.tryParse('${v ?? ''}') ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

DateTime? _dateOrNull(Object? v) => v == null ? null : DateTime.tryParse('$v');

// ---------- limits (mirror the DB defaults in safety_settings; server stays the authority) ----------
class Limits {
  Limits._();
  static const int reportMin = 20;
  static const int reportMax = 1000;
  static const int reviewMin = 10;
  static const int reviewMax = 1500;
  static const int titleMax = 80;
}

const List<String> ratingLabelsBn = <String>['', 'খুবই খারাপ', 'খারাপ', 'মোটামুটি', 'ভালো', 'চমৎকার'];

/// [key, বাংলা label]
const List<List<String>> hideReasons = <List<String>>[
  ['spam', 'স্প্যাম'],
  ['abusive_language', 'অশালীন ভাষা'],
  ['personal_information', 'ব্যক্তিগত তথ্য'],
  ['off_topic', 'প্রাসঙ্গিক নয়'],
  ['fake_not_participant', 'ভুয়া / অংশগ্রহণকারী নয়'],
  ['other', 'অন্যান্য'],
];

// ---------- generic page ----------
class Paged<T> {
  const Paged({required this.total, required this.items});

  final int total;
  final List<T> items;

  factory Paged.fromJson(Object? json, T Function(Json) parse) {
    final j = asJson(json);
    final raw = j['items'];
    final list = raw is List ? raw : const <dynamic>[];
    return Paged<T>(total: _int(j['total']), items: <T>[for (final e in list) parse(asJson(e))]);
  }
}

// ---------- reports ----------
class ReportCategory {
  const ReportCategory({
    required this.targetType,
    required this.key,
    required this.labelEn,
    required this.labelBn,
    required this.defaultPriority,
    required this.descriptionRequired,
  });

  final String targetType;
  final String key;
  final String labelEn;
  final String labelBn;
  final String defaultPriority;
  final bool descriptionRequired;

  factory ReportCategory.fromJson(Json j) => ReportCategory(
        targetType: _str(j['target_type']),
        key: _str(j['key']),
        labelEn: _str(j['label_en']),
        labelBn: _str(j['label_bn']),
        defaultPriority: _str(j['default_priority']),
        descriptionRequired: _bool(j['description_required']),
      );
}

class SubmitReportResult {
  const SubmitReportResult({required this.id, required this.referenceId, required this.status});

  final String id;
  final String referenceId;
  final String status;

  factory SubmitReportResult.fromJson(Json j) => SubmitReportResult(
        id: _str(j['id']),
        referenceId: _str(j['reference_id']),
        status: _str(j['status']),
      );
}

/// status: 'submitted' | 'under_review' | 'decision_made'
class MyReportItem {
  const MyReportItem({
    required this.referenceId,
    required this.targetType,
    required this.categoryKey,
    required this.createdAt,
    required this.status,
  });

  final String referenceId;
  final String targetType;
  final String categoryKey;
  final DateTime createdAt;
  final String status;

  factory MyReportItem.fromJson(Json j) => MyReportItem(
        referenceId: _str(j['reference_id']),
        targetType: _str(j['target_type']),
        categoryKey: _str(j['category_key']),
        createdAt: _date(j['created_at']),
        status: _str(j['status']),
      );
}

class AdminReportRow {
  const AdminReportRow({
    required this.id,
    required this.referenceId,
    required this.targetType,
    required this.targetId,
    required this.categoryKey,
    required this.priority,
    required this.status,
    required this.createdAt,
    required this.assignedTo,
    required this.version,
    required this.reporterId,
    required this.reporterName,
    required this.targetLabel,
    required this.needsAttention,
  });

  final String id;
  final String referenceId;
  final String targetType;
  final String targetId;
  final String categoryKey;
  final String priority;
  final String status;
  final DateTime createdAt;
  final String? assignedTo;
  final int version;
  final String reporterId;
  final String? reporterName;
  final String? targetLabel;
  final bool needsAttention;

  factory AdminReportRow.fromJson(Json j) => AdminReportRow(
        id: _str(j['id']),
        referenceId: _str(j['reference_id']),
        targetType: _str(j['target_type']),
        targetId: _str(j['target_id']),
        categoryKey: _str(j['category_key']),
        priority: _str(j['priority']),
        status: _str(j['status']),
        createdAt: _date(j['created_at']),
        assignedTo: _strOrNull(j['assigned_to']),
        version: _int(j['version']),
        reporterId: _str(j['reporter_id']),
        reporterName: _strOrNull(j['reporter_name']),
        targetLabel: _strOrNull(j['target_label']),
        needsAttention: _bool(j['needs_attention']),
      );
}

class CategoryCount {
  const CategoryCount({required this.targetType, required this.category, required this.count});

  final String targetType;
  final String category;
  final int count;

  factory CategoryCount.fromJson(Json j) => CategoryCount(
        targetType: _str(j['target_type']),
        category: _str(j['category']),
        count: _int(j['count']),
      );
}

class ReportSummary {
  const ReportSummary({
    required this.total,
    required this.pending,
    required this.underReview,
    required this.approved,
    required this.rejected,
    required this.resolved,
    required this.highPriorityOpen,
    required this.needsAttentionTargets,
    required this.oldestPendingAt,
    required this.avgResolutionHours,
    required this.byCategory,
  });

  final int total;
  final int pending;
  final int underReview;
  final int approved;
  final int rejected;
  final int resolved;
  final int highPriorityOpen;
  final int needsAttentionTargets;
  final DateTime? oldestPendingAt;
  final double? avgResolutionHours;
  final List<CategoryCount> byCategory;

  factory ReportSummary.fromJson(Json j) => ReportSummary(
        total: _int(j['total']),
        pending: _int(j['pending']),
        underReview: _int(j['under_review']),
        approved: _int(j['approved']),
        rejected: _int(j['rejected']),
        resolved: _int(j['resolved']),
        highPriorityOpen: _int(j['high_priority_open']),
        needsAttentionTargets: _int(j['needs_attention_targets']),
        oldestPendingAt: _dateOrNull(j['oldest_pending_at']),
        avgResolutionHours: _dblOrNull(j['avg_resolution_hours']),
        byCategory: asJsonList(j['by_category']).map(CategoryCount.fromJson).toList(),
      );
}

/// The full report row returned inside `admin_get_report`.
class ReportFull {
  const ReportFull({
    required this.id,
    required this.referenceId,
    required this.reporterId,
    required this.createdAt,
    required this.targetType,
    required this.targetId,
    required this.categoryKey,
    required this.status,
    required this.priority,
    required this.description,
    required this.decisionReason,
    required this.resolutionNote,
    required this.assignedTo,
    required this.version,
    required this.targetSnapshot,
  });

  final String id;
  final String referenceId;
  final String reporterId;
  final DateTime createdAt;
  final String targetType;
  final String targetId;
  final String categoryKey;
  final String status;
  final String priority;
  final String description;
  final String? decisionReason;
  final String? resolutionNote;
  final String? assignedTo;
  final int version;
  final Object? targetSnapshot;

  factory ReportFull.fromJson(Json j) => ReportFull(
        id: _str(j['id']),
        referenceId: _str(j['reference_id']),
        reporterId: _str(j['reporter_id']),
        createdAt: _date(j['created_at']),
        targetType: _str(j['target_type']),
        targetId: _str(j['target_id']),
        categoryKey: _str(j['category_key']),
        status: _str(j['status']),
        priority: _str(j['priority']),
        description: _str(j['description']),
        decisionReason: _strOrNull(j['decision_reason']),
        resolutionNote: _strOrNull(j['resolution_note']),
        assignedTo: _strOrNull(j['assigned_to']),
        version: _int(j['version']),
        targetSnapshot: j['target_snapshot'],
      );
}

class ReportHistoryItem {
  const ReportHistoryItem({
    required this.id,
    required this.referenceId,
    required this.status,
    required this.category,
  });

  final String id;
  final String referenceId;
  final String status;
  final String category;

  factory ReportHistoryItem.fromJson(Json j) => ReportHistoryItem(
        id: _str(j['id']),
        referenceId: _str(j['reference_id']),
        status: _str(j['status']),
        category: _str(j['category']),
      );
}

class ReportNote {
  const ReportNote({required this.id, required this.note});

  final String id;
  final String note;

  factory ReportNote.fromJson(Json j) => ReportNote(id: _str(j['id']), note: _str(j['note']));
}

class AdminReportDetail {
  const AdminReportDetail({
    required this.report,
    required this.reporter,
    required this.targetCurrent,
    required this.distinctReporters,
    required this.history,
    required this.notes,
  });

  final ReportFull report;
  final Json? reporter;
  final Json? targetCurrent;
  final int distinctReporters;
  final List<ReportHistoryItem> history;
  final List<ReportNote> notes;

  String? get reporterName => reporter?['name']?.toString();

  factory AdminReportDetail.fromJson(Json j) => AdminReportDetail(
        report: ReportFull.fromJson(asJson(j['report'])),
        reporter: asJsonOrNull(j['reporter']),
        targetCurrent: asJsonOrNull(j['target_current']),
        distinctReporters: _int(j['distinct_reporters']),
        history: asJsonList(j['history']).map(ReportHistoryItem.fromJson).toList(),
        notes: asJsonList(j['notes']).map(ReportNote.fromJson).toList(),
      );
}

// ---------- reviews ----------
class ReviewItem {
  const ReviewItem({
    required this.id,
    required this.rating,
    required this.title,
    required this.reviewText,
    required this.createdAt,
    required this.updatedAt,
    required this.edited,
    required this.isVerifiedParticipant,
    required this.isMine,
    required this.reviewerName,
    required this.reviewerAvatar,
  });

  final String id;
  final int rating;
  final String? title;
  final String reviewText;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool edited;
  final bool isVerifiedParticipant;
  final bool isMine;
  final String reviewerName;
  final String? reviewerAvatar;

  factory ReviewItem.fromJson(Json j) => ReviewItem(
        id: _str(j['id']),
        rating: _int(j['rating']),
        title: _strOrNull(j['title']),
        reviewText: _str(j['review_text']),
        createdAt: _date(j['created_at']),
        updatedAt: _date(j['updated_at']),
        edited: _bool(j['edited']),
        isVerifiedParticipant: _bool(j['is_verified_participant']),
        isMine: _bool(j['is_mine']),
        reviewerName: _str(j['reviewer_name']),
        reviewerAvatar: _strOrNull(j['reviewer_avatar']),
      );
}

class RatingSummary {
  const RatingSummary({required this.total, required this.average, required this.counts});

  final int total;
  final double average;

  /// key = star (1..5), value = how many reviews
  final Map<int, int> counts;

  int countFor(int star) => counts[star] ?? 0;

  factory RatingSummary.fromJson(Json j) {
    final c = asJson(j['counts']);
    return RatingSummary(
      total: _int(j['total']),
      average: _dbl(j['average']),
      counts: <int, int>{for (var n = 1; n <= 5; n++) n: _int(c['$n'])},
    );
  }
}

class MyReview {
  const MyReview({
    required this.id,
    required this.rating,
    required this.title,
    required this.reviewText,
    required this.status,
    required this.editCount,
  });

  final String id;
  final int rating;
  final String? title;
  final String reviewText;

  /// 'visible' | 'hidden'
  final String status;
  final int editCount;

  factory MyReview.fromJson(Json j) => MyReview(
        id: _str(j['id']),
        rating: _int(j['rating']),
        title: _strOrNull(j['title']),
        reviewText: _str(j['review_text']),
        status: _str(j['status']),
        editCount: _int(j['edit_count']),
      );
}

class Eligibility {
  const Eligibility({required this.eligible, required this.reason, required this.myReview});

  final bool eligible;
  final String? reason;
  final MyReview? myReview;

  factory Eligibility.fromJson(Json j) {
    final mine = asJsonOrNull(j['my_review']);
    return Eligibility(
      eligible: _bool(j['eligible']),
      reason: _strOrNull(j['reason']),
      myReview: mine == null ? null : MyReview.fromJson(mine),
    );
  }
}

class AdminReviewRow {
  const AdminReviewRow({
    required this.id,
    required this.tournamentId,
    required this.userId,
    required this.rating,
    required this.title,
    required this.reviewText,
    required this.status,
    required this.createdAt,
    required this.reportCount,
  });

  final String id;
  final String tournamentId;
  final String userId;
  final int rating;
  final String? title;
  final String reviewText;
  final String status;
  final DateTime createdAt;
  final int reportCount;

  factory AdminReviewRow.fromJson(Json j) => AdminReviewRow(
        id: _str(j['id']),
        tournamentId: _str(j['tournament_id']),
        userId: _str(j['user_id']),
        rating: _int(j['rating']),
        title: _strOrNull(j['title']),
        reviewText: _str(j['review_text']),
        status: _str(j['status']),
        createdAt: _date(j['created_at']),
        reportCount: _int(j['report_count']),
      );
}
