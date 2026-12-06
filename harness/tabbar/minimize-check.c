#include <assert.h>
#include <stdio.h>
#include "MinimizeStep.h"

static void test_downward_threshold(void) {
    SGRMinimizeTrack track = {0, false};
    assert(!SGRMinimizeStep(&track, 20, 0, 600));
    assert(!SGRMinimizeStep(&track, 47, 0, 600));
    assert(SGRMinimizeStep(&track, 48, 0, 600));
}

static void test_reversal_threshold(void) {
    SGRMinimizeTrack track = {0, false};
    assert(SGRMinimizeStep(&track, 48, 0, 600));
    assert(SGRMinimizeStep(&track, 100, 0, 600));
    assert(SGRMinimizeStep(&track, 70, 0, 600));
    assert(!SGRMinimizeStep(&track, 52, 0, 600));
}

static void test_top_and_bounce(void) {
    SGRMinimizeTrack track = {100, true};
    assert(!SGRMinimizeStep(&track, -24, 0, 600));
    assert(!track.minimized);
    track = (SGRMinimizeTrack){100, false};
    assert(!SGRMinimizeStep(&track, 640, 0, 600));
    assert(!track.minimized);
}

static void test_short_page_keeps_state(void) {
    SGRMinimizeTrack track = {20, true};
    assert(SGRMinimizeStep(&track, 0, 0, 119));
    assert(track.minimized);
    track = (SGRMinimizeTrack){20, false};
    assert(!SGRMinimizeStep(&track, 80, 0, 119));
    assert(!track.minimized);
}

int main(void) {
    test_downward_threshold();
    test_reversal_threshold();
    test_top_and_bounce();
    test_short_page_keeps_state();
    puts("minimize-step checks passed");
    return 0;
}
