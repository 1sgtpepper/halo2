#!/usr/bin/env bash
set -euo pipefail
owner=halo2_proofs/src/circuit/table_layouter.rs
saved=$(mktemp)
cp "$owner" "$saved"
trap 'cp "$saved" "$owner"; rm -f "$saved"' EXIT
python3 - <<'PY'
from pathlib import Path
p = Path('halo2_proofs/src/circuit/table_layouter.rs')
s = p.read_text()
old = '                "<not evaluated>".to_owned(),\n'
new = '                format!("{:?}", to()),\n'
assert s.count(old) == 1
p.write_text(s.replace(old, new))
PY
set +e
cargo test --release -p halo2_proofs table_overwrite_default -- --nocapture > /tmp/halo2-eager-control.log 2>&1
result=$?
set -e
cat /tmp/halo2-eager-control.log
test "$result" -ne 0
grep -q 'duplicate value must not be evaluated' /tmp/halo2-eager-control.log
grep -q 'table_overwrite_default ... FAILED' /tmp/halo2-eager-control.log
cp "$saved" "$owner"
python3 - <<'PY'
from pathlib import Path
p = Path('halo2_proofs/src/circuit/table_layouter.rs')
s = p.read_text()
start = s.index('        if entry.1.get(offset).copied().unwrap_or(false) {\n')
end = s.index('\n        let mut value = Value::unknown();', start)
guard = s[start:end]
s = s[:start] + s[end:]
position = s.index('        // Use the value at offset 0 as the default value for this table column.')
s = s[:position] + guard + '\n\n' + s[position:]
p.write_text(s)
PY
set +e
cargo test --release -p halo2_proofs rejected_table_overwrite_preserves_fixed_cell -- --nocapture > /tmp/halo2-postwrite-control.log 2>&1
result=$?
set -e
cat /tmp/halo2-postwrite-control.log
test "$result" -ne 0
grep -q 'assertion.*left == right.*failed' /tmp/halo2-postwrite-control.log
grep -q 'rejected_table_overwrite_preserves_fixed_cell ... FAILED' /tmp/halo2-postwrite-control.log
cp "$saved" "$owner"
cmp "$saved" "$owner"
rm -f "$saved"
trap - EXIT
cargo test --release -p halo2_proofs table_overwrite -- --nocapture
