import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/current_user_provider.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/navigation/screens.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/security/input_validators.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/tournament/tournament_dates.dart';
import '../../../core/tournament/tournament_draft.dart';
import '../../../core/tournament/tournament_enums.dart';
import '../../../core/tournament/tournament_photo_picker.dart';
import '../../../core/tournament/tournament_controller.dart';
import '../../../core/tournament/tournament_repository.dart';
import '../../../core/tournament/tournament_validators.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/neon_stepper.dart';
import '../../../core/widgets/stadium_background.dart';
import 'create_tournament_steps.dart';

/// Create a tournament in five steps (Step 1.3): basic info, rules, prize and fee,
/// location, and a last check before sending it for review.
///
/// Everything is saved on the phone first (see `TournamentController`), so it works
/// without internet. Leaving the form asks first when something was typed.
class CreateTournamentPage extends ConsumerStatefulWidget {
  const CreateTournamentPage({super.key});

  @override
  ConsumerState<CreateTournamentPage> createState() => _CreateTournamentPageState();
}

class _CreateTournamentPageState extends ConsumerState<CreateTournamentPage> {
  static const int _stepCount = 5;
  static const int _lastStep = _stepCount - 1;

  final TournamentDraft _draft = TournamentDraft();
  final List<GlobalKey<FormState>> _formKeys =
      List<GlobalKey<FormState>>.generate(4, (int i) => GlobalKey<FormState>());
  final ScrollController _scroll = ScrollController();
  int _step = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // The organizer is the person who is signed in. Name and number come from the
    // profile, and can be changed.
    final user = ref.read(currentUserProvider);
    _draft.organizerName = user?.displayName ?? '';
    _draft.contactPhone = user?.phone ?? '';
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toTop() {
    if (_scroll.hasClients) {
      _scroll.jumpTo(0);
    }
  }

  void _changed() => setState(() {});

  Future<void> _pickPhoto(TournamentPhotoKind kind) async {
    final s = context.s;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await ref.read(tournamentPhotoPickerProvider).pick(kind);
      if (!mounted || bytes == null) {
        return;
      }
      if (bytes.length > LocalTournamentRepository.maxPhotoBytes) {
        messenger.showSnackBar(SnackBar(content: Text(s.tcPhotoTooBig)));
        return;
      }
      setState(() {
        switch (kind) {
          case TournamentPhotoKind.poster:
            _draft.poster = bytes;
          case TournamentPhotoKind.ground:
            _draft.groundPhoto = bytes;
          case TournamentPhotoKind.prize:
            _draft.prizePhoto = bytes;
        }
      });
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(s.photoFailed)));
      }
    }
  }

  void _next() {
    if (!(_formKeys[_step].currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _step++);
    _toTop();
  }

  void _previous() {
    if (_step == 0) {
      return;
    }
    setState(() => _step--);
    _toTop();
  }

  void _leave() {
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(AppRoutes.create);
    }
  }

  Future<void> _onBack() async {
    if (_saving) {
      return;
    }
    if (_step > 0) {
      _previous();
      return;
    }
    if (_draft.hasContent) {
      final s = context.s;
      final bool? leave = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: Text(s.tcDiscardTitle),
          content: Text(s.tcDiscardBody),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(s.tcDiscardStay),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(s.tcDiscardLeave),
            ),
          ],
        ),
      );
      if (leave != true || !mounted) {
        return;
      }
    }
    _leave();
  }

  /// The first step that holds a wrong answer, or null when everything is fine.
  int? _firstInvalidStep() {
    final DateTime today = TournamentDates.today();
    final TournamentDraft d = _draft;

    if (TournamentValidators.name(d.name) != null ||
        TournamentValidators.startDate(d.startDate, today: today) != null ||
        TournamentValidators.endDate(d.endDate, start: d.startDate) != null) {
      return 0;
    }
    if (TournamentValidators.rules(d.rules) != null ||
        TournamentValidators.registrationDeadline(
              d.registrationDeadline,
              start: d.startDate,
              today: today,
            ) !=
            null ||
        TournamentValidators.ageRange(d.minAge, d.maxAge) != null ||
        TournamentValidators.squadRange(d.minPlayers, d.maxPlayers) != null) {
      return 1;
    }
    if (TournamentValidators.area(d.area) != null ||
        InputValidators.validatePersonName(d.organizerName) != null ||
        InputValidators.validatePhone(d.contactPhone) != null ||
        TournamentValidators.organizationName(d.organizationName) != null) {
      return 3;
    }
    return null;
  }

  Future<void> _save({required bool submit}) async {
    if (_saving) {
      return;
    }

    final int? invalid = _firstInvalidStep();
    if (invalid != null) {
      setState(() => _step = invalid);
      _toTop();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _formKeys[invalid].currentState?.validate();
      });
      return;
    }

    final s = context.s;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() => _saving = true);

    try {
      final tournament = await ref
          .read(tournamentControllerProvider)
          .create(_draft, submit: submit);
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text(submit ? s.tcSubmitted : s.tcDraftSaved)),
      );
      router.go(AppRoutes.tournamentPath(tournament.id));
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        messenger.showSnackBar(SnackBar(content: Text(s.tcSaveFailed)));
      }
    }
  }

  Widget _stepBody() {
    switch (_step) {
      case 0:
        return BasicInfoStep(
          draft: _draft,
          formKey: _formKeys[0],
          onChanged: _changed,
          pickPhoto: _pickPhoto,
        );
      case 1:
        return RulesStep(
          draft: _draft,
          formKey: _formKeys[1],
          onChanged: _changed,
        );
      case 2:
        return PrizeStep(
          draft: _draft,
          formKey: _formKeys[2],
          onChanged: _changed,
          pickPhoto: _pickPhoto,
        );
      case 3:
        return PlaceStep(
          draft: _draft,
          formKey: _formKeys[3],
          onChanged: _changed,
          pickPhoto: _pickPhoto,
        );
      default:
        return ReviewStep(draft: _draft);
    }
  }

  Widget _actions() {
    final s = context.s;
    final AppPalette p = context.palette;
    final bool last = _step == _lastStep;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.bgBase,
        border: Border(top: BorderSide(color: p.divider)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            AppSpacing.md,
            AppSpacing.screenH,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (last) ...<Widget>[
                NeonButton(
                  label: s.tcSubmit,
                  icon: Icons.send,
                  isLoading: _saving,
                  onPressed: _saving ? null : () => _save(submit: true),
                ),
                const SizedBox(height: AppSpacing.sm),
                NeonButton(
                  label: s.tcSaveDraft,
                  icon: Icons.save_outlined,
                  style: NeonButtonStyle.outline,
                  onPressed: _saving ? null : () => _save(submit: false),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Row(
                children: <Widget>[
                  if (_step > 0)
                    Expanded(
                      child: NeonButton(
                        label: s.tcBack,
                        icon: Icons.arrow_back,
                        style: NeonButtonStyle.outline,
                        onPressed: _saving ? null : _previous,
                      ),
                    ),
                  if (_step > 0 && !last) const SizedBox(width: AppSpacing.sm),
                  if (!last)
                    Expanded(
                      child: NeonButton(
                        label: s.tcNext,
                        icon: Icons.arrow_forward,
                        onPressed: _next,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final String title =
        Screens.byId('create.tournament')?.titleFor(s.language) ?? s.actionCreateTournament;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          _onBack();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          leading: BackButton(onPressed: _onBack),
        ),
        body: StadiumBackground(
          child: SafeArea(
            bottom: false,
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenH,
                    AppSpacing.md,
                    AppSpacing.screenH,
                    AppSpacing.sm,
                  ),
                  child: NeonStepper(
                    labels: <String>[
                      s.tcStepBasic,
                      s.tcStepRules,
                      s.tcStepPrize,
                      s.tcStepPlace,
                      s.tcStepReview,
                    ],
                    currentStep: _step,
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: _scroll,
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenH,
                      AppSpacing.sm,
                      AppSpacing.screenH,
                      AppSpacing.xl,
                    ),
                    children: <Widget>[
                      KeyedSubtree(key: ValueKey<int>(_step), child: _stepBody()),
                    ],
                  ),
                ),
                _actions(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
