Preview the NFS export and Samba config that would be generated from the current database, without touching the host system:

```bash
go run ./cmd/genconfig -db data/gonas.db
```

Show the generated config output to the user.
