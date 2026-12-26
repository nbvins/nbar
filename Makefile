# Makefile for nbar.

PREFIX		?= /usr/local
BINDIR		?= $(PREFIX)/bin
MANDIR		?= $(PREFIX)/man
SYSCONFDIR	?= $(PREFIX)/etc

INSTALL		?= install
INSTALL_SCRIPT	?= $(INSTALL) -c -m 755
INSTALL_MAN	?= $(INSTALL) -c -m 644
INSTALL_DATA	?= $(INSTALL) -c -m 644

PROG=		nbar
MAN=		nbar.1
CONF=		bar.rc

all:

install: install-prog install-man install-rc

install-prog:
	mkdir -p "$(DESTDIR)$(BINDIR)"
	mkdir -p "$(DESTDIR)$(SYSCONFDIR)/nbar"
	tmp=nbar.tmp.$$$$; \
	    trap 'rm -f "$$tmp"' 0; \
	    trap 'exit 1' 1 2 3 15; \
	    sed -e 's|@SYSCONFDIR@|$(SYSCONFDIR)|g' \
	        -e 's|@PREFIX@|$(PREFIX)|g' nbar.sh > "$$tmp" && \
	    $(INSTALL_SCRIPT) "$$tmp" "$(DESTDIR)$(BINDIR)/$(PROG)"

install-man:
	sed 's|@SYSCONFDIR@|$(SYSCONFDIR)|g' $(MAN) > $(MAN).tmp
	$(INSTALL_MAN) $(MAN).tmp $(DESTDIR)$(MANDIR)/man1/$(MAN)
	rm -f $(MAN).tmp

install-rc:
	if [ ! -f $(DESTDIR)$(SYSCONFDIR)/nbar/$(CONF) ]; then \
		$(INSTALL_DATA) $(CONF) \
		    $(DESTDIR)$(SYSCONFDIR)/nbar/$(CONF); \
	fi

uninstall:
	rm -f $(DESTDIR)$(BINDIR)/$(PROG)
	rm -f $(DESTDIR)$(MANDIR)/man1/$(MAN)
	@if [ -f $(DESTDIR)$(SYSCONFDIR)/nbar/$(CONF) ]; then \
		printf '%s\n' "Preserving configuration file:" \
		    "$(DESTDIR)$(SYSCONFDIR)/nbar/$(CONF)"; \
	fi

.PHONY: all install uninstall
.PHONY: install-prog install-man install-rc
