// UUID strings on the wire; distinct types in code, at no runtime cost.
extension type const EventId(String value) implements String {}

extension type const CaseId(String value) implements String {}

extension type const ProfileId(String value) implements String {}

extension type const OrganizationId(String value) implements String {}

extension type const DeviceId(String value) implements String {}

extension type const FieldId(String value) implements String {}
