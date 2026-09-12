import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'every key a helper builds is in UiKeys.all, so the pack must have it',
    () {
      final built = [
        for (var n = 1; n <= Incidence.maxPlants; n++) UiKeys.incidencePlant(n),
        for (
          var checked = Incidence.minPlants;
          checked <= Incidence.maxPlants;
          checked++
        )
          for (var affected = 0; affected <= checked; affected++)
            UiKeys.incidenceSentence(
              Incidence(checked: checked, affected: affected),
            ),
        for (final urgency in Urgency.values) UiKeys.urgency(urgency),
        for (final outcome in Outcome.values) ...[
          UiKeys.followUpAnswer(outcome),
          UiKeys.outcomeResponse(outcome),
        ],
      ];

      expect(UiKeys.all, containsAll(built));
      expect(
        UiKeys.all.toSet(),
        hasLength(UiKeys.all.length),
        reason: 'no key twice',
      );
    },
  );
}
