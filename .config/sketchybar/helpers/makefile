helpers = audio events kbswitch cc clickaway calgrid

all: menus/bin/menus $(helpers)

menus/bin/menus: menus/menus.c
	$(MAKE) -C menus
	@echo rebuilt

$(helpers) t3_activity: %: %.swift
	swiftc -O $< -o $@
	@echo rebuilt

clean:
	rm -f $(helpers) t3_activity menus/bin/menus

.PHONY: all clean
