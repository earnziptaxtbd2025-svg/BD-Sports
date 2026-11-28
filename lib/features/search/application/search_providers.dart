import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/providers/backend_provider.dart';
import '../data/search_location_source.dart';
import '../data/search_repository.dart';
import '../domain/search_filters.dart';

/// Wait time after the last key press before searching.
final searchDebounceProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 350),
);

/// Override this with the project's cache of saved tournaments and teams.
final localSearchSourceProvider = Provider<LocalSearchSource>(
  (ref) => const EmptyLocalSearchSource(),
);

/// Preview mode (no backend): only saved data is searched.
final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  final local = LocalSearchRepository(ref.watch(localSearchSourceProvider));
  if (!ref.watch(backendConfiguredProvider)) return local;
  return CompositeSearchRepository(
    remote: SupabaseSearchRepository(Supabase.instance.client),
    local: local,
  );
});

final searchLocationSourceProvider = Provider<SearchLocationSource>((ref) {
  if (!ref.watch(backendConfiguredProvider)) {
    return const EmptyLocationSource();
  }
  return SupabaseLocationSource(Supabase.instance.client);
});

typedef LocationQuery = ({LocationLevel level, String? parentId});

final locationChildrenProvider = FutureProvider.autoDispose
    .family<List<LocationOption>, LocationQuery>(
  (ref, q) =>
      ref.watch(searchLocationSourceProvider).children(q.level, q.parentId),
);
