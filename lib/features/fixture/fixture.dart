/// STEP 1.8 — Fixture Generator public API.
///
/// Supabase / SharedPreferences adapters are NOT exported here on purpose:
/// import `data/supabase_fixture_repository.dart` and `data/shared_prefs_store.dart`
/// only from the app's composition root.
library;

export 'domain/fixture.dart';
export 'domain/fixture_configuration.dart';
export 'domain/fixture_enums.dart';
export 'domain/fixture_models.dart';
export 'domain/json_read.dart' show FixtureParseException;
export 'domain/team_source.dart';
export 'engine/double_elimination_generator.dart';
export 'engine/fixture_generator.dart';
export 'engine/fixture_preview_builder.dart';
export 'engine/fixture_rules.dart';
export 'engine/fixture_validator.dart';
export 'engine/group_knockout_generator.dart';
export 'engine/group_stage_generator.dart';
export 'engine/knockout_generator.dart';
export 'engine/league_generator.dart';
export 'engine/seeding.dart';
export 'engine/team_arranger.dart';

export 'data/fixture_data_models.dart';
export 'data/fixture_demo.dart';
export 'data/fixture_outbox.dart';
export 'data/fixture_ports.dart';
export 'data/fixture_repository.dart';
export 'data/fixture_sync_handler.dart';
export 'data/local_fixture_repository.dart';
export 'application/fixture_providers.dart';
export 'application/fixture_wizard_controller.dart';
export 'application/fixture_wizard_state.dart';
export 'presentation/l10n/fixture_strings.dart';
export 'routes/fixture_routes.dart';
export 'integration/fixture_integration.dart';
export 'data/fixture_draft_store.dart';
