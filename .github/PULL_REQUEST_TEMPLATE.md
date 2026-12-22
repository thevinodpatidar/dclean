## What and why

## Safety checklist
- [ ] No new `rm` outside `safe_rm`; no new unvetted external command
- [ ] Dry run (`-n`) deletes and executes nothing for this change
- [ ] Tests added in `tests/run.sh`; `make lint test` passes
- [ ] bash 3.2 compatible
