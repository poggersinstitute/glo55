# glo55 (Qaldron port) - build and install. Needs a Qaldron checkout
# (QALDRON=path, default ~/src/qaldron; see build.sh), a C compiler (CC), and the
# X11, Xext, Xinerama, Xi, Xrandr, FreeType, fontconfig and gdk-pixbuf libraries.
#   make && sudo make install            (PREFIX=/usr/local by default)
#   make install DESTDIR=stage PREFIX=/usr

# make install: PREFIX picks where it goes (built into the binary so it finds
# its themes), DESTDIR stages it for packaging.
PREFIX ?= /usr/local
DESTDIR ?=
QALDRON ?= $(HOME)/src/qaldron
BINDIR = $(DESTDIR)$(PREFIX)/bin
DATADIR = $(DESTDIR)$(PREFIX)/share/glo55
SESSIONDIR = $(DESTDIR)$(PREFIX)/share/xsessions

build/glo55: *.q build/prefix
	QALDRON=$(QALDRON) PREFIX=$(PREFIX) ./build.sh

build/prefix: FORCE
	@mkdir -p build
	@echo '$(PREFIX)' | cmp -s - $@ || echo '$(PREFIX)' > $@

# install: binary, the sample config (Blue Steel by name), every bundled
# theme, X session entry.
FRESH = sedona painted-desert chillwave office-print
install: build/glo55
	install -d $(BINDIR) $(DATADIR)/themes/default $(DATADIR)/themes/bluesteel $(DATADIR)/themes/fossils $(DATADIR)/themes/corpo $(DATADIR)/themes/fresh-breath $(DATADIR)/themes/geo55 $(DATADIR)/themes/pinkline $(DATADIR)/themes/hyper-aero $(DATADIR)/themes/red-velvet $(DATADIR)/themes/cassette-deck $(DATADIR)/themes/paper $(DATADIR)/themes/moss $(DATADIR)/themes/sekai-pop $(DATADIR)/themes/marigold $(DATADIR)/themes/crenelate $(DATADIR)/themes/crenelate-nocturne $(DATADIR)/themes/bareblood $(DATADIR)/themes/riso $(DATADIR)/themes/lilac $(SESSIONDIR)
	install -m 755 build/glo55 $(BINDIR)/glo55
	sed 's|^theme = .*|theme = "bluesteel/theme.toml"|' config.toml > $(DATADIR)/config.toml
	chmod 644 $(DATADIR)/config.toml
	cp -R themes/default/. $(DATADIR)/themes/default/
	cp -R themes/bluesteel/. $(DATADIR)/themes/bluesteel/
	cp -R themes/fossils/. $(DATADIR)/themes/fossils/
	cp -R themes/corpo/. $(DATADIR)/themes/corpo/
	cp -R themes/fresh-breath/. $(DATADIR)/themes/fresh-breath/
	cp -R themes/geo55/. $(DATADIR)/themes/geo55/
	cp -R themes/pinkline/. $(DATADIR)/themes/pinkline/
	cp -R themes/hyper-aero/. $(DATADIR)/themes/hyper-aero/
	cp -R themes/red-velvet/. $(DATADIR)/themes/red-velvet/
	cp -R themes/cassette-deck/. $(DATADIR)/themes/cassette-deck/
	cp -R themes/paper/. $(DATADIR)/themes/paper/
	cp -R themes/moss/. $(DATADIR)/themes/moss/
	cp -R themes/sekai-pop/. $(DATADIR)/themes/sekai-pop/
	cp -R themes/marigold/. $(DATADIR)/themes/marigold/
	cp -R themes/crenelate/. $(DATADIR)/themes/crenelate/
	cp -R themes/crenelate-nocturne/. $(DATADIR)/themes/crenelate-nocturne/
	cp -R themes/bareblood/. $(DATADIR)/themes/bareblood/
	cp -R themes/riso/. $(DATADIR)/themes/riso/
	cp -R themes/lilac/. $(DATADIR)/themes/lilac/
	find $(DATADIR) -type d -exec chmod 755 {} + && find $(DATADIR) -type f -exec chmod 644 {} +
	sed 's|^Exec=.*|Exec=$(PREFIX)/bin/glo55|' dist/glo55.desktop > $(SESSIONDIR)/glo55.desktop
	chmod 644 $(SESSIONDIR)/glo55.desktop
	@echo "installed: $(PREFIX)/bin/glo55, $(PREFIX)/share/glo55/ (config.toml, themes/), $(PREFIX)/share/xsessions/glo55.desktop"

uninstall:
	rm -f $(BINDIR)/glo55 $(SESSIONDIR)/glo55.desktop
	rm -rf $(DATADIR)

# the unit tests (test/unit/*.q, ported from glo55's V unit tests, and
# test/toolbar_margin_layout.q); no X server needed
unit:
	QALDRON=$(QALDRON) test/unit.sh

# the harness: glo55's own tests for every theme, under Xvfb
test: unit build/glo55
	harness/run-themes.sh

.PHONY: install uninstall unit test FORCE
FORCE:
