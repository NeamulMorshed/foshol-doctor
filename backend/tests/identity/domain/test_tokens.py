from fasol_api.identity.domain.tokens import (
    CODE_ALPHABET,
    new_enrolment_code,
    new_token,
    normalise_code,
    sha256_hex,
)


def test_sha256_hex_matches_a_known_vector():
    assert sha256_hex("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"


def test_tokens_carry_at_least_256_bits_and_differ():
    first, second = new_token(), new_token()
    assert len(first) >= 43
    assert first != second


def test_enrolment_codes_avoid_look_alike_characters():
    assert not set("01IOL") & set(CODE_ALPHABET)
    code = new_enrolment_code()
    assert len(code) == 10
    assert set(code) <= set(CODE_ALPHABET)


def test_codes_are_normalised_before_hashing():
    assert normalise_code(" abcd-efgh 23 ") == "ABCDEFGH23"
