/// Screen IDs and paths of Step 1.8. Pure constants: no Flutter imports.
abstract final class FixtureScreenIds {
  static const String select = 'tournament.fixture.select';
  static const String dashboard = 'tournament.fixture';
  static const String generate = 'tournament.fixture.generate';
  static const String configure = 'tournament.fixture.configure';
  static const String arrange = 'tournament.fixture.arrange';
  static const String preview = 'tournament.fixture.preview';
  static const String view = 'tournament.fixture.view';

  static const List<String> all = <String>[
    select, dashboard, generate, configure, arrange, preview, view,
  ];
}

abstract final class FixturePaths {
  static const String select = '/fixture';
  static const String dashboardPattern = '/tournaments/:tournamentId/fixture';
  static const String generatePattern = '/tournaments/:tournamentId/fixture/generate';
  static const String configurePattern = '/tournaments/:tournamentId/fixture/configure';
  static const String arrangePattern = '/tournaments/:tournamentId/fixture/arrange';
  static const String previewPattern = '/tournaments/:tournamentId/fixture/preview';
  static const String viewPattern = '/tournaments/:tournamentId/fixture/view';

  static String _base(String id) => '/tournaments/${Uri.encodeComponent(id)}/fixture';

  static String dashboard(String id) => _base(id);
  static String generate(String id) => '${_base(id)}/generate';
  static String configure(String id) => '${_base(id)}/configure';
  static String arrange(String id, {bool fromPreview = false}) =>
      fromPreview ? '${_base(id)}/arrange?from=preview' : '${_base(id)}/arrange';
  static String preview(String id) => '${_base(id)}/preview';
  static String view(String id, {int? version}) =>
      version == null ? '${_base(id)}/view' : '${_base(id)}/view?version=$version';
}
