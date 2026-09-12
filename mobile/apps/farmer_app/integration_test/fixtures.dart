// GENERATED FILE — do not hand-edit.
//
// Embeds the three synthetic fixture JPEGs and reference.json from
// mobile/packages/fd_inference_litert/test/fixtures/ as base64, so the
// on-device integration test in this directory can use them without
// reading host files (an integration_test target only sees the app's own
// assets and the device filesystem, never the host's test/fixtures/).
//
// Each embed's sha256 sits next to its base64 below. `model_litert_test.dart`
// decodes the base64 and checks it against that adjacent sha256 — this
// catches the base64 and sha256 disagreeing with each other (a corrupted or
// mistyped embed), but since both values were pasted in from the same
// generation run, it can NOT by itself prove this whole file is still
// current against `test/fixtures/`. That freshness check lives in
// `mobile/apps/farmer_app/test/embedded_fixtures_test.dart` (a host test, run
// by `flutter test` / CI): it reads the real files from
// `test/fixtures/` directly and asserts both their sha256 and their exact
// bytes match what's embedded below.
//
// Generated with (from the repo root, any Python with only the stdlib):
//
//   python3 - <<'PY'
//   import base64, hashlib, pathlib
//   fixdir = pathlib.Path('mobile/packages/fd_inference_litert/test/fixtures')
//   for name in ['synthetic-1.jpg', 'synthetic-2.jpg', 'synthetic-3.jpg', 'reference.json']:
//       data = (fixdir / name).read_bytes()
//       print(name, len(data), hashlib.sha256(data).hexdigest())
//       print(base64.b64encode(data).decode('ascii'))
//   PY
//
// then paste each file's base64 and sha256 into the tables below. Do not
// modify mobile/packages/fd_inference_litert/test/fixtures/ itself (Task 5
// ruling 1) — regenerate this file from it instead.

/// One embedded fixture JPEG, as base64, with the sha256 it was generated
/// from alongside it. `model_litert_test.dart` decodes [base64] and checks
/// the result's sha256 against [sha256] — catching the two disagreeing with
/// each other, not this file going stale against the real
/// `test/fixtures/` file (see `test/embedded_fixtures_test.dart` in
/// `farmer_app` for that check).
class EmbeddedFixture {
  const EmbeddedFixture({
    required this.name,
    required this.base64,
    required this.sha256,
  });

  final String name;
  final String base64;
  final String sha256;
}

const fixtureJpegs = <EmbeddedFixture>[
  EmbeddedFixture(
    name: 'synthetic-1.jpg',
    sha256: '8e844c04de4cb59fe124913a4ccfdd647cd7f9f74a65624df0e5e37d72a9b193',
    base64:
        '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAMCAgMCAgMDAwMEAwMEBQgFBQQEBQoHBwYIDAoMDAsKCwsNDhIQDQ4RDgsLEBYQERMU'
        'FRUVDA8XGBYUGBIUFRT/2wBDAQMEBAUEBQkFBQkUDQsNFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQU'
        'FBQUFBQUFBT/wAARCADwAUADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUF'
        'BAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVW'
        'V1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi'
        '4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAEC'
        'AxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVm'
        'Z2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq'
        '8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD8/RFUgiqyIfaniH2r/UKrM+Ip1CsIqeIfarIh9qkEPtXk1ZnqU6hVEVPENWlh9qeIfavI'
        'qzPUp1CqIqkEVWRD7U8Q+1eRVmenTqFYRU8RVZEPtUgh9q8irM9SnUKoip4iq0sPtTxF7V5NWZ6lOoVRFTxFVoQ+1PEPtXkVZnqU'
        '6hWEVPEVWVh9qeIfavHqzPUp1CsIqeIqtCH2p4h9q8irM9SnUKoip4iq0IfaniH2ryasz06dQrCKniKrIh9qkEPtXkVZnqU6hVEV'
        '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',
  ),
  EmbeddedFixture(
    name: 'synthetic-2.jpg',
    sha256: 'dc1cdeade09c941502965bef369bb7e273497d8075df8bb7976976f7689b55da',
    base64:
        '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAMCAgMCAgMDAwMEAwMEBQgFBQQEBQoHBwYIDAoMDAsKCwsNDhIQDQ4RDgsLEBYQERMU'
        'FRUVDA8XGBYUGBIUFRT/2wBDAQMEBAUEBQkFBQkUDQsNFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQU'
        'FBQUFBQUFBT/wAARCAFAAPADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUF'
        'BAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVW'
        'V1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi'
        '4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAEC'
        'AxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVm'
        'Z2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq'
        '8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD8/FjqRY6mWOpFjr/UGtI+NozIVjqVY6mWOpFjrwK0j26MyFY6kWOpljqRY68GtI9ujMhW'
        'OpFjqZY6kWOvArSPaozIljqRY6mWOpFjrwa8j26MyFY6kWOphHUix14FeR7VGZEsdSLHUqx1KsdeBXke1RmQrHUix1MsdSLHXg15'
        'Ht0ZkKx1KsdSrHUqx14NeR7VGZCsdSLHUyx1IsdeDXke3RmQrHUix1MsdSCOvArSPaozIljqRY6mWOpFjrwa0j26MyFY6kWOpljq'
        'RY68CtI9qjMiWOpFjqVY6lWOvBrSPaozIVjqRY6mWOpFjrwK0j26Mzw9Y/apFj9qmWOpFjr/AGfrSP8AH6jMhWP2qVY/apVjqRY6'
        '8GtI9ujMiWP2qRY/apljqRY68CtI9qjMhWP2qRY/apljqRY68GvM9ujMiWP2qRY/apljqRY68GtI9qjMhWP2qRY/apljqRY68CvI'
        '9ujMhWP2qVY/apVjqVY68CvI9qjMhWP2qRY/apljqRY68GvM9ujMhWP2qVY/apVjqRY68GvI9qjMiWP2qRY/apljqRY68CvI9qjM'
        'hWP2qRY/apljqRY68GvM9ujMiWP2qRY/apljqRY68GtI9qjMhWP2qRY/apljqRY68CtI9ujMiWP2p6x+1TLHUqx14NaR7VKZCsft'
        'Uix+1TLHUix14FaR7dKZ4esdSLFUwjqRY/av9n60j/H6jMiWOpFjqVYqkWP2rwK0j2qUyJY6kWOpljqRY/avBrSPbozIVi9qlWP2'
        'qVY6kWP2rwa0j2qMyJY6kWOpVj9qlWOvArzPbozIVj9qkWOpli9qkWOvBryPaozIljqRY/apVj9qlWP2rwK8j26MyFY6kWL2qYR1'
        'IsftXg15HtUZkKx1KsftUqxVKsdeBXke3RmQrHUix1MsftUixe1eDXke1RmQrH7VIsdTLHUix14FaR7dGZEsftUixVKsdSrHXg1p'
        'HtUZkKx+1SLH7VMsXtUix14NaR7dGZEsftUix+1SrH7VIsftXgVpHtUZkSx1IsdTLHUix+1eDWke1RmeHrHUix1MsftUix+1f7PV'
        'pH+P9GZEsdSLHUyx+1SLH7V4NaR7VGZCsdSLHUyx+1SLH7V4NaR7dGZCsdSLHUyx+1SrH7V4FeZ7VGZCsdSLHUyx+1SLH7V4NaR7'
        'dGZCsdSrHUqx+1SLH7V4NeR7VGZCsdSrHUyx+1SLH7V4FeZ7VGZCsdSLHUwj9qkWP2rwK8j26MyFY6lWOpVj9qlEftXg15ntUZkK'
        'x1IsdTLH7VIsftXgV5Ht0ZkKx1IsdTLH7VIsftXg15ntUZkSx1IsdTLH7VIsftXg15Ht0ZkKx1IsdTLH7VIsftXgVpHtUZkSx1Is'
        'dTLH7VIsftXg1pHt0ZkKx1IsdTLH7VIsftXg1pHtUZnh6x1IsdTLHUix+1f7PVpH+P1KZEsdSLHUyx1IsftXg1pnt0pkIjqRY6mW'
        'OpFjrwK0j2qMyFY6kWOpljqVY68GtI9ujMhWOpFjqYR+1SLHXg15HtUZkKx1IsdTLHUqx14FeR7dGZAsdSrHUyxe1SLHXg15HtUZ'
        'kKx1II6mWP2qRYvavAryPaozIVjqVY6lWOpVj9q8CvI9ujMhWOpFjqZYqkEftXg15Ht0ZkKx1IsdTLHUqx14NeR7VGZCsdSCOplj'
        '9qkWOvArSPaozIVjqRY6mWP2qRY68GtI9ujMiWOpFjqZYqkWP2rwa0j2qMyFY6kWOplj9qkWL2rwK0j26Uzw9YvapFjqZY6kWOv9'
        'n60j/H6jMiWL2p6x+1TrHUix14FaR7dGZCsftUixe1TLHUix14NaR7VGZCsftUix+1TLHUqx14NeZ7VGZCsdSLH7VMsdSLHXgVpH'
        't0ZkKx1IsftUyx1IsdeDXme3RmQrH7VKsVTLHUix14NeZ7VGZCsdSCOpljqRY68CvI9qjMhWKpVj9qlWOpVjrwa8j26MyFY6kWL2'
        'qZY6kWOvAryPaozIVj9qkWOpljqRY68CvM9ujMiWP2qQR1MsdSLHXg1pHtUZkKx1IsdTLHUix14NaR7dGZCsftUqx1MsdSCOvArS'
        'PaozIVj9qkWOpljqRY68GtI9qjM8PEftUix+1TLHUix1/s9Wkf4/0pkSx+1SLH7VMsdSLHXg1pHtUZkKx+1SLH7VMsdSLHXg1pHt'
        '0ZkKx+1SrH7VKsdSrHXgVpHtUZkKx+1SLH7VMsdSLHXg15Ht0ZkKx+1SrH7VKsdSLHXg15HtUZkSx+1SLH7VMsdSLHXgV5Ht0ZkK'
        'x+1SLH7VMsdSLHXg15ntUZkKx+1SrH7VKsdSrHXg15Ht0ZkKx+1SLH7VMsdSLHXgV5HtUZkKx+1SrH7VKsdSrHXgV5HtUZkKx+1S'
        'LH7VMsdSLHXg1pHt0ZkKx+1SLH7VMsdSLHXgVpHtUZkSx+1SLH7VMsdSLHXg1pHt0ZkKx+1SLH7VMsdSLHXg1pHtUpnh4jqRYqmW'
        'P2qRY6/2erSP8f6MyJY/apFjqZY6kWOvBrSPaozIVj9qkWP2qZY/apFjrwK0j2qMyJY6kWL2qUR1KsftXg15Ht0ZkKx1IsftUyxV'
        'IsftXg1pHtUZkKx1KsftUqx1IsftXgV5Ht0ZkSxe1SLH7Vq6B4dvvE2rQabpsH2m9n3eXFvVN21Sx5YgDgE8muyX4C+OB/zA/wDy'
        'bg/+Lr4bNM+yrLaio47F06U2rpTnGLttezadrpq/kz2KVWMd2eeLHUqxV6CPgP43H/MD/wDJuD/4upB8CfGw/wCYJ/5Nwf8AxdfK'
        'VuK8ge2YUf8AwbD/AOSPXpYmmt5L7zz5Y/apBHXoA+BfjUf8wT/ybg/+LqprXwo8T+HNLm1HUdL+z2cO3zJPtETYywUcKxPUjtXk'
        'viPJ6840qWMpSlJ2SVSDbb2SSerfQ9ihi6LaSmr+qOOWOpFj9qmWOpFj9qdeR9HRmQrHUqxe1SrHUqx+1eBXke1RmQrFUix+1TLH'
        'UgjrwK8j26MyFY6lWOpVjqRYvavBrSPaozIljqRY6mWOpFirwK0j2qMyFY6kWKpli9qkWOvBrSPbozPEFjp6x1MsftUix+1f7P1p'
        'H+P1GZEsdSLHUyx+1SLH7V4NeR7dGZCsdSLHUyx+1SLH7V4FaR7VGZCsdSrHUyx+1SLH7V4FaR7dGZCsdSLHUyx+1SLH7V4NeR7V'
        'GZCsdSrHUqx+1SrH7V4NeZ7VGZ23wJTHxU0Q/wDXf/0RJX1vXyh8Dk2/FDRT/wBd/wD0RJX1fX8I+NrvxHQ/68x/9LqHot3Ciiiv'
        '58EFcR8ahn4Z6yP+uP8A6Ojrt64r4yjPw21gf9cf/RyV9Dw7/wAjrBf9faf/AKWjpwulen6r8z5aWOpFjqZY/apFj9q/tavI/UaM'
        'yFY6lWOpVj9qlWP2rwa8z26MyFY6kWOplj9qkEftXgV5HtUZkKx1KsdSrH7VIsftXgVpHt0ZkSx1IsdTLH7VIsftXg1pHtUpkKx1'
        'IsdTLH7VIsftXg1pHt0pniCx09Y6mEdSrH7V/s/Wkf4/UpkKx1IsdTLF7VIsdeDWme1SmQrHUix1MsXtUix14FeR7dKZCsdSrHUy'
        'x+1SLF7V4FaR7VGZCsdSLHUyx1IsftXg15nt0ZkIjqVY6lWOpVjrwK8j2qMzsfgmmPibox/67f8AomSvqivl/wCDCbfiTo5/67f+'
        'iXr6gr+GPGp34ho/9eY/+l1D2abvEKKKK/ATUK434wDPw61Yf9cf/RyV2Vcf8Wxn4e6qP+uX/o1K+g4e/wCRzg/+vtP/ANLR0YfS'
        'tD1X5nzSsdSLHUyxVIsdf2ZXkfolGZCsdSrHUyx1IsXtXg15Ht0ZkKx1IsdTLHUix+1eBXke1RmQrHUix1MsdSiP2rwK0j2qMyFY'
        '6kWOpljqRY68GtI9ujMhWOpBHUyx+1SLHXgVpHtUZnh6x1IsftUwjqRY6/2grSP8f6MyJY6kWOpljqRY68CtI9qjMhEftUix1Msd'
        'SLHXg1pHt0ZkKx+1SrHUyx1IsdeBXke1RmQrF7VIsdTLHUix14FeR7VGZCsdSrFUqx1KsdeDXke3RmdZ8HUx8RtIP/Xb/wBEvX0z'
        'Xzd8IUx8QtJP/XX/ANEvX0jX8P8AjM78QUf+vMf/AEuofRYd3gFFFFfgp1BXJfFcZ8A6oP8Arl/6NSutrlPikM+BNTH/AFy/9GpX'
        'v5B/yOMH/wBfaf8A6Ujaj/Fj6o+eFjqRY6mWOpBHX9hV5H3FGZCsftUqx1MsdSLHXgV5ntUZkKxe1SLH7VMsdSLHXg1pHt0ZkKx1'
        'IsXtUyx1KsdeBXke1SmQrHUixe1TLHUix14FaZ7dKZCsftUgjqZY6kWOvBrSPapTPD1j9qkWP2qdY6esdf7P1pH+P1KZEsftUix+'
        '1TLHUix14NaR7dKZCsftUix+1TLHUix14NaR7VGZEI/apFj9qmWOpFjrwK8j26MyFY/apFj9qmWOpFjrwK8z2qMyFY/apVj9qlWO'
        'pVjrwa8j26My34c1m48Naxb6lapG88O7asoJU5UqcgEHoT3rtx8bteP/AC6ad/37k/8Ai64FY6kWOvz3OOHspzessRj8PGpNKyb3'
        'tdu33t/ee5QrSSsmd6PjXrp/5dNP/wC/cn/xdPHxp10/8umn/wDft/8A4uuDWOpVjr5Crwdw9HbBw/H/ADPYpTvudyPjNrh/5ddP'
        '/wC/b/8AxdUtc+JWq+ItKn0+5t7RIZtu5okYMMMGGMsR1FcusdSLHXmf6s5Lhqka1HDRUotNPs1qmevRULp2IVj9qkWP2qZY6kWO'
        'uqvM9+jMiWP2qRY/apVjqVY68GvI9qjMhWP2qRY/apljqRY68GtI9qjMiWP2p6x+1TLHUqx14FaR7dGZCsftUix+1TLHUix14FeR'
        '7VGZCsftUix+1TLHUix14NaR7dGZ4gsdSLF7VKsftUix1/s/Wkf4/UZkSxVIsdTLHUix14NaR7dGZCsXtUix1MsdSLHXgVpHtUZk'
        'QjqRY6lWP2qVYq8GvI9qjMhWP2qRY6mWL2qRY68CvI9ujMiWP2qRY6lWP2qVY68CvI9qjMhWOpFj9qmEdSLH7V4NeR7dGZCsdSrH'
        '7VKsVSrHXgV5HtUZkKx+1SLHUyx+1SLF7V4NeR7dGZCsftUix1MsftUix14NeR7VGZEsftUixVKsftUqx14FaR7dGZCsftUgjqZY'
        'vapFjrwa8j2qMyJY6kWP2qVY/apFj9q8GtI9ujMiWOpFjqZY6kWP2rwK0j2qMyFY6lWP2qVYqkEdeDWke1RmeICOpFjqZY/apFj9'
        'q/2frSP8f6UyFY6kWOplj9qkWP2rwK0j2qMyFY6kWOplj9qlWP2rwa0j26MyFY6kWOplj9qkWP2rwK0j2qMyFY6kWOplj9qkWP2r'
        'wa8j26MyFY6lWOplj9qkWP2rwK8j2qMyFY6kWOplj9qkWP2rwK8j2qMyFY6lWOpVj9qlWP2rwa8z26MyFY6kWOplj9qkWP2rwa8j'
        '2qMyFY6kWOplj9qlWP2rwK8j26MyFY6kWOplj9qkWP2rwa8j2qMyFY6kWOplj9qkWP2rwa0j26MyFY6lWOplj9qkWP2rwK0j2qMy'
        'FY6kWOplj9qkWP2rwa0j26MyFY6kWOplj9qkEftXg1pHtUpniCx1IsdTLHUix+1f7PVpH+P9GZCI6kWOpljqRY/avBrSPaozIVjq'
        'RY6nWOpFjrwK0j2qMyFY6kWOphHUix+1eDWke3RmQrHUix1MsdSrH7V4NeZ7VGZAsdSrHUyxe1SLHXgV5Ht0ZkKx1IsdTLH7VIsV'
        'eBXke1RmQrHUqx1KI6lWOvBryPbozIVjqRY6mWKpFj9q8CvM9qjMhWOpFjqZY/apVjrwa8z2qMyFY6kWOplj9qkWOvBrSPbozIVj'
        'qRY6mWP2qRY/avArzPbozIVjqVY6mWL2qRY/avBrSPaozIVjqRY6mWP2qRYvavBrSPaozIVjqRY6nWOpFj9q8CtI9ujM8PWKnrH7'
        'VOsdSLHX+z9aZ/j9SmQrH7VIsVTLHUix14FaR7dGZCsdSLH7VMsdSrHXg1pHtUZkKx1IsftUwjqRY68GtI9ujMhWOpFjqZY6kWOv'
        'AryPaozIRH7VKsVTLHUix14NeR7VGZCsftUix1MsdSLHXg15Ht0ZkKxe1SrH7VKI6lWOvAryPbozIVjqRYvapljqRY68CvI9qjMh'
        'WOpVjqVY6lWOvBryPaozIVjqQR+1TLHUix14FeR7dGZCsdSLHUyx1IsdeDWke1RmQrHUqx1MsdSCOvBrSPbozIVj9qkWOpljqRY6'
        '8CtM9qlMhWP2qRY/ap1jqRY68GtI9ulM8PWP2qRY/aphHUix1/s9Wkf4/UZkKx+1SLH7VMsdSLHXg1pHtUZkKx+1SrH7VKsdSrHX'
        'g1pHt0ZkKx+1SLH7VMsdSLHXgV5HtUZkKx+1SLH7VMsdSLHXg15nt0ZkSx+1SLH7VMsdSLHXg15HtUZkIj9qkWP2qZY6kWOvArzP'
        'bozIVj9qlEftUqx1KsdeDXke1RmQrH7VIsftUyx1IsdeBXme3RmQrH7VKsftUqx1KsdeBXke1RmQrH7VIsftUyx1IsdeDWke1RmQ'
        'rH7VIsftUyx1IsdeDXme3RmRLH7VIsftUyx1IsdeBWke1RmQrH7VIsftUyx1IsdeDWke3RmQrH7VIsftUyx1KsdeDWke1RmeHrH7'
        'VIsdTLHUix1/s9Wkf4/0ZkKx+1SLH7VMsftUix+1eDWke1RmRLHUixe1SrH7VKsftXgVpHtUZkKx1IsdTLFUix+1eDWke3RmQrHU'
        'qx1KsdSLH7V4NaR7VGZEsXtUix+1SrHUqx14FeR7dGZCsdSrFUqx+1SLHXg15HtUZkKx+1SiOpVi9qlWOvAryPbozIVj9qkWP2qZ'
        'Y/apFjrwa8j2qMyFY6lWL2qVY6lWP2rwK8j26MyFY6kWP2qZY6kWOvBrzPaozIVj9qlWOpVj9qkWL2rwK0j26MyJY/apFjqZY6kW'
        'OvBrSPaozIVj9qkWKpljqRY68GtI9ulMiWP2qQR1KsVSLHXgVpHtUpniCx1IsdTLH7VIsftX+z9aR/j9RmQrHUix1MsftUix+1eB'
        'Wke3SmRLHUix1MsftUix+1eDWke1RmQrHUix1MsftUix+1eBWke3RmQrHUqx1KsftUix+1eDXme1RmRLHUix1MsftUix+1eDXke3'
        'RmQrHUix1MsftUix+1eBXke1RmQrHUqx1KsftUqx+1eDXme1RmQrHUix1MsftUix+1eDXke3RmQrHUqx1KsftUqx+1eBXke1RmQr'
        'HUix1MsftUix+1eBWke3RmQrHUix1MsftUix+1eDXme1RmRLHUix1MsftUix+1eDWke3RmQrHUix1MsftUix+1eBWke1RmRLHUix'
        '1MsftUix+1eDWke3RmeHrHUix1MsVSLHX+z9aR/j9RmQrHUix1MsftUix14FaR7dGZCsdSrHUyx+1SLF7V4FaR7VGZCsdSLHUyx1'
        'IsftXg1pntUZkIjqVY6lWOpVj9q8GtI9ujMhWOpFjqZY6kWOvAryPaozIVjqRY6mEftUqx14NeZ7dGZCsdSLHUyx1IsdeDXke1Rm'
        'QrHUix1MsVSLHXgV5nt0ZkKx1KI6mWP2qRYvavBryPaozIVjqRY6mWOpFjrwK8j2qMyFY6kWOpliqVY/avBrSPbozIVjqRY6mWOp'
        'FjrwK0j2qUyFY6kWOpljqRY68GtM9ujMiWOpFjqZY/apFjrwa0j2qMz/2Q==',
  ),
  EmbeddedFixture(
    name: 'synthetic-3.jpg',
    sha256: '8be2e7e114225905df249134ba357bbb35db2d99a1ffc9e7a5905e0f4eadcc20',
    base64:
        '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAMCAgMCAgMDAwMEAwMEBQgFBQQEBQoHBwYIDAoMDAsKCwsNDhIQDQ4RDgsLEBYQERMU'
        'FRUVDA8XGBYUGBIUFRT/2wBDAQMEBAUEBQkFBQkUDQsNFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQU'
        'FBQUFBQUFBT/wAARCAEOAWgDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUF'
        'BAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVW'
        'V1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi'
        '4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAEC'
        'AxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVm'
        'Z2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq'
        '8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD8/BFTxFVkQ08RV/qJUmfEU6hWEVOEVWhFTxFXl1JnpU6hVEVPEVWRFTxDXl1Jno06hWEV'
        'PEVWRFTxFXl1JnpU6hVEVPEVWhFThD7V5VSZ6VOoVhFTxFVkRU8RV5dSZ6NOoVhFThFVoRU8RV5dSZ6VOoVRFTxFVoQ04RV5dSZ6'
        'NOoVhFTxFVkRU8RV5VSZ6VOoVRFTxFVoRU8RV5dSZ6VOoVRFTxFVkRU8RV5VSZ6NOoVhFThFVoRU8RV5dSZ6VOoVRFTxFVoRU4RV'
        '5dSZ6NOoVhFTxFVkRU8RV5dSZ6VOoVRFTxFVoQ+1PEVeXUmelTqFURU8RVZEVPEVeVUmejTqFYRU4RVaEXtTxDXl1JnpU6hVEVPE'
        'VWhFThFXl1JnpU6hWEVPEVWRFTxFXl1Jno06hVEVPEVWhFTxFXlVJnpU6hVEVPEVWhFThFXl1Jno06hWEVOEVWhFTxFXl1JnpU6h'
        'VEVFXRFRXmynqd8amh4eI/aniP2qyIqeIq/2uqTP8badQrCP2pwj9qsiKniKvLqTPSp1CsI/aniP2qyIqeIq8qpM9GnUKwj9qeI/'
        'arIipwiry6kz0qdQrCP2p4j9qsiKniKvLqTPSpzKwj9qeI/arIip4iry6kz0adQrCP2p4j9qsCKniKvLqTPSp1CsI/aniP2qyIae'
        'Iq8qpM9GnUKwj9qeI/arIipwiry6kz0qdQriP2pwj9qsiKniKvKqTPRp1CsI/aniP2qyIqeIq8upM9KnUKwj9qcI/arIip4iry6k'
        'z0qdQrCP2p4j9qsiKniKvKqTPSp1CsI/aniP2qyIqcIq8upM9GnMriP2pwj9qsiKniKvLqTPSpzKwj9qeI/arIip4iry6kz0adQr'
        'CP2pwj9qsiKniKvLqTPSpzKwj9qeI/arIip4h9q8qpM9KnUKwj9qeI/arIipwiry6kz0adQrCP2p4j9qsiKniKvLqTPSp1CsI/an'
        'iP2qyIqeIq8upM9KnUKwj9qeI/arAip4iry6kz0adQriP2oq2IaK82U9T0I1NDxARU8RVYEVPEVf7W1Jn+NlOZXEVOEVWRFTxFXl'
        '1JnpU5lYRU8RVYEVPEVeXUmejTmVxFTxFVgRU8RV5dSZ6VOZXEVOEVWRFThFXlVJnpU6hXEVPEVWBFTxFXl1Jno05lcRU8RVYEVP'
        'EVeXUmelTmVhFTxFVgQ08RV5dSZ6VOoVxFTxFVgRU8RV5dSZ6NOZXEVOEVWRFTxD7V5dSZ6VOoVhFTxFVgRU8RV5VSZ6NOZXEVPE'
        'VWBFTxDXlVJnpU6hWEVPEVWRFThFXl1Jno05lcRU8RVYEVPEVeXUmelTmVxFThFVkRU8RV5dSZ6VOZWEVPEVWBFTxFXlVJnpU6hX'
        'EVPEVWBFTxDXl1Jno05lYRU8RVZEVOEVeXUmelTqFcRU8RVYEVPEVeXUmejTmVxFThFVkRU8RV5VSZ6VOoVhFTxFVgRU8RV5dSZ6'
        'VOZXEVPEVWBDTxFXl1Jno05lcRUVbEVFedKep6Eamh4gIvaniKrAip4ir/a2pM/xsp1CsIqeIqsiKniKvLqTPSpzKwip4iqwIqeI'
        'q8qpM9GnMriKnCKrIip4iry6kz0qcysIaeIqsiKnCKvLqTPSpzK4ip4iqwIqeIq8upM9GnMrCKniKrIip4iry6kz0qdQrCKniKrA'
        'ip4iryqkz0acyuIqcIqsiKniKvLqTPSpzKwip4iqwIqeIq8upM9KnMriKniKrAip4iry6kz0acysIaeIqsiOnCKvKqTPSp1CuIqe'
        'IqsCKniKvKqTPSp1CuIqcIqsiKniOvLqTPRpzKwip4iqyIqcIq8upM9KnUK4ip4iqwIqeIq8upM9GnMrCKniKrIjp4iry6kz0qdQ'
        'rCKniKrAip4iryqkz0qcyuIqeIqsCKniKvLqTPRpzKwip4iqyIqcIq8upM9KnMriKniKrAip4iry6kz0qcysIqeIqsiKniKvLqTP'
        'Rp1CsIqKtiKivNlPU9CM9DxARU8RVZEVPEdf7W1Jn+NlOoVhFTxFVkR+1PEftXl1JnpU6hWEVOEVWRHTxHXl1Jno06hWEVPEVWRH'
        'TxH7V5dSZ6VOoVhFTxFVkR+1OEVeVUmelTqFYRU8RVZEdPEftXl1Jno06hWEVPEVWRH7U8R15dSZ6VOoVRFTxFVkRU8R+1eXUmel'
        'TmVhFTxFVkR+1PEftXl1Jno06hWEVOEVWhHThFXl1JnpU6hWEVPEVWRH7U8R+1eVUmejTqFYRU8RVZEftTxHXl1JnpU6hVEVPEVW'
        'hHThH7V5dSZ6VOoVhFTxDVkR+1PEdeVUmejTqFYRU4RVaEVOEftXlVJnpU6hWEVPEVWRHTxH7V5dSZ6VOoVhFTxFVkR08RV5dSZ6'
        'NOoVhFThFVoR04R+1eXUmelTqFYRU8RVZEdPEVeXUmejTqFYRU8RVZEVOEftXlVJnpU6hWEVPEVWRH7U8R15dSZ6VOoVhFTxFVkR'
        'U8R15dSZ6NOoVhD7UVcEXtRXnSnqehGeh4eIqcIqtCKniKv9rakz/GynUKoip4iq0IqeIq8upM9KnUKoip4iqyIqeIq8qpM9GnUK'
        'wipwiq0IqeIq8upM9KnUKohp4i9qtCKnCKvLqTPSp1CsIqeIqsiKniKvLqTPRp1CqIqeIfarQip4iry6kz0qdQqiKniKrIhp4i9q'
        '8qpM9KnUKwipwiq0IqeIq8upM9GnUKoip4iq0IqeIfavLqTPSp1CqIqeIqsiKniKvLqTPSp1CqIqeIqtCKniGvLqTPRp1CqIqeIq'
        'tCKnCKvKqTPSp1CsIqcIatCKniKvLqTPRp1CqIqeIqtCKniKvKqTPSp1CqIqeIqsiKniKvLqTPSp1CqIqeIqtCKniGvLqTPRp1Cq'
        'IqeIqtCKnCKvKqTPSp1CsIacIqtCKniKvLqTPRp1CqIqeIqtCKniKvLqTPSp1CqIqeIqsiKniKvLqTPSp1CsIqcIqtCGniKvLqTP'
        'Rp1CqIqKuiKivNlPU9CNTQ8OEVPEVWhFTxFX+11SZ/jZTqFURU8RVZEVPEVeXUmelTqFYRU4RVaEVPEVeVUmelTqFURU8RVaEVOE'
        'VeXUmejTqFYRU8RVZEVPEVeXUmelTqFURU8RVaEVOEVeVUmelTqFYRU8RVZEVPEVeXUmejTqFYRU4RVaEVPEVeXUmelTqFURU8RV'
        'aEVPEVeXUmejTqFURU8RVZEVPEVeXUmelTqFURU8RVaEVPENeVUmelTqFURU8RVZEVPEVeXUmejTqFYRU8RVZEVPEVeXUmelTqFU'
        'RU8RVaEVOEVeXUmelTqFYRU8RVZEVPEVeVUmejTqFYRU4RVaEVPEVeXUmelTqFURU8RVZEVPEVeVUmejTqFYRU8RVZEVPEVeXUme'
        'lTqFURU8RVaEVOEVeXUmejTqFYRU8RVZEVPEVeXUmelTqFYRU4RVaENPEXtXlVJnpU6hVEVPEVWRFTxFXl1Jno06hWEVFXBFRXnS'
        'nqehGpoeHiP2p4j9qsiGniKv9rqkz/G2nUKwj9qeI/arIip4iry6kz0adQrCP2pwj9qsiKniGvKqTPSp1CsI/aniP2qyIqeIq8qp'
        'M9GnUKwj9qeI/arIipwiry6kz0qdQrCP2p4j9qsiKniKvLqTPSp1CsI/aniP2qyIqeIq8upM9GnMrCP2pwj9qsiKniKvKqTPSp1C'
        'sI/aniP2qyIqeIq8upM9KnUKwj9qeI/arIipwiry6kz0adQriP2pwj9qsiKniGvLqTPSp1CsI/aniP2qyIvaniKvLqTPRp1CsI/a'
        'niP2qyIqcIvavKqTPSp1CsI/aniP2qyIfaniKvLqTPSpzKwj9qeI/arIip4iry6kz0acysI/anCP2qyIqeIq8upM9KnUKwj9qeI/'
        'arIip4iry6kz0acysI/aniP2qyIqcIq8qpM9KnUKwj9qeI/arIip4iryqkz0qdQrCP2p4j9qsiKniKvLqTPRp1CsI/anCP2qyIae'
        'Iq8upM9KnUKwj9qeI/arIip4iry6kz0qcysI/airgiorzpT1O+NTQ8QEVOEVWRDTxFX+1tSZ/jZTmVhFTxFVgRU8RV5dSZ6VOZXE'
        'VPEVWBFTxDXl1JnpU5lYRU8RVZEVOEVeVUmejTmVxFTxFVgRU8RV5dSZ6VOoVhFTxFVkRU4RV5VSZ6VOZXEVPEVWBFTxFXl1Jno0'
        '5lcRU8RVYENPEVeXUmelTqFYRU8RVYEVPEVeXUmejTmVxFTxFVgRU8RV5dSZ6VOoVxFThFVkRU8RV5VSZ6VOZWEVPEVWBFTxFXl1'
        'Jno06hXEVPEVWBDTxFXl1JnpU5lYRU8RVZEVOEVeXUmelTmVxFTxFVgRU8RV5VSZ6NOoVxFThFVkRU8RV5dSZ6VOZWEVPEVWBFTx'
        'DXl1Jno05lcRU8RVYEVPEVeXUmelTmVhFTxFVkRU4RV5VSZ6VOZXEVPEVWBFTxFXl1Jno05lcRU4RVZEVPEVeVUmelTmVhFTxFVg'
        'RU8RV5dSZ6VOZXEVFWxFRXnSnqd8amh4gIqeIasiKnCKv9rqkz/G2nMriKniKrAip4iry6kz0acysIqeIqsiOniKvKqTPSpzKwip'
        '4iqwI6eIq8upM9GnMriKnCKrIip4iry6kz0qcysIqeIasiKnCOvKqTPSpzK4ip4iqwIqeI68upM9GnUKwip4iqyIqeIq8qpM9KnM'
        'rCKniKrAiNPEVeXUmelTmVxFThFVkRU8RV5dSZ6NOZWENPEVWRFThFXl1JnpU6hXEVPEVWBFTxFXl1Jno05lYRU8RVZEVPEVeVUm'
        'elTmVhFTxFVkRU4R15dSZ6VOoVxFThFVkRU8RV5dSZ6NOoVhFTxFVkRU8RV5dSZ6VOZWEVPEVWBFTxFXl1JnpU6hXEPtThFVkRU8'
        'RV5VSZ6NOZWEVPEVWRFThFXl1Jno05lcRe1PENWBFTxHXl1Jnp05lYRU8RVZEVPEdeVUmejTmVhFTxFVgRU8RV5dSZ6VOoVxFRVs'
        'RUV50p6nfGeh4gIqcIqtCP2pwjr/AGtqTP8AG2nUKwip4iqyI6eI/avLqTPRp1CsIaeIqsiP2p4j9q8upM9KnUKoip4iq0I6cI68'
        'upM9KnUKwip4iqyI6eI68qpM9GnUKwip4iqyI6cI/avLqTPSp1CsIqeIqsiP2p4jry6kz0adQrCKniKrIj9qeI/avKqTPSp1CsIq'
        'cIqsiP2p4j9q8upM9KnUKwip4iqyI6eI/avLqTPRp1CsIaeIqsiOnCKvKqTPSp1CsIaeIqsiOniOvLqTPSp1CsIqeIqsiP2p4jry'
        '6kz0adQrCKnCKrQj9qcI/avLqTPSp1CsIqeIqsiOniP2ryqkz0adQrCKniKrIj9qeI68upM9KnUKoip4iqyI/aniP2ry6kz0qdQr'
        'CKniKrIj9qeI/avLqTPRp1CsIqeIqsiOnCP2ry6kz0qdQrCKniGrIj9qeI68qpM9KnUKwip4iqyIqeI/avLqTPRp1CsIqcIqsiOn'
        'iP2ryqkz0qdQrCKirgjorzpT1O+NTQ8PEVPEVWhDTxFX+11SZ/jbTqFURU8RVZEVPEVeXUmejTqFUQ08RVaEVPENeVUmelTqFURU'
        '8RVaEVOEVeXUmelTqFYQ04RVaEVY/jLX/wDhEfDV5q32b7X9n2fud+zdudV64OPvZ6dq8qrUsrs9Sg5VJKEd3ojREVPEVePD9o0D'
        '/mXf/J3/AO10v/DRw/6F3/ye/wDtdeVOqnsfSwy7GLeH4r/M9jEVPEVeNj9pAD/mXP8Aye/+10o/aSA/5lz/AMnv/tdefPmex2ww'
        'WKW8fxX+Z7MIqcIq8YH7SgH/ADLf/k9/9rpw/aWA/wCZb/8AJ7/7XXBOlUlsjthhsQt4/ij2gRU8RV4r/wANMAf8y3/5Pf8A2uvW'
        'fA3iL/hM/C9lrH2b7H9p3/ufM37drsn3sDOduenevKxFOpSXNNWR1qM6avJGoIqcIqtCKniKvDqTOunUKoip4iq0IqeIq8upM9Kn'
        'UKoip4iqyIqeIq8upM9GnUKoip4iq0IaeIq8qpM9KnUKoip4iq0IqcIq8upM9KnUKwipwiq0IqeIq8upM9GnUKoip4iq0IqeIq8u'
        'pM9KnUKoip4iqyIqeIa8upM9KnUKwipwiq0IqeIq8qpM9GnUKoip4iq0IqcIq8upM9KnUKwip4iqyIqeIq8upM9GnUKoip4iq0Iq'
        'eIq8upM9KnUKoip4iqyIqeIq8upM9KnUKwioq4IqK82U9TvjU0PDxFTxFVkRU8RV/tdUmf4206hWEVOEVWhFTxFXlVJnpU6hVEVP'
        'EVWRFTxFXl1Jno06hWEVPEVWRFTxFXl1JnpU6hVEVcX8aY9vwz1k/wDXH/0dHXoIirh/jfHt+F2tH/rh/wCj468mtO6Z7+Wzvi6S'
        '/vR/NHylRRRXln7MFFFFABRRRQAV9a/AqPd8LNEP/Xf/ANHyV8lV9f8AwEj3fCfQj/13/wDR8lePmrtQXr+jODGPlpp+f+Z2oip4'
        'iq0IqcIq+HqTOKnUKwip4iqyIqeIq8qpM9KnUKwipwiq0IqeIq8upM9KnUKoip4iq0IqcIq8upM9GnUKwip4iqyIqeIq8upM9KnU'
        'Koip4iq0IqeIq8upM9KnUKoip4iqyIqeIq8qpM9GnUKwipwiq0IqeIa8upM9KnUKoip4iq0IqcIq8upM9GnUKwip4iqyIqeIq8up'
        'M9KnUKoip4iq0IqeIq8upM9KnUKoip4iqyIqeIq8qpM9GnUKwipwiq0IqeIq8upM9KnUKoioq6IqK86U9TvjU0PDxH7U8R+1WRFT'
        'xFX+1tSZ/jbTqFYR+1OEftVkRU8RV5dSZ6NOZWEftTxH7VZEVPEVeXUmelTqFYR+1PEftVkRU4RV5VSZ6VOZWEftXC/HRMfCvWzj'
        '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',
  ),
];

const referenceJsonSha256 =
    '708db61835427eb0b726f93c357a947769d94a342d930136a03053fd6b4de0e5';
const referenceJsonBase64 =
    'ewogICJzeW50aGV0aWMtMS5qcGciOiB7CiAgICAidG9wIjogImJyb3duX3Nwb3QiLAogICAgInByb2JzIjogewogICAgICAiYmFj'
    'dGVyaWFsX2xlYWZfYmxpZ2h0IjogMC4wMjgyNTM1OTI1NTA3NTQ1NDcsCiAgICAgICJicm93bl9zcG90IjogMC41Njc4MTgyODQw'
    'MzQ3MjksCiAgICAgICJsZWFmX2JsYXN0IjogMC4wMTM1MDk0ODg2NjQ1Njc0NywKICAgICAgInR1bmdybyI6IDAuMjk1NTEwMDIz'
    'ODMyMzIxMTcsCiAgICAgICJoZWFsdGh5IjogMC4wODY3NjYwMTk0NjM1MzkxMiwKICAgICAgIm5vdF9yaWNlX2xlYWYiOiAwLjAw'
    'ODE0MjYxOTM5Mzc2NTkyNgogICAgfQogIH0sCiAgInN5bnRoZXRpYy0yLmpwZyI6IHsKICAgICJ0b3AiOiAiYnJvd25fc3BvdCIs'
    'CiAgICAicHJvYnMiOiB7CiAgICAgICJiYWN0ZXJpYWxfbGVhZl9ibGlnaHQiOiAwLjAzMjgyMjA4NzQwNzExMjEyLAogICAgICAi'
    'YnJvd25fc3BvdCI6IDAuNDU2MzA1NTkzMjUyMTgyLAogICAgICAibGVhZl9ibGFzdCI6IDAuMDE1Njc0ODc3OTExODA2MTA3LAog'
    'ICAgICAidHVuZ3JvIjogMC40MDE1MzYzMTU2Nzk1NTAxNywKICAgICAgImhlYWx0aHkiOiAwLjA4MzAxMjUyMTI2NjkzNzI2LAog'
    'ICAgICAibm90X3JpY2VfbGVhZiI6IDAuMDEwNjQ4NjA1NDEzNzM0OTEzCiAgICB9CiAgfSwKICAic3ludGhldGljLTMuanBnIjog'
    'ewogICAgInRvcCI6ICJ0dW5ncm8iLAogICAgInByb2JzIjogewogICAgICAiYmFjdGVyaWFsX2xlYWZfYmxpZ2h0IjogMC4wMzEy'
    'Mjk1NDA3MDU2ODA4NDcsCiAgICAgICJicm93bl9zcG90IjogMC4zODk1MzQ5ODAwNTg2NzAwNCwKICAgICAgImxlYWZfYmxhc3Qi'
    'OiAwLjAxMTAyODE1NzU0NzExNjI4LAogICAgICAidHVuZ3JvIjogMC40MjM1Nzc5OTQxMDgyMDAxLAogICAgICAiaGVhbHRoeSI6'
    'IDAuMTMwNzE5NjAyMTA4MDAxNywKICAgICAgIm5vdF9yaWNlX2xlYWYiOiAwLjAxMzkwOTgxNDg3OTI5ODIxCiAgICB9CiAgfQp9'
    'Cg==';
