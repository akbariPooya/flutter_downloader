bool xor(
  bool v1,
  bool v2, [
  bool? v3,
  bool? v4,
  bool? v5,
  bool? v6,
  bool? v7,
  bool? v8,
  bool? v9,
  bool? v10,
  bool? v11,
  bool? v12,
  bool? v13,
  bool? v14,
  bool? v15,
  bool? v16,
  bool? v17,
  bool? v18,
  bool? v19,
  bool? v20,
]) {
  int count = 0;

  void check(bool? value) {
    if (value == true) count++;
  }

  check(v1);
  if (count > 1) return false;

  check(v2);
  if (count > 1) return false;

  check(v3);
  if (count > 1) return false;

  check(v4);
  if (count > 1) return false;

  check(v5);
  if (count > 1) return false;

  check(v6);
  if (count > 1) return false;

  check(v7);
  if (count > 1) return false;

  check(v8);
  if (count > 1) return false;

  check(v9);
  if (count > 1) return false;

  check(v10);
  if (count > 1) return false;

  check(v11);
  if (count > 1) return false;

  check(v12);
  if (count > 1) return false;

  check(v13);
  if (count > 1) return false;

  check(v14);
  if (count > 1) return false;

  check(v15);
  if (count > 1) return false;

  check(v16);
  if (count > 1) return false;

  check(v17);
  if (count > 1) return false;

  check(v18);
  if (count > 1) return false;

  check(v19);
  if (count > 1) return false;

  check(v20);
  if (count > 1) return false;

  return count == 1;
}

bool xorAll(Iterable<bool?> values) {
  int count = 0;

  for (final v in values) {
    if (v == true) {
      count++;
      if (count > 1) return false;
    }
  }

  return count == 1;
}
