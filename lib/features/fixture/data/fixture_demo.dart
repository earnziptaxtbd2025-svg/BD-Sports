import '../domain/fixture.dart';
import '../domain/fixture_enums.dart';
import 'fixture_data_models.dart';
import 'fixture_ports.dart';

/// Developer demo mode (enable with `Env.devToolsEnabled`).
///
/// Everything is in memory: nothing is ever sent to Supabase, so fake demo
/// tournaments and teams can never reach production tables.
abstract final class FixtureDemoData {
  static const List<String> _names = <String>[
    'Dhaka Strikers', 'Chattogram Kings', 'Sylhet Tigers', 'Khulna Bulls',
    'Rajshahi Royals', 'Barishal Burners', 'Rangpur Riders', 'Mymensingh Lions',
    'Comilla Victorians', 'Gazipur Falcons', 'Narayanganj Warriors', 'Cox Bazar Sharks',
    'Bogura Panthers', 'Jessore Eagles', 'Tangail Titans', 'Pabna Panthers',
    'Faridpur Foxes', 'Dinajpur Dragons', 'Kushtia Knights', 'Noakhali Hawks',
    'Feni Flames', 'Brahmanbaria Bulls', 'Habiganj Hunters', 'Sunamganj Stars',
    'Netrokona Nets', 'Jamalpur Jets', 'Sherpur Spartans', 'Natore Nawabs',
    'Naogaon Navy', 'Joypurhat Giants', 'Chandpur Chargers', 'Lakshmipur Lancers',
  ];

  static List<ApprovedTeam> teams(int count) => <ApprovedTeam>[
        for (var i = 0; i < count; i++)
          ApprovedTeam(
            teamId: 'demo-team-${i + 1}',
            name: _names[i % _names.length],
            location: 'Demo District ${(i % 8) + 1}',
            captainName: 'Captain ${i + 1}',
            playerCount: 11 + (i % 5),
          ),
      ];

  static const Map<String, int> sizes = <String, int>{
    'demo-8': 8,
    'demo-16': 16,
    'demo-32': 32,
    'demo-odd': 11,
    'demo-cricket': 12,
  };

  static List<ManagedTournament> tournaments() => <ManagedTournament>[
        for (final entry in sizes.entries)
          ManagedTournament(
            id: entry.key,
            name: 'Demo Cup (${entry.value} teams)',
            sport: entry.key == 'demo-cricket' ? 'cricket' : 'football',
            status: 'upcoming',
            registrationStatus: 'closed',
            approvedTeams: entry.value,
            location: 'Demo Stadium, Dhaka',
            startDate: DateTime.utc(2027, 1, 10),
            endDate: DateTime.utc(2027, 2, 10),
            teamLimit: 32,
          ),
      ];
}

/// In-memory stand-in for the server, including its versioning behaviour.
class DemoFixtureRemote implements FixtureRemote {
  final Map<String, List<FixturePlan>> _plans = <String, List<FixturePlan>>{};
  final Set<String> _seenOperations = <String>{};
  bool offline = false;

  @override
  Future<List<ManagedTournament>> loadManagedTournaments() async {
    _check();
    return FixtureDemoData.tournaments();
  }

  @override
  Future<List<ApprovedTeam>> loadApprovedTeams(String tournamentId) async {
    _check();
    final size = FixtureDemoData.sizes[tournamentId];
    if (size == null) {
      throw const FixtureRemoteException(FixtureRemoteFailure.notFound);
    }
    return FixtureDemoData.teams(size);
  }

  @override
  Future<FixturePlan?> loadFixture(String tournamentId, {int? version}) async {
    _check();
    final list = _plans[tournamentId] ?? <FixturePlan>[];
    for (final p in list) {
      if (version == null
          ? p.fixture.status == FixtureStatus.confirmed
          : p.fixture.version == version) {
        return p;
      }
    }
    return null;
  }

  @override
  Future<FixturePlan> confirm(String operationId, FixturePlan plan) =>
      _write(operationId, plan, replace: false);

  @override
  Future<FixturePlan> replace(String operationId, FixturePlan plan) =>
      _write(operationId, plan, replace: true);

  Future<FixturePlan> _write(String op, FixturePlan plan, {required bool replace}) async {
    _check();
    final tournamentId = plan.fixture.tournamentId;
    final list = _plans.putIfAbsent(tournamentId, () => <FixturePlan>[]);
    if (!_seenOperations.add(op)) {
      return list.firstWhere((p) => p.fixture.id == plan.fixture.id);
    }
    final active = list.where((p) => p.fixture.status == FixtureStatus.confirmed);
    if (active.isNotEmpty && !replace) {
      _seenOperations.remove(op);
      throw const FixtureRemoteException(
          FixtureRemoteFailure.rejected, 'existing_fixture');
    }
    final next = list.isEmpty
        ? 1
        : list.map((p) => p.fixture.version).reduce((a, b) => a > b ? a : b) + 1;
    for (var i = 0; i < list.length; i++) {
      if (list[i].fixture.status == FixtureStatus.confirmed) {
        list[i] = list[i].copyWithFixture(
            list[i].fixture.copyWith(status: FixtureStatus.superseded));
      }
    }
    final stored = plan.copyWithFixture(plan.fixture
        .copyWith(status: FixtureStatus.confirmed, version: next));
    list.insert(0, stored);
    return stored;
  }

  void _check() {
    if (offline) throw const FixtureRemoteException(FixtureRemoteFailure.offline);
  }
}

class DemoFixtureAccess implements FixtureAccess {
  DemoFixtureAccess({this.allowed = true});

  final bool allowed;

  @override
  String? get currentUserId => 'demo-organizer';

  @override
  Future<bool> canManage(String tournamentId) async => allowed;
}
