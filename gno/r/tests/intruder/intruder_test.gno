package intruder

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

// T2: hooks only accept the listed vault's exact package path.
func TestAttackSpoof(cur realm, t *testing.T) {
	if !Listed() {
		t.Fatal("tavernsavings should be listed")
	}
	t.Run("attack_spoof_realm", func(t *testing.T) {
		expectPanic(t, "unlisted realm deposit", "not a listed vault", func() { SpoofDeposit(cross(cur)) })
		expectPanic(t, "unlisted realm withdraw", "not a listed vault", func() { SpoofWithdraw(cross(cur)) })
	})
	t.Run("attack_spoof_subrealm", func(t *testing.T) {
		expectPanic(t, "sub-realm named after the vault", "not a listed vault", func() { SpoofSub(cross(cur)) })
	})
}
