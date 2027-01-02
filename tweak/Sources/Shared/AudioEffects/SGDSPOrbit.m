#import "SGDSPEffects.h"
#import <math.h>
#import <stdlib.h>
#import <string.h>

enum { kLine = 256, kMask = kLine - 1 };
static const double kFarEarSeconds = 0.0006;

typedef struct {
    float line[kLine], dull;
} Ear;

struct SGDSPOrbit {
    double rate, reach, target, smoothing;
    float lowPass;
    unsigned fadeFrames;
    bool on;
    struct {
        Ear left, right;
        unsigned at, wet;
        double turn, step;
    } history;
};

void SGDSPOrbitSet(SGDSPOrbit *orbit, bool on, double seconds) {
    if (!isfinite(seconds)) seconds = SGDSPOrbitDefaultSeconds;
    seconds = fmin(SGDSPOrbitMaxSeconds, fmax(SGDSPOrbitMinSeconds, seconds));
    orbit->target = 1 / (seconds * orbit->rate);
    orbit->on = on;
}

SGDSPOrbit *SGDSPOrbitCreate(double rate, double seconds) {
    if (!isfinite(rate) || rate < 8000 || rate * kFarEarSeconds > kLine - 2) return NULL;
    SGDSPOrbit *orbit = calloc(1, sizeof *orbit);
    if (!orbit) return NULL;
    orbit->rate = rate;
    orbit->reach = kFarEarSeconds * rate;
    orbit->lowPass = 1 - pow(0.7, 48000 / rate);
    orbit->smoothing = 1 - exp(-1 / (0.05 * rate));
    orbit->fadeFrames = (unsigned)round(0.25 * rate);
    SGDSPOrbitSet(orbit, true, seconds);
    return orbit;
}

void SGDSPOrbitReset(SGDSPOrbit *orbit) {
    memset(&orbit->history, 0, sizeof orbit->history);
}

static inline float clean(float sample) {
    return isnormal(sample) ? sample : 0;
}

static inline float ear(Ear *ear, unsigned at, double delay, float side, float behind, float lowPass) {
    unsigned whole = (unsigned)delay;
    float part = delay - whole;
    float sample = ear->line[(at - whole) & kMask] * (1 - part) + ear->line[(at - whole - 1) & kMask] * part;
    ear->dull = clean(ear->dull + lowPass * (sample - ear->dull));
    return (sample + (ear->dull - sample) * behind) * sqrtf(fmaxf(0, 0.5f * (1 + 0.86f * side))) * 1.05f;
}

void SGDSPOrbitRun(void *state, float *left, float *right, uint32_t frames) {
    SGDSPOrbit *orbit = state;
    typeof(orbit->history) *h = &orbit->history;
    if (!orbit->on && !h->wet) return;
    if (!h->wet) h->step = orbit->target;
    for (uint32_t i = 0; i < frames; i++) {
        if (orbit->on) {
            if (h->wet < orbit->fadeFrames) ++h->wet;
        } else if (!--h->wet) {
            SGDSPOrbitReset(orbit);
            return;
        }
        float wet = (float)h->wet / orbit->fadeFrames;
        double angle = 2 * M_PI * h->turn;
        double side = sin(angle);
        float behind = 0.45 * fmax(0, -cos(angle));
        float l = clean(left[i]), r = clean(right[i]);
        float mid = 0.5f * l + 0.5f * r;
        h->left.line[h->at] = clean(0.72f * mid + 0.28f * l);
        h->right.line[h->at] = clean(0.72f * mid + 0.28f * r);
        float a = ear(&h->left, h->at, fmax(0, side) * orbit->reach, -side, behind, orbit->lowPass);
        float b = ear(&h->right, h->at, fmax(0, -side) * orbit->reach, side, behind, orbit->lowPass);
        left[i] = clean(l + (a - l) * wet);
        right[i] = clean(r + (b - r) * wet);
        h->at = (h->at + 1) & kMask;
        h->step += orbit->smoothing * (orbit->target - h->step);
        h->turn += h->step;
        if (h->turn >= 1) h->turn -= 1;
    }
}
