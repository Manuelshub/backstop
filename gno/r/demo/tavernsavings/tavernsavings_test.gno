package tavernsavings

import (
	"chain"
	"chain/banker"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	backstop "gno.land/r/nym-backstop001/backstop/v2"
)

var (
	alice = testutils.TestAddress("alice")
	bob   = testutils.TestAddress("bob")
)

const gnot = int64(1_000_000)

func as(who address) {
	testing.SetRealm(testing.NewUserRealm(who))
	testing.SetOriginSend(nil)
}

func send(to address, amt int64) {
	testing.IssueCoins(to, chain.Coins{{"ugnot", amt}})
	testing.SetOriginSend(chain.Coins{{"ugnot", amt}})
}

func vaultAddr() address { return chain.PackageAddress(self) }

// expect checks Backstop's view of this vault against its own books: an
// honest vault always holds exactly what it owes.
func expect(t *testing.T, step string, owes int64) {
	t.Helper()
	holds := banker.NewReadonlyBanker().GetCoin(vaultAddr(), "ugnot")
	if backstop.Owes(self) != owes || Total() != owes || holds != owes {
		t.Fatalf("%s: owes=%d total=%d holds=%d, want %d", step, backstop.Owes(self), Total(), holds, owes)
	}
	if backstop.BackingBps(self) != 10000 || backstop.IsTriggerable(self) {
		t.Fatalf("%s: honest vault must stay 100%% and untriggerable, got %d bps", step, backstop.BackingBps(self))
	}
}

// One ordered test: realm state persists, the test bank resets between
// test functions.
func TestHonestVault(cur realm, t *testing.T) {
	if !backstop.IsListed(self) {
		t.Fatal("init must list the vault")
	}

	as(alice)
	send(vaultAddr(), 30*gnot)
	Deposit(cross(cur))
	as(bob)
	send(vaultAddr(), 10*gnot)
	Deposit(cross(cur))
	expect(t, "after deposits", 40*gnot)
	if backstop.DepositOf(self, alice) != 30*gnot || BalanceOf(alice) != 30*gnot {
		t.Fatalf("alice's deposit not mirrored: backstop=%d vault=%d", backstop.DepositOf(self, alice), BalanceOf(alice))
	}

	// Honest withdrawals lower Holds and Owes together: no false trigger,
	// even when almost everything leaves.
	as(alice)
	Withdraw(cross(cur), 25*gnot)
	expect(t, "after partial withdraw", 15*gnot)
	if banker.NewReadonlyBanker().GetCoin(alice, "ugnot") != 25*gnot {
		t.Fatal("alice did not receive her withdrawal")
	}
	as(bob)
	Withdraw(cross(cur), 10*gnot)
	expect(t, "after bob leaves", 5*gnot)
	if backstop.DepositOf(self, bob) != 0 {
		t.Fatal("bob's mirrored deposit should be 0")
	}

	// Nobody can withdraw more than their own balance, and an empty deposit
	// is refused. (revive runs the call in a non-origin frame, so the
	// rejection reason here is AssertOriginCall's; what matters is that
	// nothing moves.)
	as(bob)
	if revive(func() { Withdraw(cross(cur), 1) }) == nil {
		t.Fatal("over-withdraw must fail")
	}
	as(alice)
	if revive(func() { Deposit(cross(cur)) }) == nil {
		t.Fatal("empty deposit must fail")
	}
	if BalanceOf(bob) != 0 || BalanceOf(alice) != 5*gnot {
		t.Fatalf("rejected calls moved balances: alice=%d bob=%d", BalanceOf(alice), BalanceOf(bob))
	}
	expect(t, "after rejected calls", 5*gnot)

	if out := Render(""); !strings.Contains(out, "Covered by Backstop") || !strings.Contains(out, "100% backed") {
		t.Fatalf("Render must embed the Backstop badge:\n%s", out)
	}
}
