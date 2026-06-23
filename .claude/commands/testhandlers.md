Run the Go test suite for the handler/database code, scoped to $ARGUMENTS if a test name or pattern is given:

```bash
go test -v ./... -run "$ARGUMENTS"
```

If $ARGUMENTS is empty, run the full suite instead:

```bash
go test -v ./...
```

Summarize pass/fail results, not the raw output.
