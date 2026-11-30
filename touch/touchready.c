// touchready: automated wake-to-touch-ready timing on the Xiaomi Pad 7.
// Each cycle: DPMS off via KWin, wait, DPMS on, then sample the NT36532
// driver's input_stats every 2 ms until the controller reports again.
// All times use CLOCK_MONOTONIC (same clock as dmesg), relative to "on".
// usage: touchready STATSFILE CYCLES OFF_SECONDS
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <fcntl.h>

static double mono(void)
{
	struct timespec t;
	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec + t.tv_nsec / 1e9;
}

struct st { long packets; int ready, panel_ready, suspended; };

static int stats(const char *f, struct st *s)
{
	char buf[512] = { 0 }, *p;
	int fd = open(f, O_RDONLY);
	if (fd < 0) return -1;
	int n = read(fd, buf, sizeof(buf) - 1);
	close(fd);
	if (n <= 0) return -1;
	s->packets = (p = strstr(buf, "packets=")) ? atol(p + 8) : -1;
	s->ready = (p = strstr(buf, " ready=")) ? atoi(p + 7) : -1;
	s->panel_ready = (p = strstr(buf, "panel_ready=")) ? atoi(p + 12) : -1;
	s->suspended = (p = strstr(buf, "suspended=")) ? atoi(p + 10) : -1;
	return 0;
}

#define DPMS "kscreen-doctor --dpms "

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage\n"); return 1; }
	const char *f = argv[1];
	int cycles = atoi(argv[2]), off_s = atoi(argv[3]);
	double sum_rep = 0, sum_ready = 0, min_rep = 1e9, max_rep = 0;
	int ok = 0;
	setvbuf(stdout, NULL, _IOLBF, 0);
	for (int c = 1; c <= cycles; c++) {
		struct st s, prev;
		if (system(DPMS "off >/dev/null 2>&1")) { fprintf(stderr, "dpms off failed\n"); return 1; }
		sleep(off_s);
		stats(f, &prev);
		double t0 = mono();
		printf("cycle %d: on at %.3f (before: suspended=%d ready=%d panel_ready=%d)\n",
		       c, t0, prev.suspended, prev.ready, prev.panel_ready);
		if (system(DPMS "on >/dev/null 2>&1")) { fprintf(stderr, "dpms on failed\n"); return 1; }
		double t_resume = -1, t_panel = -1, t_ready = -1, t_rep = -1;
		long p0 = prev.packets;
		while (mono() - t0 < 6) {
			if (stats(f, &s)) break;
			double t = mono() - t0;
			if (t_resume < 0 && s.suspended == 0 && prev.suspended != 0) t_resume = t;
			if (t_panel < 0 && s.panel_ready == 1 && prev.panel_ready != 1) t_panel = t;
			if (t_ready < 0 && s.ready == 1 && prev.ready != 1) t_ready = t;
			if (t_rep < 0 && s.packets != p0 && s.packets > 0) t_rep = t;
			if (t_rep >= 0 && t > t_rep + 0.3) break;
			usleep(2000);
		}
		printf("  driver resumed %+6.0f ms | panel_ready %+6.0f ms | touch ready %+6.0f ms | first report %+6.0f ms\n",
		       t_resume * 1e3, t_panel * 1e3, t_ready * 1e3, t_rep * 1e3);
		if (t_rep >= 0) {
			ok++;
			sum_rep += t_rep;
			sum_ready += t_ready >= 0 ? t_ready : t_rep;
			if (t_rep < min_rep) min_rep = t_rep;
			if (t_rep > max_rep) max_rep = t_rep;
		}
		sleep(2);
	}
	if (ok)
		printf("SUMMARY %d/%d cycles: first controller report after DPMS on: mean %.0f ms, min %.0f ms, max %.0f ms; touch ready mean %.0f ms\n",
		       ok, cycles, sum_rep / ok * 1e3, min_rep * 1e3, max_rep * 1e3, sum_ready / ok * 1e3);
	return 0;
}
