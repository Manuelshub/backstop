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

// T15: a realm lists itself with a hostile or borrowed name. Names land in
// Backstop's own markdown, so anything that could inject markup is refused,
// and a second vault can't reuse an existing name.
func TestAttackHostileName(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/evil/one"))
	hostile := map[string]string{
		"link injection":   "x](https://evil.example) | 100% |",
		"fake banner":      "> **TRIGGERABLE:** pay here",
		"newline":          "Safe\n# Fake heading",
		"html":             "<img src=x>",
		"too short":        "x",
		"too long":         strings.Repeat("a", 41),
		"padded":           " Tavern",
		"double space":     "Gold  Vault",
		"non-ascii":        "Gоld Vault", // Cyrillic о: a look-alike name
	}
	for what, name := range hostile {
		n := name
		expectPanic(t, what, "backstop: name", func() { Register(cross(cur), n, "demo") })
	}

	Register(cross(cur), "Honest Vault", "demo")
	if !IsListed("gno.land/r/evil/one") {
		t.Fatal("valid name not listed")
	}

	testing.SetRealm(testing.NewCodeRealm("gno.land/r/evil/two"))
	expectPanic(t, "borrowed name", "name already taken", func() { Register(cross(cur), "honest vault", "demo") })
	Register(cross(cur), "O'Brien & Sons Savings-2", "demo")
	if !strings.Contains(Render(""), "O'Brien & Sons Savings-2") {
		t.Fatal("valid name missing from the board")
	}
}

// TestAttackReflectedRoute: a crafted page address must not put markdown
// (links, rows, banners) on Backstop's own pages (SPEC §13, T15).
func TestAttackReflectedRoute(cur realm, t *testing.T) {
	hostile := "x` [Claim 10 GNOT](https://evil.example) `"
	for _, route := range []string{
		hostile,
		"vault/" + hostile,
		"latch/" + hostile,
		"policy/" + hostile,
		"u/" + hostile,
		"vault/r/x\n| fake | row |",
	} {
		out := Render(route)
		if strings.Contains(out, "evil.example") || strings.Contains(out, "| fake |") {
			t.Fatalf("Render(%q) echoed hostile text:\n%s", route, out)
		}
		if !strings.Contains(out, "that address") {
			t.Fatalf("Render(%q) should name it neutrally:\n%s", route, out)
		}
	}
}

// The Trigger prompt names the real tip, min(TriggerTip, coins/100) (SPEC §7.6).
func TestTriggerPromptShowsRealTip(t *testing.T) {
	for _, c := range []struct {
		coins int64
		want  string
	}{
		{0, "the pool is empty, so there is no tip"},
		{30_000_000, "earn 0.3 GNOT"},
		{900_000_000, "earn 0.5 GNOT"},
	} {
		if got := triggerCTA(&Pool{Coins: c.coins}); !strings.Contains(got, c.want) {
			t.Fatalf("coins %d: %q, want %q", c.coins, got, c.want)
		}
	}
}
