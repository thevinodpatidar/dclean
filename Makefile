PREFIX ?= $(HOME)/.local
.PHONY: lint test release install
lint:      ## shellcheck + syntax (needs: brew install shellcheck)
	bash -n dclean && shellcheck -S warning dclean tests/run.sh packaging/release.sh
test:      ## sandboxed security tests, touches none of your files
	tests/run.sh
release: lint test   ## build dist/ tarball, checksum, formula
	packaging/release.sh
install:   ## copy to PREFIX (default ~/.local) with man page
	install -d $(PREFIX)/bin $(PREFIX)/share/man/man1
	install -m 755 dclean $(PREFIX)/bin/dclean
	install -m 644 man/dclean.1 $(PREFIX)/share/man/man1/dclean.1
