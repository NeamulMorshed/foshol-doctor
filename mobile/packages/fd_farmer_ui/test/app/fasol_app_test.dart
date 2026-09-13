import 'package:fd_farmer_ui/src/app/fasol_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  // A notification tap can arrive before the router has a route; the listener that
  // asks where the router is must not throw (F9).
  test('with no route yet, the location is empty, never a throw', () {
    expect(currentLocation(RouteMatchList.empty), isEmpty);
  });
}
