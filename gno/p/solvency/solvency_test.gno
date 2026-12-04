package solvency

import "testing"

func mustPanic(t *testing.T, name string, f func()) {
	t.Helper()
	defer func() {
		if r := recover(); r == nil {
			t.Fatalf("%s: expected panic", name)
		}
	}()
	f()
}

func TestMulDiv(t *testing.T) {
	cases := []struct{ a, b, c, down, up int64 }{
		{10, 3, 4, 7, 8},
		{0, 5, 7, 0, 0},
		{1240_000000, 10000, 1240_000000, 10000, 10000},
		// 10k GNOT * 10k GNOT / 1 GNOT: the plain int64 product (1e20) overflows.
		{10_000_000000, 10_000_000000, 1_000000, 100_000_000000_000, 100_000_000000_000},
	}
	for _, c := range cases {
		if got := MulDiv(c.a, c.b, c.c); got != c.down {
			t.Errorf("MulDiv(%d,%d,%d)=%d want %d", c.a, c.b, c.c, got, c.down)
		}
		if got := MulDivUp(c.a, c.b, c.c); got != c.up {
			t.Errorf("MulDivUp(%d,%d,%d)=%d want %d", c.a, c.b, c.c, got, c.up)
		}
	}
}

// SPEC §16 T12.
func TestMathOverflowLarge(t *testing.T) {
	big := int64(1<<62)
	mustPanic(t, "result overflow", func() { MulDiv(big, 4, 1) })
	mustPanic(t, "negative", func() { MulDiv(-1, 4, 1) })
	mustPanic(t, "div by zero", func() { MulDiv(1, 4, 0) })
	// Large but representable.
	if got := MulDiv(big, 2, 4); got != big/2 {
		t.Fatalf("got %d", got)
	}
}

func TestBacking(t *testing.T) {
	if BackingBps(0, 0) != 10000 {
		t.Fatal("owes 0 must be fully backed")
	}
	if BackingBps(0, 1240) != 0 {
		t.Fatal("empty vault must be 0")
	}
	if got := BackingBps(830, 798); got != 10401 {
		t.Fatalf("uncapped backing: got %d", got)
	}
	if CapBps(10401) != 10000 || CapBps(-5) != 0 {
		t.Fatal("cap")
	}
	if LossBps(0) != 10000 || LossBps(4000) != 6000 || LossBps(12000) != 0 {
		t.Fatal("loss")
	}
}

func TestPremium(t *testing.T) {
	// 50 GNOT at 10%/yr for 30 days = 0.410958.. GNOT, rounded up.
	if got := Premium(50_000000, 1000, 30); got != 410959 {
		t.Fatalf("premium: got %d", got)
	}
	if Premium(0, 1000, 30) != 0 {
		t.Fatal("zero amount")
	}
}

func TestPayoutAndPoolRatio(t *testing.T) {
	if got := PoolRatioBps(500, 1000); got != 5000 {
		t.Fatalf("ratio %d", got)
	}
	if PoolRatioBps(2000, 1000) != 10000 || PoolRatioBps(5, 0) != 10000 {
		t.Fatal("ratio caps")
	}
	// Fully drained, fully funded pool: whole cover paid.
	if got := Payout(50_000000, 10000, 10000); got != 50_000000 {
		t.Fatalf("payout %d", got)
	}
	// 40% backing left, pool covers half the requirement.
	if got := Payout(100, 6000, 5000); got != 30 {
		t.Fatalf("payout %d", got)
	}
}
