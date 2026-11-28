import 'package:bd_sports/core/auth/access_policy.dart';
import 'package:bd_sports/core/auth/app_user.dart';
import 'package:bd_sports/core/tournament/status_rules.dart';
import 'package:bd_sports/core/tournament/tournament_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bd_sports/core/auth/account_role.dart';
import 'package:bd_sports/core/auth/tournament_role.dart';

AppUser _user({
  AccountRole role = AccountRole.member,
  Set<TournamentRole> roles = const {},
  bool suspended = false,
}) =>
    AppUser(
      id: 'u1',
      displayName: 'Tester',
      accountRole: role,
      tournamentRoles: {if (roles.isNotEmpty) 't1': roles},
      isSuspended: suspended,
    );

const _org = StatusActor.organizer;
const _adm = StatusActor.admin;

bool _expected(TournamentStatus from, TournamentStatus to, Set<StatusActor> a) {
  final org = a.contains(_org);
  final adm = a.contains(_adm);
  if (to == TournamentStatus.cancelled) {
    const cancellable = {
      TournamentStatus.draft,
      TournamentStatus.pendingApproval,
      TournamentStatus.published,
      TournamentStatus.registrationOpen,
      TournamentStatus.registrationClosed,
      TournamentStatus.ongoing,
    };
    return cancellable.contains(from) && (org || adm);
  }
  return switch ((from, to)) {
    (TournamentStatus.draft, TournamentStatus.pendingApproval) => org,
    (TournamentStatus.pendingApproval, TournamentStatus.draft) => org || adm,
    (TournamentStatus.pendingApproval, TournamentStatus.published) => adm,
    (TournamentStatus.published, TournamentStatus.registrationOpen) => org,
    (TournamentStatus.registrationOpen, TournamentStatus.registrationClosed) =>
      org,
    (TournamentStatus.registrationClosed, TournamentStatus.registrationOpen) =>
      org,
    (TournamentStatus.registrationClosed, TournamentStatus.ongoing) => org,
    (TournamentStatus.ongoing, TournamentStatus.completed) => org,
    _ => false,
  };
}

void main() {
  const actorSets = <Set<StatusActor>>[
    {},
    {_org},
    {_adm},
    {_org, _adm},
  ];

  group('TournamentStatus', () {
    test('codes are unique and round-trip', () {
      final codes = TournamentStatus.values.map((s) => s.code).toSet();
      expect(codes.length, TournamentStatus.values.length);
      for (final s in TournamentStatus.values) {
        expect(TournamentStatus.tryFromCode(s.code), s);
      }
    });

    test('unknown or null code gives null', () {
      expect(TournamentStatus.tryFromCode(null), isNull);
      expect(TournamentStatus.tryFromCode('nonsense'), isNull);
      expect(TournamentStatus.tryFromCode(''), isNull);
      expect(TournamentStatus.tryFromCode('Draft'), isNull);
    });

    test('final, public and timeline index', () {
      expect(
        TournamentStatus.values.where((s) => s.isFinal).toSet(),
        {TournamentStatus.completed, TournamentStatus.cancelled},
      );
      expect(TournamentStatus.draft.isPublic, isFalse);
      expect(TournamentStatus.pendingApproval.isPublic, isFalse);
      expect(TournamentStatus.published.isPublic, isTrue);
      expect(TournamentStatus.cancelled.isPublic, isTrue);
      expect(
        TournamentStatus.values.map((s) => s.timelineIndex).toList(),
        [0, 1, 2, 3, 3, 4, 5, -1],
      );
    });
  });

  group('transitions', () {
    test('every (from, to, actors) pair matches the table', () {
      for (final from in TournamentStatus.values) {
        for (final to in TournamentStatus.values) {
          for (final actors in actorSets) {
            expect(
              StatusRules.canTransition(from, to, actors),
              _expected(from, to, actors),
              reason: '$from -> $to with $actors',
            );
          }
        }
      }
    });

    test('final statuses have no way out', () {
      for (final from in [
        TournamentStatus.completed,
        TournamentStatus.cancelled,
      ]) {
        expect(StatusRules.allowedFrom(from, {_org, _adm}), isEmpty);
        for (final to in TournamentStatus.values) {
          expect(StatusRules.canTransition(from, to, {_org, _adm}), isFalse);
        }
      }
    });

    test('reasons are required exactly where listed', () {
      final needing = StatusRules.transitions
          .where((t) => t.requiresReason)
          .map((t) => t.kind)
          .toSet();
      expect(needing, {StatusActionKind.reject, StatusActionKind.cancel});
      expect(
        StatusRules.reasonRequiredFor(
          TournamentStatus.pendingApproval,
          TournamentStatus.draft,
          {_org},
        ),
        isFalse,
      );
      expect(
        StatusRules.reasonRequiredFor(
          TournamentStatus.pendingApproval,
          TournamentStatus.draft,
          {_adm},
        ),
        isTrue,
      );
      expect(
        StatusRules.reasonRequiredFor(
          TournamentStatus.pendingApproval,
          TournamentStatus.draft,
          {_org, _adm},
        ),
        isFalse,
      );
      expect(
        StatusRules.reasonRequiredFor(
          TournamentStatus.ongoing,
          TournamentStatus.cancelled,
          {_org},
        ),
        isTrue,
      );
    });

    test('allowedFrom order: forward, back or reopen, cancel last', () {
      List<StatusActionKind> kinds(TournamentStatus s, Set<StatusActor> a) =>
          StatusRules.allowedFrom(s, a).map((t) => t.kind).toList();

      expect(kinds(TournamentStatus.draft, {_org}), [
        StatusActionKind.submit,
        StatusActionKind.cancel,
      ]);
      expect(kinds(TournamentStatus.pendingApproval, {_org, _adm}), [
        StatusActionKind.approve,
        StatusActionKind.withdraw,
        StatusActionKind.reject,
        StatusActionKind.cancel,
      ]);
      expect(kinds(TournamentStatus.pendingApproval, {_adm}), [
        StatusActionKind.approve,
        StatusActionKind.reject,
        StatusActionKind.cancel,
      ]);
      expect(kinds(TournamentStatus.registrationClosed, {_org}), [
        StatusActionKind.start,
        StatusActionKind.reopenRegistration,
        StatusActionKind.cancel,
      ]);
      expect(kinds(TournamentStatus.draft, {_adm}), [StatusActionKind.cancel]);
    });

    test('forward flag', () {
      final forward = StatusRules.transitions
          .where((t) => t.isForward)
          .map((t) => t.kind)
          .toSet();
      expect(forward, {
        StatusActionKind.submit,
        StatusActionKind.approve,
        StatusActionKind.openRegistration,
        StatusActionKind.closeRegistration,
        StatusActionKind.start,
        StatusActionKind.complete,
      });
    });
  });

  group('actorsFor', () {
    test('organizer, admin and both', () {
      expect(
        StatusRules.actorsFor(
          _user(roles: {TournamentRole.organizer}),
          't1',
        ),
        {_org},
      );
      expect(
        StatusRules.actorsFor(_user(role: AccountRole.moderator), 't1'),
        {_adm},
      );
      expect(
        StatusRules.actorsFor(
          _user(
            role: AccountRole.superAdmin,
            roles: {TournamentRole.organizer},
          ),
          't1',
        ),
        {_org, _adm},
      );
    });

    test('suspended or signed-out user has no actions', () {
      expect(StatusRules.actorsFor(null, 't1'), isEmpty);
      final suspended = _user(
        role: AccountRole.superAdmin,
        roles: {TournamentRole.organizer},
        suspended: true,
      );
      final actors = StatusRules.actorsFor(suspended, 't1');
      expect(actors, isEmpty);
      for (final s in TournamentStatus.values) {
        expect(StatusRules.allowedFrom(s, actors), isEmpty);
      }
    });

    test('a plain member has no actions', () {
      expect(StatusRules.actorsFor(_user(), 't1'), isEmpty);
    });
  });

  group('reasons', () {
    test('isValidReason edge cases', () {
      expect(StatusRules.isValidReason(null), isFalse);
      expect(StatusRules.isValidReason(''), isFalse);
      expect(StatusRules.isValidReason('123456789'), isFalse);
      expect(StatusRules.isValidReason('1234567890'), isTrue);
      expect(StatusRules.isValidReason('          '), isFalse);
      expect(StatusRules.isValidReason('  123456789  '), isFalse);
      expect(StatusRules.isValidReason('  1234567890  '), isTrue);
      expect(StatusRules.isValidReason('কমপক্ষে দশ অক্ষর'), isTrue);
    });

    test('cleanReason sanitises and limits to 300', () {
      expect(StatusRules.cleanReason('  a\n\tb   c  '), 'a b c');
      expect(StatusRules.cleanReason(null), '');
      expect(StatusRules.cleanReason('x' * 400).length, 300);
    });
  });

  group('effectiveStatus', () {
    final now = DateTime(2026, 6, 1, 12);

    test('published opens at the opening time', () {
      expect(
        StatusRules.effectiveStatus(
          status: TournamentStatus.published,
          now: now,
          registrationOpensAt: now,
        ),
        TournamentStatus.registrationOpen,
      );
      expect(
        StatusRules.effectiveStatus(
          status: TournamentStatus.published,
          now: now,
          registrationOpensAt: now.add(const Duration(minutes: 1)),
        ),
        TournamentStatus.published,
      );
      expect(
        StatusRules.effectiveStatus(
          status: TournamentStatus.published,
          now: now,
        ),
        TournamentStatus.published,
      );
    });

    test('registration closes by deadline or team limit', () {
      expect(
        StatusRules.effectiveStatus(
          status: TournamentStatus.registrationOpen,
          now: now,
          registrationDeadline: now,
        ),
        TournamentStatus.registrationClosed,
      );
      expect(
        StatusRules.effectiveStatus(
          status: TournamentStatus.registrationOpen,
          now: now,
          registeredTeams: 8,
          teamLimit: 8,
        ),
        TournamentStatus.registrationClosed,
      );
      expect(
        StatusRules.effectiveStatus(
          status: TournamentStatus.registrationOpen,
          now: now,
          registrationDeadline: now.add(const Duration(days: 1)),
          registeredTeams: 7,
          teamLimit: 8,
        ),
        TournamentStatus.registrationOpen,
      );
    });

    test('every other status is unchanged', () {
      for (final s in [
        TournamentStatus.draft,
        TournamentStatus.pendingApproval,
        TournamentStatus.registrationClosed,
        TournamentStatus.ongoing,
        TournamentStatus.completed,
        TournamentStatus.cancelled,
      ]) {
        expect(
          StatusRules.effectiveStatus(
            status: s,
            now: now,
            registrationOpensAt: now,
            registrationDeadline: now,
            registeredTeams: 9,
            teamLimit: 8,
          ),
          s,
        );
      }
    });
  });

  group('field locking', () {
    const all = TournamentField.values;
    const open = {
      TournamentField.description,
      TournamentField.images,
      TournamentField.contacts,
      TournamentField.prizes,
      TournamentField.registrationDeadline,
      TournamentField.teamLimit,
    };
    const closed = {TournamentField.contacts, TournamentField.images};

    Set<TournamentField> editable(TournamentStatus s) =>
        all.where((f) => StatusRules.canEdit(s, f)).toSet();

    test('canEdit table', () {
      expect(editable(TournamentStatus.draft), all.toSet());
      expect(editable(TournamentStatus.pendingApproval), isEmpty);
      expect(
        editable(TournamentStatus.published),
        all.toSet()
          ..remove(TournamentField.sport)
          ..remove(TournamentField.format),
      );
      expect(editable(TournamentStatus.registrationOpen), open);
      expect(editable(TournamentStatus.registrationClosed), closed);
      expect(editable(TournamentStatus.ongoing), closed);
      expect(editable(TournamentStatus.completed), isEmpty);
      expect(editable(TournamentStatus.cancelled), isEmpty);
    });

    test('canChangeTeamLimit', () {
      bool can(TournamentStatus s, int cur, int next, int reg) =>
          StatusRules.canChangeTeamLimit(
            status: s,
            current: cur,
            next: next,
            registeredTeams: reg,
          );
      expect(can(TournamentStatus.registrationOpen, 8, 8, 8), isTrue);
      expect(can(TournamentStatus.registrationOpen, 8, 12, 8), isTrue);
      expect(can(TournamentStatus.registrationOpen, 8, 7, 3), isFalse);
      expect(can(TournamentStatus.registrationOpen, 8, 12, 14), isFalse);
      expect(can(TournamentStatus.draft, 8, 16, 0), isTrue);
      expect(can(TournamentStatus.published, 8, 4, 0), isFalse);
      expect(can(TournamentStatus.registrationClosed, 8, 12, 8), isFalse);
      expect(can(TournamentStatus.pendingApproval, 8, 12, 0), isFalse);
    });
  });
}
