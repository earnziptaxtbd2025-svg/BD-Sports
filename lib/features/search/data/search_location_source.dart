import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/search_filters.dart';

/// Reads the children of one place from the Step 1.2 location tree.
/// Replace the implementation if the project's location repository differs.
abstract interface class SearchLocationSource {
  /// [parentId] is null for divisions.
  Future<List<LocationOption>> children(LocationLevel level, String? parentId);
}

/// Assumes table public.locations(id, parent_id, level, name_bn, name_en).
class SupabaseLocationSource implements SearchLocationSource {
  SupabaseLocationSource(this._client);

  final SupabaseClient _client;

  @override
  Future<List<LocationOption>> children(
    LocationLevel level,
    String? parentId,
  ) async {
    final base = _client
        .from('locations')
        .select('id, name_bn, name_en')
        .eq('level', level.name);
    final filtered =
        parentId == null ? base.isFilter('parent_id', null) : base.eq('parent_id', parentId);
    final rows = await filtered
        .order('name_bn')
        .limit(1000)
        .timeout(const Duration(seconds: 12));
    return [
      for (final row in rows)
        if (row['id'] != null)
          LocationOption(
            id: row['id'].toString(),
            nameBn: (row['name_bn'] as String?)?.trim() ?? '',
            nameEn: (row['name_en'] as String?)?.trim() ?? '',
          ),
    ];
  }
}

/// Used when no backend is configured (preview mode): nothing to pick.
class EmptyLocationSource implements SearchLocationSource {
  const EmptyLocationSource();

  @override
  Future<List<LocationOption>> children(
    LocationLevel level,
    String? parentId,
  ) async =>
      const <LocationOption>[];
}
