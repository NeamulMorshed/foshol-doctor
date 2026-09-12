"""Preprocessing (amendment-05 M8) and the synthetic fixture generator, checked with
base dependencies only -- onnxruntime is only needed to run the model itself."""

import numpy as np
from PIL import Image

from fasol_ml.reference import preprocess, synthetic_image


def test_preprocess_matches_hand_computed_values_on_a_2x2_image():
    # (v / 255 - mean) / std, ImageNet constants, computed by hand:
    #   [255, 0, 0]  -> ( 2.24890830, -2.03571429, -1.80444444)
    #   [0, 255, 0]  -> (-2.11790393,  2.42857143, -1.80444444)
    #   [0, 0, 255]  -> (-2.11790393, -2.03571429,  2.64000000)
    #   [10, 20, 30] -> (-1.94665639, -1.68557423, -1.28156863)
    pixels = np.array(
        [[[255, 0, 0], [0, 255, 0]], [[0, 0, 255], [10, 20, 30]]],
        dtype=np.uint8,
    )
    image = Image.fromarray(pixels, mode="RGB")

    result = preprocess(image, size=2)

    expected = np.array(
        [
            [[2.24890830, -2.03571429, -1.80444444], [-2.11790393, 2.42857143, -1.80444444]],
            [[-2.11790393, -2.03571429, 2.64000000], [-1.94665639, -1.68557423, -1.28156863]],
        ],
        dtype=np.float32,
    )
    assert result.shape == (1, 2, 2, 3)
    np.testing.assert_allclose(result[0], expected, atol=1e-6)


def test_preprocess_applies_exif_orientation():
    # A 2x1 image tagged "rotate 180" (EXIF orientation 3): pixel order must flip.
    pixels = np.array([[[10, 20, 30], [200, 210, 220]]], dtype=np.uint8)
    image = Image.fromarray(pixels, mode="RGB")
    image.getexif()[0x0112] = 3  # Orientation: rotate 180

    result = preprocess(image, size=2)

    # After applying orientation 3 (180 degrees), the pixel that was on the right is
    # now on the left, so its normalised value should come first.
    from fasol_ml.reference import MEAN, STD

    flipped_first_pixel = (np.array([200, 210, 220], dtype=np.float32) / 255.0 - MEAN) / STD
    np.testing.assert_allclose(result[0, 0, 0], flipped_first_pixel, atol=1e-6)


def test_synthetic_image_is_deterministic_for_a_seed():
    a = np.asarray(synthetic_image(42, size=32))
    b = np.asarray(synthetic_image(42, size=32))
    c = np.asarray(synthetic_image(43, size=32))

    np.testing.assert_array_equal(a, b)
    assert not np.array_equal(a, c)
    assert a.shape == (32, 32, 3)
    assert a.dtype == np.uint8
