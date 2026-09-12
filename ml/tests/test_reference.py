"""Preprocessing (amendment-05 M8) and the synthetic fixture generator, checked with
base dependencies only -- onnxruntime is only needed to run the model itself."""

import numpy as np
from PIL import Image

from fasol_ml.reference import _generate_fixtures_with, preprocess, synthetic_image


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
    a = np.asarray(synthetic_image(42, width=40, height=32))
    b = np.asarray(synthetic_image(42, width=40, height=32))
    c = np.asarray(synthetic_image(43, width=40, height=32))

    np.testing.assert_array_equal(a, b)
    assert not np.array_equal(a, c)
    assert a.shape == (32, 40, 3)  # PIL/numpy: (height, width, channels)
    assert a.dtype == np.uint8


def test_synthetic_image_is_structured_not_flat_noise():
    # A real photo has spatial structure a preprocessing bug can disturb (a
    # channel swap, a rotation); flat per-pixel noise mostly averages that
    # disturbance away. The red channel should correlate strongly with the x
    # position (a gradient), not look like independent random noise -- the small
    # off-centre block doesn't move the correlation much.
    width, height = 64, 48
    pixels = np.asarray(synthetic_image(7, width=width, height=height), dtype=np.float64)
    x = np.tile(np.arange(width), (height, 1))
    correlation = np.corrcoef(pixels[:, :, 0].ravel(), x.ravel())[0, 1]
    assert correlation > 0.8


def test_generate_fixtures_computes_from_the_saved_jpeg_not_the_in_memory_image(tmp_path):
    # Regression: reference.json must reflect exactly what ships (the JPEG on
    # disk, compression included), not the pre-compression in-memory image --
    # otherwise a correct Task 2/5 implementation, which only ever sees the saved
    # file, fails parity against this reference.
    captured_tensors = []

    def fake_infer(nchw):
        captured_tensors.append(nchw)
        return np.zeros(2, dtype=np.float32)

    _generate_fixtures_with(fake_infer, ["a", "b"], tmp_path, count=1, seed=123)

    saved_image = Image.open(tmp_path / "synthetic-1.jpg")
    expected_from_saved_file = preprocess(saved_image).transpose(0, 3, 1, 2)
    pre_save_image = synthetic_image(123, width=320, height=240)
    tensor_from_pre_save_image = preprocess(pre_save_image).transpose(0, 3, 1, 2)

    np.testing.assert_array_equal(captured_tensors[0], expected_from_saved_file)
    # JPEG (lossy) compression means the saved file never round-trips exactly --
    # if this ever became equal, the fixture generator stopped saving as JPEG.
    assert not np.array_equal(captured_tensors[0], tensor_from_pre_save_image)
