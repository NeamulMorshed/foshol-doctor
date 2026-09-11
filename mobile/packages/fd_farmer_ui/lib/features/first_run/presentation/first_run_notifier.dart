import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/providers.dart';

// The MVP's one crop (plan §2.4). A pack-declared crop list comes with the second crop.
const pilotCrop = 'rice';

enum FirstRunStep { role, district, upazila, union, camera }

final class FirstRunState {
  const FirstRunState(this.step, {this.role, this.district, this.upazila});

  final FirstRunStep step;
  final ProfileRole? role;
  final Place? district;
  final Place? upazila;
}

final firstRunProvider = NotifierProvider<FirstRunNotifier, FirstRunState>(
  FirstRunNotifier.new,
);

// One question per screen (flows §2). A question with one possible answer is answered
// for the farmer: every screen that isn't a diagnosis is a screen where someone leaves.
class FirstRunNotifier extends Notifier<FirstRunState> {
  PackCopy get _copy => ref.read(activeCopyProvider);

  @override
  FirstRunState build() => const FirstRunState(FirstRunStep.role);

  void chooseRole(ProfileRole role) =>
      state = _answerSingles(FirstRunState(FirstRunStep.district, role: role));

  void chooseDistrict(Place district) => state = _answerSingles(
    FirstRunState(FirstRunStep.upazila, role: state.role, district: district),
  );

  void chooseUpazila(Place upazila) => state = FirstRunState(
    FirstRunStep.union,
    role: state.role,
    district: state.district,
    upazila: upazila,
  );

  Future<void> chooseUnion(Place union) async {
    final profile = await ref.read(completeFirstRunProvider)(
      role: state.role!,
      language: _copy.language,
      unionId: union.id,
      cropId: pilotCrop,
    );
    ref.read(activeProfileProvider.notifier).set(profile);
    state = FirstRunState(FirstRunStep.camera, role: state.role);
  }

  FirstRunState _answerSingles(FirstRunState s) => switch (s.step) {
    FirstRunStep.district when _copy.districts.length == 1 => _answerSingles(
      FirstRunState(
        FirstRunStep.upazila,
        role: s.role,
        district: _copy.districts.single,
      ),
    ),
    FirstRunStep.upazila when s.district!.children.length == 1 => FirstRunState(
      FirstRunStep.union,
      role: s.role,
      district: s.district,
      upazila: s.district!.children.single,
    ),
    _ => s,
  };
}
