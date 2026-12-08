package goldvault

import (
	"chain"
	"chain/banker"
	"strconv"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	backstop "gno.land/r/nym-backstop001/backstop/v3"
)

var (
	alice   = testutils.TestAddress("alice") // depositor who buys cover
	bob     = testutils.TestAddress("bob") // other depositor
	carol   = testutils.TestAddress("carol") // underwriter
	mallory = testutils.TestAddress("mallory") // exploits the Rescue bug
	keeper  = testutils.TestAddress("keeper") // triggers the pool
)

const (
	gnot    = int64(1_000_000)
	bsPath  = "gno.land/r/nym-backstop001/backstop/v3"
)

func as(who address) {
	testing.SetRealm(testing.NewUserRealm(who))
	testing.SetOriginSend(nil)
}

// send emulates `-send` on a MsgCall: the coins arrive at `to` and are
// visible to the callee as OriginSend.
func send(to address, amt int64) {
	testing.IssueCoins(to, chain.Coins{{"ugnot", amt}})
	testing.SetOriginSend(chain.Coins{{"ugnot", amt}})
}

func balance(a address) int64 {
	return banker.NewReadonlyBanker().GetCoin(a, "ugnot")
}

// page renders a Backstop route and checks it contains every wanted snippet.
func page(t *testing.T, route string, wants ...string) {
	t.Helper()
	out := backstop.Render(route)
	for _, w := range wants {
		if !strings.Contains(out, w) {
			t.Errorf("Render(%q) missing %q\n----\n%s", route, w, out)
			return
		}
	}
}

// TestDemoReplay is docs/DEMO.md as a test: every number on screen.
func TestDemoReplay(cur realm, t *testing.T) {
	vault := chain.PackageAddress(self)
	bs := chain.PackageAddress(bsPath)

	// Depositors put 50 + 1190 GNOT into Gold Vault.
	as(alice)
	send(vault, 50*gnot)
	Deposit(cross(cur))
	as(bob)
	send(vault, 1190*gnot)
	Deposit(cross(cur))
	if backstop.Owes(self) != 1240*gnot || backstop.Holds(self) != 1240*gnot {
		t.Fatalf("after deposits: holds %d owes %d", backstop.Holds(self), backstop.Owes(self))
	}
	if backstop.BackingBps(self) != 10000 {
		t.Fatal("expected 100% backed")
	}

	// Carol underwrites the pool with 1000 GNOT.
	as(carol)
	send(bs, 1000*gnot)
	if shares := backstop.Supply(cross(cur), self); shares != 1000*gnot {
		t.Fatalf("shares = %d", shares)
	}

	// Alice insures her 50 GNOT for 30 days: premium 0.410959 GNOT.
	premium := backstop.Quote(self, 50*gnot, 30)
	if premium != 410959 {
		t.Fatalf("quote = %d", premium)
	}
	as(alice)
	send(bs, premium)
	id := backstop.BuyCover(cross(cur), self, 50*gnot, 30)

	pol := "policy/" + strconv.FormatUint(id, 10)
	vpage := "vault/r/nym-backstop001/demo/goldvault/v3"
	page(t, "", "Gold Vault", "100%", "1,240 GNOT", "Watched contracts", "wugnot")
	page(t, vpage, "holds everything it owes", "Buy this cover", "func=BuyCover", "func=Supply", "950.41 GNOT", "/r/nym-backstop001/backstop/v3$help&func=BuyCover", "Recent activity", "bought cover #1")
	page(t, vpage+"?cover=50&days=30", "50 GNOT for 30 days costs 0.41 GNOT", "410959ugnot")
	page(t, pol, "waiting for activation", "50 GNOT")
	page(t, "u/"+alice.String(), "Deposits", "50 GNOT", "#1")
	page(t, "u/"+carol.String(), "Underwriting", "1,000 GNOT")
	page(t, "latch/r/nym-backstop001/demo/goldvault/v3", "No incident")

	// Carol queues a small exit; it shows on her account page (indexed, v3).
	as(carol)
	reqID := backstop.RequestWithdraw(cross(cur), self, 1*gnot)
	page(t, "u/"+carol.String(), "Pending exits", "#"+strconv.FormatUint(reqID, 10), "1000000")

	// Wait past the 60 s demo activation delay (5 s per block in tests).
	testing.SkipHeights(13)

	// Mallory exploits the Rescue bug: all 1240 GNOT leave, no hook called.
	as(mallory)
	Rescue(cross(cur), mallory)
	if backstop.Holds(self) != 0 || backstop.Owes(self) != 1240*gnot {
		t.Fatalf("after drain: holds %d owes %d", backstop.Holds(self), backstop.Owes(self))
	}
	if !backstop.IsTriggerable(self) {
		t.Fatal("drained vault must be triggerable")
	}

	page(t, "", "TRIGGERABLE", "func=Trigger")
	page(t, vpage, "0% backed: below the 50% payout line", "Trigger it and earn 0.5 GNOT", "0% backed · 0 GNOT cover available")
	page(t, "", "Trigger it and earn 0.5 GNOT", "anyone can trigger the payout")
	page(t, pol, "active")

	// A stranger triggers; the tip is 0.5 GNOT.
	as(keeper)
	keeperBefore := balance(keeper)
	backstop.Trigger(cross(cur), self)
	if got := balance(keeper) - keeperBefore; got != 500_000 {
		t.Fatalf("tip = %d", got)
	}
	if backstop.IsTriggerable(self) {
		t.Fatal("latched pool must not be triggerable again")
	}
	_, _, _, _, phase := backstop.PoolInfo(self)
	if phase != "latched" {
		t.Fatalf("phase = %s", phase)
	}

	page(t, "latch/r/nym-backstop001/demo/goldvault/v3", "Incident receipt", "Loss | 100%", "claims paid in full", "0.5 GNOT tip")
	page(t, pol, "eligible to claim", "Claim 50 GNOT", "func=Claim")
	page(t, vpage, "Pool latched", "incident receipt")

	// Alice claims her full 50 GNOT.
	aliceBefore := balance(alice)
	as(alice)
	if paid := backstop.Claim(cross(cur), id); paid != 50*gnot {
		t.Fatalf("payout = %d", paid)
	}
	if got := balance(alice) - aliceBefore; got != 50*gnot {
		t.Fatalf("alice received %d", got)
	}

	page(t, pol, "claimed, paid 50 GNOT")
	page(t, "latch/r/nym-backstop001/demo/goldvault/v3", "Claims paid | 1 (50 GNOT)", "Claim window | open until")
	page(t, "nope", "Not found", "`nope`")
	page(t, "u/notanaddress", "Invalid address")
	// A claimed policy is no longer outstanding (SPEC §7.4).
	if _, _, _, out, _ := backstop.PoolInfo(self); out != 0 {
		t.Fatalf("outstanding after claim = %d", out)
	}

	// After the 1 h window, anyone settles (SPEC §7.7).
	testing.SkipHeights(721)
	backstop.Settle(cross(cur), self)
	if _, _, _, out, phase := backstop.PoolInfo(self); out != 0 || phase != "settled" {
		t.Fatalf("after settle: outstanding %d phase %s", out, phase)
	}
	page(t, vpage, "Pool latched", "and **settled** at block")
	page(t, "latch/r/nym-backstop001/demo/goldvault/v3", "settled at block", "unclaimed policies are void", "Claim window | closed")
	page(t, pol, "claimed, paid 50 GNOT")

	// Pool accounting: 1000 + premium - tip - payout.
	coins, _, _, _, _ := backstop.PoolInfo(self)
	if want := 1000*gnot + premium - 500_000 - 50*gnot; coins != want {
		t.Fatalf("pool coins = %d want %d", coins, want)
	}
	t.Logf("demo replay ok: premium=%d tip=500000 payout=%d poolLeft=%d", premium, 50*gnot, coins)
}
