package testvault

// One ordered scenario on one vault (a latch is permanent, so the steps
// share state and run in source order). Test names map to SPEC §16.

import (
	"chain"
	"chain/banker"
	"strings"
	"testing"

	"gno.land/p/nt/ufmt/v0"

	backstop "gno.land/r/nym-backstop001/backstop/v3"
)

const (
	alice   = address("g1alice000000000000000000000000000000000")
	bob     = address("g1bob00000000000000000000000000000000000")
	carol   = address("g1carol000000000000000000000000000000000") // underwriter
	dave    = address("g1dave0000000000000000000000000000000000") // late underwriter
	eve     = address("g1eve00000000000000000000000000000000000") // never deposited
	mallory = address("g1mallory0000000000000000000000000000000")
	keeper  = address("g1keeper00000000000000000000000000000000")
	gnot    = int64(1_000_000)
	bsPath  = "gno.land/r/nym-backstop001/backstop/v3"
)

var carolReq uint64

func as(who address) {
	testing.SetRealm(testing.NewUserRealm(who))
	testing.SetOriginSend(nil)
}

func send(to address, amt int64) {
	testing.IssueCoins(to, chain.Coins{{"ugnot", amt}})
	testing.SetOriginSend(chain.Coins{{"ugnot", amt}})
}

func vaultAddr() address { return chain.PackageAddress(self) }
func bsAddr() address    { return chain.PackageAddress(bsPath) }

func buy(cur realm, who address, amt int64, days int) uint64 {
	as(who)
	send(bsAddr(), backstop.Quote(self, amt, days))
	return backstop.BuyCover(cross(cur), self, amt, days)
}

func outstanding() int64 {
	_, _, _, out, _ := backstop.PoolInfo(self)
	return out
}

// expectPanic asserts f is rejected FOR THE EXPECTED REASON, so a test can
// never pass because something unrelated failed.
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

// T14: once the caller is authenticated, OnWithdraw never panics, whatever
// the amount or the phase, so a Backstop edge case can't brick a vault's
// withdrawals. Over-reports clamp to the signer's own mirrored balance.
func neverPanics(cur realm, t *testing.T, phase string) {
	owes := backstop.Owes(self)
	as(eve) // never deposited
	for _, amt := range []int64{0, -5, 1, 1 << 62} {
		a := amt
		if r := revive(func() { RawWithdrawHook(cross(cur), a) }); r != nil {
			t.Fatalf("%s: OnWithdraw(%d) panicked: %v", phase, a, r)
		}
	}
	if backstop.Owes(self) != owes || backstop.DepositOf(self, eve) != 0 {
		t.Fatalf("%s: a 0-balance signer moved Owes: %d -> %d", phase, owes, backstop.Owes(self))
	}
}

// TestScenario runs every rule on one vault in order. It is one test
// function because the test bank resets between test functions while realm
// state persists; subtests keep the SPEC §16 names.
func TestScenario(cur realm, t *testing.T) {
	t.Run("setup", func(t *testing.T) {
		as(alice)
		send(vaultAddr(), 100*gnot)
		Deposit(cross(cur))
		as(bob)
		send(vaultAddr(), 100*gnot)
		Deposit(cross(cur))
		as(carol)
		send(bsAddr(), 300*gnot)
		backstop.Supply(cross(cur), self)
		if backstop.Owes(self) != 200*gnot {
			t.Fatalf("owes %d", backstop.Owes(self))
		}
	})
	t.Run("onwithdraw_never_panics_open", func(t *testing.T) {
		neverPanics(cur, t, "open")
	})
	t.Run("attack_naked_cover", func(t *testing.T) {
		expectPanic(t, "cover without deposit", "exceeds your verified deposit", func() { buy(cur, eve, 10*gnot, 30) })
		expectPanic(t, "cover above deposit", "exceeds your verified deposit", func() { buy(cur, alice, 150*gnot, 30) })
	})
	t.Run("attack_many_policies", func(t *testing.T) {
		for i := 0; i < 5; i++ {
			buy(cur, alice, 10*gnot, 30)
		}
		expectPanic(t, "6th policy", "too many active policies", func() { buy(cur, alice, 10*gnot, 30) })
		expectPanic(t, "dust policy", "below minimum", func() { buy(cur, bob, 1000, 30) })
		if outstanding() != 50*gnot {
			t.Fatalf("outstanding %d", outstanding())
		}
	})
	t.Run("cover_shrinks_on_withdraw", func(t *testing.T) {
		as(alice)
		Withdraw(cross(cur), 70*gnot)
		if backstop.DepositOf(self, alice) != 30*gnot {
			t.Fatalf("mirror %d", backstop.DepositOf(self, alice))
		}
		if outstanding() != 30*gnot {
			t.Fatalf("outstanding after shrink %d", outstanding())
		}
	})
	t.Run("attack_jit_supply", func(t *testing.T) {
		buy(cur, bob, 100*gnot, 90) // premium ≈ 2.4658 GNOT, unearned
		coins, _, nav, _, _ := backstop.PoolInfo(self)
		if coins-nav < 2*gnot {
			t.Fatalf("unearned premium not excluded: coins %d nav %d", coins, nav)
		}
		as(dave)
		send(bsAddr(), 50*gnot)
		shares := backstop.Supply(cross(cur), self)
		if shares < 49*gnot || shares > 50*gnot {
			t.Fatalf("dave shares %d (should be ~= amount at NAV)", shares)
		}
	})
	t.Run("attack_underwriter_flight", func(t *testing.T) {
		as(carol)
		carolReq = backstop.RequestWithdraw(cross(cur), self, backstop.SharesOf(self, carol))
		expectPanic(t, "withdraw before cooldown", "cooldown not over", func() {
			as(carol)
			backstop.Withdraw(cross(cur), self, carolReq)
		})
		testing.SkipHeights(30) // 150 s > 120 s cooldown; policies are now active too
		expectPanic(t, "withdraw breaking the capital lock", "uncollateralised", func() {
			as(carol)
			backstop.Withdraw(cross(cur), self, carolReq)
		})
	})
	t.Run("attack_dust_denoms", func(t *testing.T) {
		for i := 0; i < 50; i++ {
			d := "dust" + string(rune('a'+i%26)) + string(rune('a'+i/26))
			testing.IssueCoins(vaultAddr(), chain.Coins{{d, 1}})
		}
		if backstop.Holds(self) != 130*gnot || backstop.BackingBps(self) != 10000 {
			t.Fatalf("holds %d backing %d", backstop.Holds(self), backstop.BackingBps(self))
		}
	})
	t.Run("trigger_no_vault_calls", func(t *testing.T) {
		as(mallory)
		Drain(cross(cur), 80*gnot, mallory) // holds 50 / owes 130 = 38.46%
		SetBroken(cross(cur), true)
		as(keeper)
		backstop.Trigger(cross(cur), self)
		SetBroken(cross(cur), false)
		if backstop.IsTriggerable(self) {
			t.Fatal("still triggerable after latch")
		}
	})
	t.Run("onwithdraw_never_panics", func(t *testing.T) {
		neverPanics(cur, t, "latched")
	})
	t.Run("attack_donation_after_latch", func(t *testing.T) {
		testing.IssueCoins(vaultAddr(), chain.Coins{{"ugnot", 200 * gnot}})
		if backstop.BackingBps(self) < 10000 {
			t.Fatal("donation should lift backing")
		}
		_, _, _, _, phase := backstop.PoolInfo(self)
		if phase != "latched" {
			t.Fatalf("phase %s", phase)
		}
	})
	t.Run("claim_then_withdraw", func(t *testing.T) {
		// alice: claim first (policies 1..5, each shrunk; total cover 30)
		paidAlice := int64(0)
		for id := uint64(1); id <= 5; id++ {
			pol := backstop.GetPolicy(id)
			if pol.Owner != alice || pol.Cover == 0 {
				continue
			}
			as(alice)
			paidAlice += backstop.Claim(cross(cur), id)
		}
		as(alice)
		Withdraw(cross(cur), 30*gnot)

		// bob: withdraw first, then claim policy 6
		as(bob)
		Withdraw(cross(cur), 100*gnot)
		as(bob)
		paidBob := backstop.Claim(cross(cur), 6)

		// loss = 1 - 50/130 = 6154 bps (rounded); payouts proportional to cover.
		if paidAlice <= 0 || paidBob <= 0 {
			t.Fatalf("payouts alice %d bob %d", paidAlice, paidBob)
		}
		ratio := paidBob * 30 / paidAlice // should be ~100 (bob cover 100 vs alice 30)
		if ratio < 99 || ratio > 101 {
			t.Fatalf("order-dependent payouts: alice %d bob %d", paidAlice, paidBob)
		}
		t.Logf("alice paid %d, bob paid %d", paidAlice, paidBob)
	})
	t.Run("claim_twice", func(t *testing.T) {
		expectPanic(t, "second claim", "already claimed", func() {
			as(bob)
			backstop.Claim(cross(cur), 6)
		})
	})
	t.Run("settle_and_exit", func(t *testing.T) {
		expectPanic(t, "settle during window", "claim window still open", func() {
			as(keeper)
			backstop.Settle(cross(cur), self)
		})
		testing.SkipHeights(721) // > 1 h claim window
		as(keeper)
		backstop.Settle(cross(cur), self)
		before := banker.NewReadonlyBanker().GetCoin(carol, "ugnot")
		as(carol)
		got := backstop.Withdraw(cross(cur), self, carolReq)
		if got <= 0 || banker.NewReadonlyBanker().GetCoin(carol, "ugnot")-before != got {
			t.Fatalf("carol exit %d", got)
		}
		t.Logf("carol withdrew %d after settlement", got)
	})
}
