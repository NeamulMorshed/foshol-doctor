import 'package:fd_data/fd_data.dart';
import 'package:fd_port_contracts/fd_port_contracts.dart';

void main() {
  late FasolDatabase db;

  profileStoreContract('DriftProfileStore', () async {
    db = FasolDatabase.memory();
    return DriftProfileStore(db);
  }, dispose: () => db.close());
}
