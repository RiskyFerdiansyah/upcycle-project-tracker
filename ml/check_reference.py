"""Optional offline P7-02 parity check on the pinned academic bundle.

No deserialization of pickle objects, model loading, execution of academic
code or access to training records. Only aggregate scaler constants, source
syntax and the network's JSON input/output definition are inspected.
"""
import ast
from hashlib import sha256
import json
from pathlib import Path
import struct
import sys
from zipfile import ZipFile

from .academic import COLUMNS, REFERENCE, standardize_probe

HASHES = {
    "app2.py": "c0d617dadb1e95548dcf54f153098d250ce081ad6ab8296fbda4a4edfc79da2d",
    "verify.py": "fe4ec39e200b31ab345de72313e479569a8f9c35d613966dacee791b8cb6fe64",
    "models/svm_scaler.pkl": "ecaa120d79107ef385351a11ec288dfb2419360bb8cba60d97d37008bad010b8",
    "models/ann_initial_model.keras": "dc780f9c7f2f8aec0732d06a63a8d013de4b7b018ccda9ee049dc52e82394fdf",
    "models/label_encoder.pkl": "38abfd998b8fdfe31f3e10cd288bc3d4150dd3b95822a2bdb6b75774bd21c5e9",
}


def check(condition, reason):
    if not condition:
        raise ValueError(reason)


def compare(folder):
    import numpy as np
    import sklearn
    from sklearn.preprocessing import StandardScaler

    for name, expected in HASHES.items():
        path = folder / name
        check(path.stat().st_size <= 65536 and sha256(path.read_bytes()).hexdigest() == expected,
              f"Unknown revision of {name}. Review the reference before use.")
    tree = ast.parse((folder / "app2.py").read_text(encoding="utf-8-sig"))
    column_lists = [tuple(ast.literal_eval(n.value)) for n in tree.body
                    if isinstance(n, ast.Assign) and isinstance(n.targets[0], ast.Name)
                    and n.targets[0].id == "FEATURES"]
    check(column_lists == [COLUMNS], "App feature order differs")
    with ZipFile(folder / "models/ann_initial_model.keras") as archive:
        config = json.loads(archive.read("config.json"))
    layers = config["config"]["layers"]
    check(config["build_config"]["input_shape"] == [None, 8] and
          layers[-1]["config"]["units"] == 3, "Network shape differs")

    # These byte offsets are specific to the exact joblib file hashed above.
    # They point to three aligned arrays of eight little-endian doubles each.
    raw = (folder / "models/svm_scaler.pkl").read_bytes()
    check(b"StandardScaler" in raw and b"with_mean\x94\x88" in raw and
          b"with_std\x94\x88" in raw and b"1.6.1" in raw, "Unexpected scaler")
    offset = raw.index(b"feature_names_in_")
    for column in COLUMNS:
        offset = raw.index(column.encode(), offset) + len(column)
    check(offset < raw.index(b"n_features_in_"), "Saved column order differs")
    means, variances, scales = (struct.unpack_from("<8d", raw, i) for i in (880, 1008, 1136))
    np.testing.assert_allclose(np.sqrt(variances), scales, rtol=1e-12, atol=0)

    # Reconstruct only the affine transform in the installed library. Do not fit.
    reference = StandardScaler()
    reference.mean_, reference.scale_ = np.array(means), np.array(scales)
    reference.var_, reference.n_features_in_ = np.array(variances), 8
    max_error = 0.0
    probes = [np.zeros(8), *np.eye(8), np.arange(8) / 2]
    for probe in probes:
        expected = reference.transform(probe.reshape(1, -1))[0]
        actual = standardize_probe(dict(zip(COLUMNS, probe.tolist())), means, scales)
        np.testing.assert_allclose(actual, expected, rtol=0, atol=1e-12)
        max_error = max(max_error, float(np.max(np.abs(expected - actual))))
    print(f"{REFERENCE} | {len(HASHES)} hashes match | 8 ordered columns | ANN shape 8 to 3")
    print(f"Saved sklearn 1.6.1 | local {sklearn.__version__} | {len(probes)} synthetic probes"
          f" x 8 | max absolute difference {max_error:g} | tolerance 1e-12")
    print("Arithmetic only. No source-unit parity, training-split verification or model validation.")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: python -B -m ml.check_reference <academic-bundle-directory>")
    compare(Path(sys.argv[1]))
