import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const opened = CaseOpened(cropId: 'rice', unionId: 'u1');
const leaf = EvidenceAdded(evidenceType: EvidenceType.leafCloseup);
const askMargin = EvidenceRequested(evidenceType: EvidenceType.lesionMargin);
const closed = CaseClosed();

CaseDecision when(
  List<CasePayload> given,
  CaseCommand command, {
  CaseRules? rules,
}) => CaseDecider.decide(
  command,
  CaseDecider.replay(given),
  rules ?? CaseRules(),
);

Matcher accepts(List<CasePayload> events) =>
    isA<CaseAccepted>().having((d) => d.events, 'events', events);

Matcher rejects(CaseRejection reason) =>
    isA<CaseRejected>().having((d) => d.reason, 'reason', reason);

const openCase = OpenCase(cropId: 'rice', unionId: 'u1');
const addLeaf = AddEvidence(evidenceType: EvidenceType.leafCloseup);
const requestMargin = RequestEvidence(evidenceType: EvidenceType.lesionMargin);
const closeCase = CloseCase();

void main() {
  group('opening', () {
    test('a new case opens', () {
      expect(when([], openCase), accepts([opened]));
    });

    test('a case opens only once', () {
      expect(when([opened], openCase), rejects(CaseRejection.alreadyOpened));
      expect(
        when([opened, closed], openCase),
        rejects(CaseRejection.alreadyOpened),
      );
    });

    test('every other command needs an open case', () {
      for (final command in [addLeaf, requestMargin, closeCase]) {
        expect(when([], command), rejects(CaseRejection.notOpen));
      }
    });
  });

  group('an open case', () {
    test('accepts evidence', () {
      expect(when([opened], addLeaf), accepts([leaf]));
    });

    test('accepts an extra evidence ask', () {
      expect(when([opened, leaf], requestMargin), accepts([askMargin]));
    });

    test('closes', () {
      expect(when([opened, leaf], closeCase), accepts([closed]));
    });
  });

  group('a closed case', () {
    test('accepts nothing more', () {
      for (final command in [addLeaf, requestMargin, closeCase]) {
        expect(
          when([opened, leaf, closed], command),
          rejects(CaseRejection.closed),
        );
      }
    });
  });

  group('the extra-ask cap', () {
    test('allows the third extra ask', () {
      expect(
        when([opened, askMargin, askMargin], requestMargin),
        accepts([askMargin]),
      );
    });

    test('refuses a fourth extra ask', () {
      expect(
        when([opened, askMargin, askMargin, askMargin], requestMargin),
        rejects(CaseRejection.extraAskCapReached),
      );
    });

    test('follows a lower cap from the pack', () {
      expect(
        when(
          [opened, askMargin],
          requestMargin,
          rules: CaseRules(maxExtraAsks: 1),
        ),
        rejects(CaseRejection.extraAskCapReached),
      );
    });

    test('does not count the evidence itself as an ask', () {
      expect(
        when([opened, leaf, leaf, leaf, leaf], requestMargin),
        accepts([askMargin]),
      );
    });
  });

  group('replay', () {
    test('folds past events into the case state', () {
      final state = CaseDecider.replay([opened, leaf, askMargin, leaf]);
      expect(state.status, CaseStatus.open);
      expect(state.evidenceCount, 2);
      expect(state.extraAsks, 1);
    });

    test('starts from a case that is not opened', () {
      expect(CaseDecider.replay([]).status, CaseStatus.notOpened);
    });

    test('ignores events whose payload is not typed yet', () {
      final before = CaseDecider.replay([opened, leaf]);
      final after = CaseDecider.replay([
        opened,
        leaf,
        const UntypedPayload(CaseEventType.actionTaken, {'step': 1}),
      ]);
      expect(after.status, before.status);
      expect(after.evidenceCount, before.evidenceCount);
      expect(after.extraAsks, before.extraAsks);
    });
  });
}
