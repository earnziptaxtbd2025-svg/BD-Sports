import '../domain/home_repository.dart';

enum SectionStatus {
  loading,
  ready,
  error,

  /// An area-based location was chosen but the profile has no such area.
  needsLocation,

  /// The backend cannot provide this section (e.g. no popularity signal).
  /// The section is hidden.
  unavailable,
}

/// Independent state of one Home Page section, so one failure never takes
/// down the others.
class SectionState<T> {
  const SectionState._(this.status, this.items, this.failure);

  factory SectionState.loading() =>
      SectionState<T>._(SectionStatus.loading, List<T>.unmodifiable(<T>[]), null);

  factory SectionState.ready(List<T> items) =>
      SectionState<T>._(SectionStatus.ready, List<T>.unmodifiable(items), null);

  factory SectionState.error(HomeFailureKind kind) => SectionState<T>._(
        SectionStatus.error,
        List<T>.unmodifiable(<T>[]),
        kind,
      );

  factory SectionState.needsLocation() => SectionState<T>._(
        SectionStatus.needsLocation,
        List<T>.unmodifiable(<T>[]),
        null,
      );

  factory SectionState.unavailable() => SectionState<T>._(
        SectionStatus.unavailable,
        List<T>.unmodifiable(<T>[]),
        null,
      );

  final SectionStatus status;
  final List<T> items;
  final HomeFailureKind? failure;

  bool get isEmpty => status == SectionStatus.ready && items.isEmpty;
}
