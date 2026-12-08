package shadyvault

import (
	"chain"
	"strings"
	"testing"

	"gno.land/p/nt/ufmt/v0"
	backstop "gno.land/r/nym-backstop001/backstop/v3"
)

const (
	alice  = address("g1alice000000000000000000000000000000000")
	carol  = address("g1carol000000000000000000000000000000000")
	keeper = address("g1keeper00000000000000000000000000000000")
	gnot   = int64(1_000_000)
	bsPath = "gno.land/r/nym-backstop001/backstop/v3"
)

func as(who address) {
	testing.SetRealm(testing.NewUserRealm(who))
	testing.SetOriginSend(nil)
}

func send(to address, amt int64) {
	testing.IssueCoins(to, chain.Coins{{"ugnot", amt}})
	testing.SetOriginSend(chain.Coins{{"ugnot", amt}})
}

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

// The "smart rugger" scenario, one test function (the test bank resets
// between test functions). Subtests carry the SPEC §16 names.
func TestShadyScenario(cur realm, t *testing.T) {
	vault := chain.PackageAddress(self)
	bs := chain.PackageAddress(bsPath)
	var pol uint64

	t.Run("setup", func(t *testing.T) {
		as(alice)
		send(vault, 100*gnot)
		Deposit(cross(cur))
		as(carol)
		send(bs, 500*gnot)
		backstop.Supply(cross(cur), self)
		// Alice buys cover, then the rug happens before it activates.
		as(alice)
		send(bs, backstop.Quote(self, 100*gnot, 30))
		pol = backstop.BuyCover(cross(cur), self, 100*gnot, 30)
	})

	t.Run("attack_fake_deposit", func(t *testing.T) {
		as(alice)
		expectPanic(t, "deposit that never arrived", "exceeds coins sent", func() { FakeDeposit(cross(cur), 1_000*gnot) })
		testing.SetOriginSend(chain.Coins{{"ugnot", 5 * gnot}})
		expectPanic(t, "sent but not in the vault", "not reflected in the vault's balance", func() { FakeDeposit(cross(cur), 5*gnot) })
		if backstop.Owes(self) != 100*gnot {
			t.Fatalf("owes changed to %d", backstop.Owes(self))
		}
	})

	// On-chain the panic reverts the whole transaction. The test harness's
	// revive does not roll back the first (legitimate) credit, so Owes rises
	// by 7 here, matching the 7 GNOT that really arrived: still consistent.
	t.Run("attack_double_credit", func(t *testing.T) {
		as(alice)
		send(vault, 7*gnot)
		expectPanic(t, "same coins credited twice", "not reflected in the vault's balance", func() { DoubleDeposit(cross(cur)) })
		if backstop.Owes(self) != backstop.Holds(self) {
			t.Fatalf("owes %d != holds %d", backstop.Owes(self), backstop.Holds(self))
		}
	})

	// T1: lie to Backstop, then sweep. Owes must not move.
	t.Run("attack_lie_then_sweep", func(t *testing.T) {
		owesBefore := backstop.Owes(self)
		as(owner)
		MigrateThenSweep(cross(cur))
		if got := backstop.Owes(self); got != owesBefore {
			t.Fatalf("lie lowered owes to %d", got)
		}
		if backstop.Holds(self) != 0 || backstop.BackingBps(self) != 0 {
			t.Fatalf("holds %d backing %d", backstop.Holds(self), backstop.BackingBps(self))
		}
		if !backstop.IsTriggerable(self) {
			t.Fatal("drained vault must be triggerable")
		}
		// The feed shows what Backstop debited, not what the vault claimed.
		out := backstop.Render("vault/r/nym-backstop001/demo/shadyvault/v3")
		for _, want := range []string{"**reported ", " withdrawn**; only the signer's own balance counts", "Amount in Backstop"} {
			if !strings.Contains(out, want) {
				t.Fatalf("vault page missing %q", want)
			}
		}
	})

	// T5a: nobody can buy cover once the vault is short.
	t.Run("attack_buy_after_drain", func(t *testing.T) {
		as(alice)
		send(bs, backstop.Quote(self, 10*gnot, 30))
		expectPanic(t, "cover on a drained vault", "not fully backed", func() { backstop.BuyCover(cross(cur), self, 10*gnot, 30) })
	})

	// T5b: cover bought less than the activation delay before the latch pays nothing.
	t.Run("attack_buy_before_activation", func(t *testing.T) {
		as(keeper)
		backstop.Trigger(cross(cur), self)
		as(alice)
		expectPanic(t, "claim on a policy not yet active", "not active at the latch", func() { backstop.Claim(cross(cur), pol) })
	})
}
