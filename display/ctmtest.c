// ctmtest: set/clear CTM and GAMMA_LUT on the active DSI CRTC with atomic
// commits that do NOT allow a modeset, and report whether each is accepted.
// Run as root with no other DRM master (desktop stopped).
// usage: ctmtest /dev/dri/cardN ROUNDS
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <xf86drm.h>
#include <xf86drmMode.h>
#include <drm_fourcc.h>

static uint32_t prop_id(int fd, uint32_t obj, uint32_t type, const char *name)
{
	drmModeObjectProperties *props = drmModeObjectGetProperties(fd, obj, type);
	uint32_t id = 0;

	for (uint32_t i = 0; props && i < props->count_props; i++) {
		drmModePropertyRes *p = drmModeGetProperty(fd, props->props[i]);
		if (p && !strcmp(p->name, name))
			id = p->prop_id;
		drmModeFreeProperty(p);
	}
	drmModeFreeObjectProperties(props);
	if (!id)
		fprintf(stderr, "property %s not found on %u\n", name, obj);
	return id;
}

static double now_ms(void)
{
	struct timespec t;
	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec * 1e3 + t.tv_nsec / 1e6;
}

static int commit(int fd, drmModeAtomicReq *req, uint32_t flags, double *ms)
{
	double t0 = now_ms();
	int ret = drmModeAtomicCommit(fd, req, flags, NULL);
	*ms = now_ms() - t0;
	return ret < 0 ? -errno : ret;
}

static uint64_t s31_32(double v)
{
	uint64_t mag = (uint64_t)((v < 0 ? -v : v) * 4294967296.0);
	return v < 0 ? (mag | (1ULL << 63)) : mag;
}

int main(int argc, char **argv)
{
	int fd = open(argc > 1 ? argv[1] : "/dev/dri/card0", O_RDWR | O_CLOEXEC);
	int rounds = argc > 2 ? atoi(argv[2]) : 5;
	uint32_t cflags = (argc > 3 && !strcmp(argv[3], "allow")) ? DRM_MODE_ATOMIC_ALLOW_MODESET : 0;
	if (fd < 0) { perror("open"); return 1; }
	drmSetClientCap(fd, DRM_CLIENT_CAP_UNIVERSAL_PLANES, 1);
	if (drmSetClientCap(fd, DRM_CLIENT_CAP_ATOMIC, 1)) { perror("atomic cap"); return 1; }
	if (drmSetMaster(fd)) { perror("drmSetMaster (is the desktop still running?)"); return 1; }

	drmModeRes *res = drmModeGetResources(fd);
	drmModeConnector *conn = NULL;
	for (int i = 0; i < res->count_connectors && !conn; i++) {
		drmModeConnector *c = drmModeGetConnector(fd, res->connectors[i]);
		if (c && c->connection == DRM_MODE_CONNECTED && c->connector_type == DRM_MODE_CONNECTOR_DSI && c->count_modes)
			conn = c;
		else
			drmModeFreeConnector(c);
	}
	if (!conn) { fprintf(stderr, "no connected DSI connector\n"); return 1; }
	drmModeModeInfo mode = conn->modes[0];
	for (int i = 0; i < conn->count_modes; i++)
		if (conn->modes[i].hdisplay == 3200 && conn->modes[i].vrefresh == 144)
			mode = conn->modes[i];
	uint32_t crtc = res->crtcs[0];
	drmModePlaneRes *pres = drmModeGetPlaneResources(fd);
	uint32_t plane = 0;
	for (uint32_t i = 0; i < pres->count_planes && !plane; i++) {
		drmModePlane *p = drmModeGetPlane(fd, pres->planes[i]);
		drmModeObjectProperties *pp = drmModeObjectGetProperties(fd, p->plane_id, DRM_MODE_OBJECT_PLANE);
		for (uint32_t j = 0; j < pp->count_props; j++) {
			drmModePropertyRes *pr = drmModeGetProperty(fd, pp->props[j]);
			if (!strcmp(pr->name, "type") && pp->prop_values[j] == DRM_PLANE_TYPE_PRIMARY && (p->possible_crtcs & 1))
				plane = p->plane_id;
			drmModeFreeProperty(pr);
		}
		drmModeFreeObjectProperties(pp);
		drmModeFreePlane(p);
	}
	printf("connector %u crtc %u plane %u mode %s@%u\n", conn->connector_id, crtc, plane, mode.name, mode.vrefresh);

	struct drm_mode_create_dumb cd = { .width = mode.hdisplay, .height = mode.vdisplay, .bpp = 32 };
	if (drmIoctl(fd, DRM_IOCTL_MODE_CREATE_DUMB, &cd)) { perror("create dumb"); return 1; }
	uint32_t fb, handles[4] = { cd.handle }, pitches[4] = { cd.pitch }, offsets[4] = { 0 };
	if (drmModeAddFB2(fd, cd.width, cd.height, DRM_FORMAT_XRGB8888, handles, pitches, offsets, &fb, 0)) { perror("addfb"); return 1; }
	struct drm_mode_map_dumb md = { .handle = cd.handle };
	drmIoctl(fd, DRM_IOCTL_MODE_MAP_DUMB, &md);
	uint32_t *px = mmap(0, cd.size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, md.offset);
	for (uint32_t y = 0; y < cd.height; y++)          /* grey ramp + colour bars */
		for (uint32_t x = 0; x < cd.width; x++) {
			uint32_t v = x * 255 / cd.width, bar = (y * 4 / cd.height);
			px[y * (cd.pitch / 4) + x] = bar == 0 ? (v << 16) : bar == 1 ? (v << 8) : bar == 2 ? v : (v << 16 | v << 8 | v);
		}

	uint32_t mode_blob;
	drmModeCreatePropertyBlob(fd, &mode, sizeof(mode), &mode_blob);
	uint32_t c_crtc = prop_id(fd, conn->connector_id, DRM_MODE_OBJECT_CONNECTOR, "CRTC_ID");
	uint32_t k_mode = prop_id(fd, crtc, DRM_MODE_OBJECT_CRTC, "MODE_ID");
	uint32_t k_active = prop_id(fd, crtc, DRM_MODE_OBJECT_CRTC, "ACTIVE");
	uint32_t k_ctm = prop_id(fd, crtc, DRM_MODE_OBJECT_CRTC, "CTM");
	uint32_t k_gamma = prop_id(fd, crtc, DRM_MODE_OBJECT_CRTC, "GAMMA_LUT");
	uint32_t k_gamma_sz = prop_id(fd, crtc, DRM_MODE_OBJECT_CRTC, "GAMMA_LUT_SIZE");
	const char *pn[] = { "FB_ID", "CRTC_ID", "SRC_X", "SRC_Y", "SRC_W", "SRC_H", "CRTC_X", "CRTC_Y", "CRTC_W", "CRTC_H" };
	uint64_t pv[] = { fb, crtc, 0, 0, (uint64_t)cd.width << 16, (uint64_t)cd.height << 16, 0, 0, cd.width, cd.height };
	double ms = 0;

	/* switch the pipeline fully off first, so the next modeset re-assigns resources */
	drmModeAtomicReq *req = drmModeAtomicAlloc();
	drmModeAtomicAddProperty(req, conn->connector_id, c_crtc, 0);
	drmModeAtomicAddProperty(req, crtc, k_mode, 0);
	drmModeAtomicAddProperty(req, crtc, k_active, 0);
	drmModeAtomicAddProperty(req, plane, prop_id(fd, plane, DRM_MODE_OBJECT_PLANE, "FB_ID"), 0);
	drmModeAtomicAddProperty(req, plane, prop_id(fd, plane, DRM_MODE_OBJECT_PLANE, "CRTC_ID"), 0);
	int ret = commit(fd, req, DRM_MODE_ATOMIC_ALLOW_MODESET, &ms);
	drmModeAtomicFree(req);
	printf("pipeline off: ret=%d (%.0f ms)\n", ret, ms);
	sleep(1);

	/* modeset without any colour management: resources are assigned here */
	req = drmModeAtomicAlloc();
	drmModeAtomicAddProperty(req, conn->connector_id, c_crtc, crtc);
	drmModeAtomicAddProperty(req, crtc, k_mode, mode_blob);
	drmModeAtomicAddProperty(req, crtc, k_active, 1);
	drmModeAtomicAddProperty(req, crtc, k_ctm, 0);
	drmModeAtomicAddProperty(req, crtc, k_gamma, 0);
	for (int i = 0; i < 10; i++)
		drmModeAtomicAddProperty(req, plane, prop_id(fd, plane, DRM_MODE_OBJECT_PLANE, pn[i]), pv[i]);
	ret = commit(fd, req, DRM_MODE_ATOMIC_ALLOW_MODESET, &ms);
	drmModeAtomicFree(req);
	printf("initial modeset: ret=%d (%.0f ms)\n", ret, ms);
	if (ret) return 1;
	sleep(2);

	/* non-identity CTM: 0.8 scale on all channels with a little cross-talk */
	struct drm_color_ctm ctm = { 0 };
	double m[9] = { 0.8, 0.1, 0, 0, 0.8, 0.1, 0.1, 0, 0.8 };
	for (int i = 0; i < 9; i++) ctm.matrix[i] = s31_32(m[i]);
	uint32_t ctm_blob;
	drmModeCreatePropertyBlob(fd, &ctm, sizeof(ctm), &ctm_blob);

	/* non-identity gamma: dimmed curve */
	drmModeObjectProperties *cp = drmModeObjectGetProperties(fd, crtc, DRM_MODE_OBJECT_CRTC);
	uint64_t gsz = 0;
	for (uint32_t i = 0; i < cp->count_props; i++) if (cp->props[i] == k_gamma_sz) gsz = cp->prop_values[i];
	struct drm_color_lut *lut = calloc(gsz, sizeof(*lut));
	for (uint64_t i = 0; i < gsz; i++) lut[i].red = lut[i].green = lut[i].blue = (uint16_t)(i * 0xffff / (gsz - 1) * 7 / 10);
	uint32_t gamma_blob;
	drmModeCreatePropertyBlob(fd, lut, gsz * sizeof(*lut), &gamma_blob);
	printf("GAMMA_LUT_SIZE=%llu\n", (unsigned long long)gsz);

	struct { const char *name; uint32_t prop; uint32_t on; } t[] = {
		{ "CTM", k_ctm, ctm_blob }, { "GAMMA_LUT", k_gamma, gamma_blob } };
	int ok = 0, rejected = 0;
	for (int r = 0; r < rounds; r++)
		for (int k = 0; k < 2; k++)
			for (int s = 0; s < 2; s++) {
				req = drmModeAtomicAlloc();
				drmModeAtomicAddProperty(req, crtc, t[k].prop, s ? 0 : t[k].on);
				ret = commit(fd, req, cflags, &ms);
				drmModeAtomicFree(req);
				printf("round %d %s %-5s %s commit: ret=%d (%s) %.1f ms\n", r, t[k].name,
				       s ? "clear" : "set", cflags ? "allow-modeset" : "no-modeset", ret, ret ? strerror(-ret) : "ok", ms);
				ret ? rejected++ : ok++;
				usleep(1500 * 1000);
			}
	printf("SUMMARY accepted=%d rejected=%d\n", ok, rejected);
	return 0;
}
