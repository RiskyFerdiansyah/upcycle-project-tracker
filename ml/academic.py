"""Reference arithmetic for synthetic parity probes only. No model or labels."""
from math import isfinite

from .features import MAPPING

COLUMNS = tuple(column for column, _ in MAPPING)
REFERENCE = "moodle.app2.standard.v1"


def _number(value):
    try:
        if type(value) in (int, float) and isfinite(value):
            return float(value)
    except OverflowError as exc:
        raise ValueError("Measurement out of range") from exc
    raise ValueError("Expected a finite measurement")


def per_course(total, courses):
    """Arithmetic check only. Upcycle does not supply this exposure denominator."""
    if type(courses) is not int or _number(courses) <= 0 or _number(total) < 0:
        raise ValueError("Require a known total and positive course exposure")
    return float(total) / courses


def standardize_probe(averages, means, scales):
    """Require explicitly ordered academic units. Never accept v1 event counts."""
    if tuple(averages) != COLUMNS or len(means) != 8 or len(scales) != 8:
        raise ValueError("Academic column order or scaler width mismatch")
    transformed = []
    for name, mean, scale in zip(COLUMNS, means, scales):
        value = _number(averages[name])
        if value < 0 or _number(scale) <= 0:
            raise ValueError("Invalid input or scale")
        transformed.append(_number((value - _number(mean)) / scale))
    return tuple(transformed)
