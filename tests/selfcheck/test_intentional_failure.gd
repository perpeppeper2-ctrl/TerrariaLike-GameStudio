extends RefCounted
## Intentional failing test used to prove the runner exits non-zero on failure.
## Run explicitly with: --dir=tests/selfcheck


func test_intentional_failure(t) -> void:
	t.eq(1 + 1, 3, "intentional failure for runner exit-code check")
