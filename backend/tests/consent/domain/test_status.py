from fasol_api.consent.domain.status import CONSENT_TYPES, is_consented


def test_only_a_grant_without_any_withdrawal_is_consent():
    assert is_consented(["granted"])
    assert not is_consented([])
    assert not is_consented(["withdrawn"])


def test_a_withdrawal_is_final_in_any_order():
    assert not is_consented(["granted", "withdrawn"])
    assert not is_consented(["withdrawn", "granted"])
    assert not is_consented(["granted", "withdrawn", "granted"])


def test_the_wire_types_map_to_kinds():
    assert CONSENT_TYPES == {"consent_granted": "granted", "consent_withdrawn": "withdrawn"}
