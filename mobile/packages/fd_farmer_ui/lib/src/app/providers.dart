import 'package:fd_application/fd_application.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/dialer.dart';

// Every port and device service a screen needs. farmer_app's bootstrap binds them
// (amendment-01 rev 2 §3.1); tests override them with fakes.
Never _unbound(String what) =>
    throw UnimplementedError('$what is bound in farmer_app/lib/bootstrap');

final catalogueProvider = Provider<Catalogue>((ref) => _unbound('Catalogue'));

// The active pack's copy, loaded before the first frame.
final activeCopyProvider = Provider<PackCopy>((ref) => _unbound('PackCopy'));

final voiceProvider = Provider<Voice>((ref) => _unbound('Voice'));

final dialerProvider = Provider<Dialer>((ref) => _unbound('Dialer'));
