package solvency

import "testing"

type pol struct {
	premium, start, end, r int64
	removed                bool
}

// brute computes Σ premium*(end-t)/(end-start) for live policies, using the
// same floored rate as Accrual so the comparison is exact up to rounding.
func brute(ps []*pol, t int64) int64 {
	total := int64(0)
	for _, p := range ps {
		if p.removed || t >= p.end {
			continue
		}
		if t < p.start {
			total += p.r * (p.end - p.start)
			continue
		}
		total += p.r * (p.end - t)
	}
	return total / AccrualScale
}

func TestAccrualMatchesBruteForce(t *testing.T) {
	var a Accrual
	var ps []*pol
	// Deterministic pseudo-random sequence (LCG) of adds over time.
	seed := int64(42)
	next := func(n int64) int64 {
		seed = (seed*1103515245 + 12345) % 2147483648
		return seed % n
	}
	now := int64(1_800_000_000)
	for i := 0; i < 60; i++ {
		now += next(5000)
		// expire due policies in end order before advancing
		for {
			var due *pol
			for _, p := range ps {
				if !p.removed && p.end <= now && (due == nil || p.end < due.end) {
					due = p
				}
			}
			if due == nil {
				break
			}
			a.Expire(due.r, due.end)
			due.removed = true
		}
		a.Advance(now)
		if i%7 == 3 && len(ps) > 0 {
			p := ps[next(int64(len(ps)))]
			if !p.removed {
				a.RemoveEarly(p.r, p.end, now)
				p.removed = true
			}
		}
		premium := 1 + next(5_000_000)
		dur := SecondsPerDay * (1 + next(30))
		p := &pol{premium: premium, start: now, end: now + dur}
		p.r = a.Add(premium, p.start, p.end)
		ps = append(ps, p)

		got, want := a.UnearnedUgnot(), brute(ps, now)
		diff := got - want
		if diff < -1 || diff > 1 {
			t.Fatalf("step %d: accrual %d brute %d", i, got, want)
		}
	}
}

func TestAccrualFullyEarnedAtEnd(t *testing.T) {
	var a Accrual
	r := a.Add(410959, 1000, 1000+30*SecondsPerDay)
	if a.UnearnedUgnot() < 410950 {
		t.Fatalf("unearned at start: %d", a.UnearnedUgnot())
	}
	a.Advance(1000 + 15*SecondsPerDay)
	half := a.UnearnedUgnot()
	if half < 205470 || half > 205485 {
		t.Fatalf("unearned at half: %d", half)
	}
	a.Expire(r, 1000+30*SecondsPerDay)
	if a.UnearnedUgnot() != 0 || a.Rate != 0 {
		t.Fatalf("after expiry: %d rate %d", a.UnearnedUgnot(), a.Rate)
	}
}
