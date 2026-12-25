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

install:
	mkdir -p $(DESTDIR)$(BINDIR)
	mkdir -p $(DESTDIR)$(MANDIR)/man1
	mkdir -p $(DESTDIR)$(SYSCONFDIR)/nbar
	sed 's|@SYSCONFDIR@|$(SYSCONFDIR)|g' nbar.sh > nbar.tmp
	$(INSTALL_SCRIPT) nbar.tmp $(DESTDIR)$(BINDIR)/$(PROG)
	rm -f nbar.tmp
	sed 's|@SYSCONFDIR@|$(SYSCONFDIR)|g' $(MAN) > $(MAN).tmp
	$(INSTALL_MAN) $(MAN).tmp $(DESTDIR)$(MANDIR)/man1/$(MAN)
	rm -f $(MAN).tmp
	if [ ! -f $(DESTDIR)$(SYSCONFDIR)/nbar/$(CONF) ]; then \
		$(INSTALL_DATA) $(CONF) \
		    $(DESTDIR)$(SYSCONFDIR)/nbar/$(CONF); \
	fi

uninstall:
	rm -f $(DESTDIR)$(BINDIR)/$(PROG)
	rm -f $(DESTDIR)$(MANDIR)/$(MAN)
	rmdir $(DESTDIR)$(SYSCONFDIR)/nbar 2>/dev/null || :

.PHONY: all install uninstall
