// Package intruder is a TEST-ONLY unlisted realm (never deployed) that tries
// to impersonate a listed vault on Backstop's hooks (SPEC §16 T2).
package intruder

import (
	backstop "gno.land/r/nym-backstop001/backstop/v3"
	tavern "gno.land/r/nym-backstop001/demo/tavernsavings/v3"
)

const tavernPath = "gno.land/r/nym-backstop001/demo/tavernsavings/v3"

// Listed reports whether the target vault is listed (it is, via its init).
func Listed() bool { _ = tavern.Total; return backstop.IsListed(tavernPath) }

// SpoofDeposit: an unlisted realm calls the hook directly.
func SpoofDeposit(cur realm) { backstop.OnDeposit(cross(cur), 1_000_000) }

// SpoofWithdraw: tries to lower someone's Owes.
func SpoofWithdraw(cur realm) { backstop.OnWithdraw(cross(cur), 1_000_000) }

// SpoofSub: crosses as a sub-realm named after the listed vault. Its path
// becomes "<intruder>#<tavern>", which is not the listed key.
func SpoofSub(cur realm) {
	sub := cur.Sub(tavernPath)
	backstop.OnWithdraw(cross(sub), 1_000_000)
}
