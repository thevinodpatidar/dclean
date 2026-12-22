.PHONY: lint test release install
lint:      ## shellcheck + syntax (needs: brew install shellcheck)
	bash -n dclean && shellcheck -S warning dclean tests/run.sh packaging/release.sh
test:      ## sandboxed security tests, touches none of your files
	tests/run.sh
release: lint test   ## build dist/ tarball, checksum, formula
	packaging/release.sh
install:   ## copy to ~/.local/bin
	install -m 755 dclean $(HOME)/.local/bin/dclean
