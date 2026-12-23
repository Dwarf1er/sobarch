// LD_PRELOAD shim: clamps wl_registry.bind versions to what the parent compositor advertises.
// Works around aquamarine binding xdg_wm_base and wl_compositor at fixed versions (hyprwm/aquamarine#398).
// Built by this directory's PKGBUILD into /usr/lib/sobarch/aq-clamp.so.

#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdarg.h>
#include <stdint.h>
#include <string.h>
#include <wayland-client.h>

#define MAX_GLOBALS 512
#define MAX_REGISTRIES 16
#define MAX_ARGS 20

static struct {
	uint32_t name, version;
} globals[MAX_GLOBALS];
static int nglobals;

static struct {
	struct wl_proxy *proxy;
	const struct wl_registry_listener *listener;
} registries[MAX_REGISTRIES];
static int nregistries;

static void remember(uint32_t name, uint32_t version)
{
	for (int i = 0; i < nglobals; i++) {
		if (globals[i].name == name) {
			globals[i].version = version;
			return;
		}
	}
	if (nglobals < MAX_GLOBALS) {
		globals[nglobals].name = name;
		globals[nglobals].version = version;
		nglobals++;
	}
}

static uint32_t advertised(uint32_t name)
{
	for (int i = 0; i < nglobals; i++)
		if (globals[i].name == name)
			return globals[i].version;
	return 0;
}

static const struct wl_registry_listener *original(struct wl_registry *registry)
{
	for (int i = 0; i < nregistries; i++)
		if (registries[i].proxy == (struct wl_proxy *)registry)
			return registries[i].listener;
	return NULL;
}

// Records each global's version, then hands the event to the caller's own listener unchanged.
static void on_global(void *data, struct wl_registry *registry, uint32_t name, const char *iface, uint32_t version)
{
	remember(name, version);
	const struct wl_registry_listener *listener = original(registry);
	if (listener && listener->global)
		listener->global(data, registry, name, iface, version);
}

static void on_global_remove(void *data, struct wl_registry *registry, uint32_t name)
{
	const struct wl_registry_listener *listener = original(registry);
	if (listener && listener->global_remove)
		listener->global_remove(data, registry, name);
}

static const struct wl_registry_listener wrapper = { on_global, on_global_remove };

int wl_proxy_add_listener(struct wl_proxy *proxy, void (**implementation)(void), void *data)
{
	static int (*real)(struct wl_proxy *, void (**)(void), void *);
	if (!real)
		real = dlsym(RTLD_NEXT, "wl_proxy_add_listener");

	if (strcmp(wl_proxy_get_class(proxy), "wl_registry") == 0 && nregistries < MAX_REGISTRIES) {
		registries[nregistries].proxy = proxy;
		registries[nregistries].listener = (const struct wl_registry_listener *)implementation;
		nregistries++;
		return real(proxy, (void (**)(void))&wrapper, data);
	}
	return real(proxy, implementation, data);
}

struct wl_proxy *wl_proxy_marshal_flags(struct wl_proxy *proxy, uint32_t opcode, const struct wl_interface *interface,
					uint32_t version, uint32_t flags, ...)
{
	const struct wl_interface *iface = wl_proxy_get_interface(proxy);
	const char *signature = iface->methods[opcode].signature;
	union wl_argument args[MAX_ARGS];
	int n = 0;

	va_list ap;
	va_start(ap, flags);
	for (const char *c = signature; *c && n < MAX_ARGS; c++) {
		switch (*c) {
		case 'i':
		case 'h':
			args[n++].i = va_arg(ap, int32_t);
			break;
		case 'u':
			args[n++].u = va_arg(ap, uint32_t);
			break;
		case 'f':
			args[n++].f = va_arg(ap, wl_fixed_t);
			break;
		case 's':
			args[n++].s = va_arg(ap, const char *);
			break;
		case 'o':
		case 'n':
			args[n++].o = va_arg(ap, struct wl_object *);
			break;
		case 'a':
			args[n++].a = va_arg(ap, struct wl_array *);
			break;
		}
	}
	va_end(ap);

	// wl_registry.bind is opcode 0, with the arguments name, interface, version and new_id.
	if (interface && opcode == 0 && strcmp(iface->name, "wl_registry") == 0) {
		uint32_t max = advertised(args[0].u);
		if (max && version > max) {
			version = max;
			args[2].u = max;
		}
	}

	return wl_proxy_marshal_array_flags(proxy, opcode, interface, version, flags, args);
}
