Reset the local SQLite database to a clean schema:

```bash
rm -f data/gonas.db && go run ./cmd/initdb -db data/gonas.db -migration migrations/001_init.sql
```

Report the final state of `data/gonas.db` (created or error) once done.
