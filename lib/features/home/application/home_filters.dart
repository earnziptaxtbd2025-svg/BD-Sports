import '../domain/location.dart';
import '../domain/sport.dart';

/// The user's current Home Page selections.
class HomeFilters {
  const HomeFilters({
    this.sport = SportFilter.all,
    this.scope = LocationScope.nearby,
  });

  final SportFilter sport;
  final LocationScope scope;

  HomeFilters copyWith({SportFilter? sport, LocationScope? scope}) =>
      HomeFilters(sport: sport ?? this.sport, scope: scope ?? this.scope);

  @override
  bool operator ==(Object other) =>
      other is HomeFilters && other.sport == sport && other.scope == scope;

  @override
  int get hashCode => Object.hash(sport, scope);
}

/// Optional persistence so the selection survives app restarts. Implement with
/// whatever local storage the project already uses (e.g. shared_preferences).
abstract class HomeFilterStore {
  Future<HomeFilters?> read();
  Future<void> write(HomeFilters filters);
}
