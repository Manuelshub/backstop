package backstop

import (
	"strings"
	"testing"

	"gno.land/p/nt/ufmt/v0"
)

func expectPanic(t *testing.T, what, want string, f func()) {
	t.Helper()
	r := revive(f)
	if r == nil {
		t.Fatalf("%s: expected rejection", what)
	}
	msg := ufmt.Sprintf("%v", r)
	if !strings.Contains(msg, want) {
		t.Fatalf("%s: rejected for the wrong reason: %q (want %q)", what, msg, want)
	}
	t.Logf("%s rejected: %s", what, msg)
}

// T2: a user (not a realm) cannot call hooks or list itself.
func TestAttackDirectUserCall(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(address("g1alice000000000000000000000000000000000")))
	expectPanic(t, "user OnDeposit", "not a listed vault", func() { OnDeposit(cross(cur), 1_000_000) })
	expectPanic(t, "user OnWithdraw", "not a listed vault", func() { OnWithdraw(cross(cur), 1_000_000) })
	expectPanic(t, "user Register", "must be called by a realm", func() { Register(cross(cur), "me", "demo") })
}

func TestParamsPresets(t *testing.T) {
	if DemoParams().ActivationDelay.Seconds() != 60 || DefaultParams().ThresholdBps != 5000 {
		t.Fatal("presets")
	}
	// Same-realm panic: revive only catches cross-realm ones, so use recover.
	defer func() {
		if r := recover(); r == nil || !strings.Contains(ufmt.Sprintf("%v", r), "unknown params preset") {
			t.Fatalf("unknown preset not rejected: %v", r)
		}
	}()
	paramsFor("yolo")
}

func TestGnotFormat(t *testing.T) {
	cases := map[int64]string{
		0:             "0 GNOT",
		1_240_000_000: "1,240 GNOT",
		410_959:       "0.41 GNOT",
		1_500_000:     "1.5 GNOT",
	}
	for in, want := range cases {
		if got := gnot(in); got != want {
			t.Errorf("gnot(%d) = %q want %q", in, got, want)
		}
	}
}
